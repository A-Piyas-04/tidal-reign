class_name Player
extends CharacterBody3D
## Shared gameplay body for every protagonist. It owns the current movement
## state, runs it once per physics tick, and reports what happened by signal so
## that audio, effects and UI can react without movement code knowing them.

signal state_changed(previous: MovementState.Id, current: MovementState.Id)
signal jumped
signal launched
signal dashed(underwater: bool)
signal landed(impact_speed: float)
signal water_entered(speed: float)
signal water_exited(speed: float)
signal hurt(hit: HitInfo)
## The player's own attack took effect on something.
signal hit_landed(hit: HitInfo)
signal died
signal teleported
signal character_changed(profile: CharacterProfile)

## Longest a single hit can take control away.
const MAXIMUM_STAGGER := 0.7
const MAXIMUM_KNOCKBACK := 14.0

@export var tuning: MovementTuning
@export var character: CharacterProfile:
	set(value):
		character = value
		character_changed.emit(value)

@onready var input: PlayerInputController = $InputController
@onready var stamina: Stamina = $Stamina
@onready var health: HealthComponent = $Health
@onready var presentation: CharacterPresentation = $Presentation
@onready var abilities: AbilityController = $Abilities

## Direction the character faces, as a yaw angle in radians.
var facing_yaw: float = 0.0
## While set, the character faces this way instead of the way it moves.
var facing_override: Vector3 = Vector3.ZERO
## Multiplies movement speed while an ability slows the player.
var speed_factor: float = 1.0
## How far the feet are below the water surface. Negative above it,
## -INF where there is no water.
var water_depth: float = -INF
## Velocity before the last collision response, for landing impact.
var approach_velocity: Vector3 = Vector3.ZERO
var is_sprinting: bool = false

var _states: Dictionary[MovementState.Id, MovementState] = {}
var _state: MovementState
var _sprint_locked: bool = false
var _dash_cooldown: float = 0.0
var _evade_left: float = 0.0


func _ready() -> void:
	add_to_group(&"player")
	_states = {
		MovementState.Id.GROUND: GroundState.new(self),
		MovementState.Id.AIR: AirState.new(self),
		MovementState.Id.SURFACE: SurfaceState.new(self),
		MovementState.Id.UNDERWATER: UnderwaterState.new(self),
		MovementState.Id.SURF: SurfState.new(self),
		MovementState.Id.DASH: DashState.new(self),
		MovementState.Id.DISABLED: DisabledState.new(self),
	}
	facing_yaw = rotation.y
	rotation = Vector3.ZERO
	_state = _states[_arrival_state()]
	_state.enter(_state.id)
	health.died.connect(_on_died)
	Game.player = self


func _physics_process(delta: float) -> void:
	input.sample(delta)
	water_depth = WaterRegion.depth_at(global_position)
	is_sprinting = false
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	_evade_left = maxf(_evade_left - delta, 0.0)
	if not input.sprint_held:
		_sprint_locked = false

	var next := _state.next_state()
	if next == _state.id and _wants_dash():
		next = MovementState.Id.DASH
		_dash_cooldown = tuning.dash_cooldown
		_evade_left = tuning.dash_evade_time
		dashed.emit(_state.id == MovementState.Id.UNDERWATER)
	if next != _state.id:
		_change_state(next)
	_state.physics_update(delta)

	approach_velocity = velocity
	move_and_slide()
	stamina.tick(delta)


func get_state_id() -> MovementState.Id:
	return _state.id


func is_in_water() -> bool:
	return _state.id == MovementState.Id.SURFACE or _state.id == MovementState.Id.UNDERWATER


## True under water, including while dashing or staggered there.
func is_submerged() -> bool:
	if _state.id == MovementState.Id.DASH or _state.id == MovementState.Id.DISABLED:
		return water_depth > tuning.surfacing_depth
	return _state.id == MovementState.Id.UNDERWATER


func facing_direction() -> Vector3:
	return Basis(Vector3.UP, facing_yaw) * Vector3.FORWARD


## Middle of the body, for enemies to aim at.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


## Moves the player without interpolation, momentum or leftover state.
func teleport(destination: Vector3) -> void:
	global_position = destination
	velocity = Vector3.ZERO
	approach_velocity = Vector3.ZERO
	speed_factor = 1.0
	facing_override = Vector3.ZERO
	input.clear_jump()
	stamina.refill()
	(_states[MovementState.Id.DISABLED] as DisabledState).release()
	var arrival := _arrival_state()
	if _state.id != arrival:
		_change_state(arrival)
		velocity = Vector3.ZERO
	reset_physics_interpolation()
	teleported.emit()


## Takes control away for a while. INF holds until [method enable].
func disable(seconds: float) -> void:
	(_states[MovementState.Id.DISABLED] as DisabledState).hold(seconds)
	if _state.id != MovementState.Id.DISABLED:
		_change_state(MovementState.Id.DISABLED)


func enable() -> void:
	(_states[MovementState.Id.DISABLED] as DisabledState).release()


func receive_hit(hit: HitInfo) -> bool:
	if _evade_left > 0.0 or health.is_dead:
		return false
	if abilities.try_block(hit):
		return true
	if not health.apply(hit):
		return false
	velocity = (velocity + hit.impulse).limit_length(maxf(velocity.length(), MAXIMUM_KNOCKBACK))
	hurt.emit(hit)
	if hit.stagger > 0.2 and not health.is_dead:
		disable(minf(hit.stagger, MAXIMUM_STAGGER))
	return true


## The state that fits where the body is now, after a dash or a stagger.
func resolve_state() -> MovementState.Id:
	if water_depth >= tuning.surfacing_depth:
		return MovementState.Id.UNDERWATER
	if water_depth >= tuning.float_depth:
		return MovementState.Id.SURFACE
	return MovementState.Id.GROUND if is_on_floor() else MovementState.Id.AIR


## Call every tick that sprinting is possible. [param cost] is stamina per
## second; zero is free. After stamina runs out, sprint must be pressed again,
## which prevents stuttering in and out of sprint while the button is held.
func try_sprint(cost: float, delta: float) -> bool:
	if not input.sprint_held:
		return false
	if cost > 0.0:
		if _sprint_locked:
			return false
		if not stamina.drain(cost, delta):
			_sprint_locked = true
			return false
	is_sprinting = true
	return true


## True if a stamina-costing sprint could begin now.
func can_sprint() -> bool:
	return not _sprint_locked and stamina.can_spend(stamina.tuning.minimum_to_start)


## True while the held sprint button is still allowed to work.
func is_sprinting_allowed() -> bool:
	return input.sprint_held and input.move != Vector2.ZERO and not _sprint_locked and not stamina.is_exhausted


func turn_towards(direction: Vector3, turn_speed: float, delta: float) -> void:
	var goal := facing_override if facing_override != Vector3.ZERO else direction
	if Vector2(goal.x, goal.z).length_squared() < 0.01:
		return
	facing_yaw = rotate_toward(facing_yaw, atan2(-goal.x, -goal.z), turn_speed * delta)


func _wants_dash() -> bool:
	if _state.id != MovementState.Id.GROUND and _state.id != MovementState.Id.UNDERWATER:
		return false
	return _dash_cooldown <= 0.0 and input.consume(&"dash") and stamina.spend(tuning.dash_cost)


## How to begin at a new place: swimming if it is deep under water, falling if not.
func _arrival_state() -> MovementState.Id:
	water_depth = WaterRegion.depth_at(global_position)
	return MovementState.Id.UNDERWATER if water_depth > tuning.surfacing_depth + 0.3 else MovementState.Id.AIR


func _on_died(_hit: HitInfo) -> void:
	disable(INF)
	died.emit()
	Game.player_died.emit()


func _change_state(next: MovementState.Id) -> void:
	var previous := _state.id
	var was_in_water := is_in_water()
	_state = _states[next]
	_state.enter(previous)
	state_changed.emit(previous, next)
	if is_in_water() and not was_in_water:
		water_entered.emit(approach_velocity.length())
	elif was_in_water and not is_in_water() and next != MovementState.Id.DASH and next != MovementState.Id.DISABLED:
		water_exited.emit(velocity.length())
