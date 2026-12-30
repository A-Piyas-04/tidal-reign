class_name Player
extends CharacterBody3D
## Shared gameplay body for every protagonist. It owns the current movement
## state, runs it once per physics tick, and reports what happened by signal so
## that audio, effects and UI can react without movement code knowing them.

signal state_changed(previous: MovementState.Id, current: MovementState.Id)
signal jumped
## A leap from surfing. True when it was timed on the crest of a wave.
signal launched(from_crest: bool)
## A wave threw the surfing player into the air.
signal crested
## A dodge: forward, back, left or right, begun on ground, in air, on the
## surface, underwater or while surfing.
signal dashed(way: StringName, medium: StringName)
## The water is being gathered for a super jump.
signal super_charging
## The gathered water throws the player upwards, and then out into the sky.
signal super_jumped
signal super_breached
## A super jump cannot begin here: stamina, current or roof.
signal super_jump_refused(reason: StringName)
## The player swims fast below open sky, from where jump would throw them out.
signal super_jump_offered
signal landed(impact_speed: float)
signal water_entered(speed: float)
signal water_exited(speed: float)
signal hurt(hit: HitInfo)
## The player's own attack took effect on something.
signal hit_landed(hit: HitInfo)
## A blow will land in this many seconds: the moment to dodge.
signal threatened(attacker: Node3D, seconds: float)
## A dodge at the last moment.
signal dodged_well
signal died
signal teleported
signal character_changed(profile: CharacterProfile)

## Longest a single hit can take control away.
const MAXIMUM_STAGGER := 0.7
const MAXIMUM_KNOCKBACK := 14.0
## What a well-timed dodge gives back, and how long the world slows for it.
const DODGE_REFUND := 22.0
const DODGE_SLOW := 0.32
## A dodge counts as well timed this long before the blow.
const DODGE_WINDOW := 0.42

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
## Falling head first towards water.
var is_diving: bool = false
## A whole-body pose an ability holds, such as "vortex". Empty for none.
var stance: StringName = &""
## Height just gained by stepping onto an edge, for the body to smooth out.
var step_lift: float = 0.0

var _states: Dictionary[MovementState.Id, MovementState] = {}
var _state: MovementState
var _sprint_locked: bool = false
var _dash_cooldown: float = 0.0
var _evade_left: float = 0.0
var _air_dash_used: bool = false
## Blows announced to the player, with the seconds left until each.
var _threats: Dictionary[int, float] = {}
var _dodge_praised: bool = false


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
		MovementState.Id.SUPER_JUMP: SuperJumpState.new(self),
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
	is_diving = false
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	_evade_left = maxf(_evade_left - delta, 0.0)
	for id: int in _threats.keys():
		_threats[id] -= delta
		if _threats[id] < -0.1 or not is_instance_id_valid(id):
			_threats.erase(id)
	if not input.sprint_held:
		_sprint_locked = false

	var next := _state.next_state()
	if next == _state.id and _wants_dash():
		_dash()
	elif next != _state.id:
		_change_state(next)
	if _state.id != MovementState.Id.AIR and _state.id != MovementState.Id.DASH:
		_air_dash_used = false
	_state.physics_update(delta)

	approach_velocity = velocity
	_step_up(delta)
	move_and_slide()
	stamina.tick(delta)


func get_state_id() -> MovementState.Id:
	return _state.id


## The kind of the latest dodge: forward, back, left or right.
func dash_way() -> StringName:
	return (_states[MovementState.Id.DASH] as DashState).way


func is_in_water() -> bool:
	return _state.id == MovementState.Id.SURFACE or _state.id == MovementState.Id.UNDERWATER or _state.id == MovementState.Id.SUPER_JUMP


## How far a super jump is gathered, from 0 to 1. Zero when none is.
func super_charge() -> float:
	return (_state as SuperJumpState).charge() if _state is SuperJumpState else 0.0


## Swimming fast in a direction, deep enough for a super jump.
func is_sprinting_deep() -> bool:
	return _state.id == MovementState.Id.UNDERWATER and input.sprint_held and water_depth >= tuning.super_jump_depth \
			and input.swim_direction().length_squared() > 0.04


## True while the player flies through the sky after a super jump.
func is_soaring() -> bool:
	return _state is AirState and (_state as AirState).is_soaring()


## True while a super jump carries the player up through the water.
func is_rocketing() -> bool:
	return _state is SuperJumpState and (_state as SuperJumpState).is_rising()


## True under water, including while dashing or staggered there.
func is_submerged() -> bool:
	if _state.id in [MovementState.Id.DASH, MovementState.Id.DISABLED, MovementState.Id.SUPER_JUMP]:
		return water_depth > tuning.surfacing_depth
	return _state.id == MovementState.Id.UNDERWATER


func facing_direction() -> Vector3:
	return Basis(Vector3.UP, facing_yaw) * Vector3.FORWARD


## The closest living enemy in the open within [param reach], or null.
func nearest_enemy(reach: float) -> Node3D:
	return Targeting.find(self, get_aim_point(), facing_direction(), reach, 180.0, &"enemies", 6.0)


## True if the sea or a pool lies below, however high up. Ground that rises out
## of the water does not count, but a bridge or a deck over it does.
func has_water_below() -> bool:
	if water_depth == -INF:
		return false
	if water_depth >= 0.0:
		return true
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.UP * water_depth, collision_mask)
	var passed: Array[RID] = []
	for attempt in 6:
		query.exclude = passed
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return true
		if (hit["collider"] as Node).has_meta(&"land"):
			return false
		passed.append(hit["rid"])
	return true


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


## True in the first moments of a dodge, when hits miss.
func is_evading() -> bool:
	return _evade_left > 0.0


## Announces a blow that lands in [param seconds]. The same attacker cannot shout
## twice about one blow.
func warn(attacker: Node3D, seconds: float) -> void:
	if health.is_dead or _threats.has(attacker.get_instance_id()):
		return
	_threats[attacker.get_instance_id()] = seconds
	threatened.emit(attacker, seconds)


func _praise_dodge() -> void:
	if _dodge_praised:
		return
	_dodge_praised = true
	_threats.clear()
	stamina.restore(DODGE_REFUND)
	Fx.slow_motion(DODGE_SLOW)
	dodged_well.emit()


func receive_hit(hit: HitInfo) -> bool:
	if health.is_dead:
		return false
	if _evade_left > 0.0:
		_praise_dodge()
		return false
	if abilities.try_block(hit):
		return true
	hit = hit.scaled(Settings.damage_taken())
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


func turn_towards(direction: Vector3, turn_speed: float, delta: float) -> void:
	var goal := facing_override if facing_override != Vector3.ZERO else direction
	if Vector2(goal.x, goal.z).length_squared() < 0.01:
		return
	facing_yaw = rotate_toward(facing_yaw, atan2(-goal.x, -goal.z), turn_speed * delta)


## Walks over low edges: if something no higher than a step blocks the way and
## there is room to stand on it, the body is set on top.
func _step_up(delta: float) -> void:
	if not is_on_floor() or motion_mode != MOTION_MODE_GROUNDED or velocity.y > 0.5:
		return
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length_squared() < 0.0001:
		return
	var blocked := KinematicCollision3D.new()
	if not test_move(global_transform, motion, blocked) or blocked.get_normal().y > cos(floor_max_angle):
		return
	# Far enough on for the round foot of the body to rest on the edge.
	var onwards := motion.normalized() * maxf(motion.length(), 0.16)
	var rise := Vector3.UP * tuning.step_height
	var raised := global_transform.translated(rise)
	if test_move(global_transform, rise) or test_move(raised, onwards):
		return
	var landing := KinematicCollision3D.new()
	if not test_move(raised.translated(onwards), -rise, landing) or landing.get_normal().y < cos(floor_max_angle):
		return
	var height := tuning.step_height - landing.get_travel().length()
	if height < 0.01:
		return
	global_position += onwards + Vector3.UP * height
	step_lift += height


func _dash() -> void:
	_dash_cooldown = tuning.dash_cooldown
	_evade_left = tuning.dash_evade_time
	_dodge_praised = false
	if _threats.values().any(func(left: float) -> bool: return left < DODGE_WINDOW):
		_praise_dodge()
	if _state.id == MovementState.Id.SURF:
		dashed.emit((_state as SurfState).cut(), &"surf")
		return
	_air_dash_used = _state.id == MovementState.Id.AIR
	_change_state(MovementState.Id.DASH)
	var dash := _state as DashState
	dashed.emit(dash.way, dash.medium)


func _wants_dash() -> bool:
	if _state.id == MovementState.Id.DASH or _state.id == MovementState.Id.DISABLED:
		return false
	if is_rocketing() or _state.id == MovementState.Id.AIR and _air_dash_used:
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
