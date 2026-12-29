class_name Player
extends CharacterBody3D
## Shared gameplay body for every protagonist. It owns the current movement
## state, runs it once per physics tick, and reports what happened by signal so
## that audio, effects and UI can react without movement code knowing them.

signal state_changed(previous: MovementState.Id, current: MovementState.Id)
signal jumped
signal landed(impact_speed: float)
signal water_entered(speed: float)
signal water_exited(speed: float)
signal teleported
signal character_changed(profile: CharacterProfile)

@export var tuning: MovementTuning
@export var character: CharacterProfile:
	set(value):
		character = value
		character_changed.emit(value)

@onready var input: PlayerInputController = $InputController
@onready var stamina: Stamina = $Stamina

## Direction the character faces, as a yaw angle in radians.
var facing_yaw: float = 0.0
## How far the feet are below the water surface. Negative above it,
## -INF where there is no water.
var water_depth: float = -INF
## Velocity before the last collision response, for landing impact.
var approach_velocity: Vector3 = Vector3.ZERO
var is_sprinting: bool = false

var _states: Dictionary[MovementState.Id, MovementState] = {}
var _state: MovementState
var _sprint_locked: bool = false


func _ready() -> void:
	_states = {
		MovementState.Id.GROUND: GroundState.new(self),
		MovementState.Id.AIR: AirState.new(self),
		MovementState.Id.SURFACE: SurfaceState.new(self),
		MovementState.Id.UNDERWATER: UnderwaterState.new(self),
	}
	facing_yaw = rotation.y
	rotation = Vector3.ZERO
	_state = _states[MovementState.Id.AIR]
	_state.enter(MovementState.Id.AIR)


func _physics_process(delta: float) -> void:
	input.sample(delta)
	water_depth = WaterRegion.depth_at(global_position)
	is_sprinting = false

	var next := _state.next_state()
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


## Moves the player without interpolation, momentum or leftover state.
func teleport(destination: Vector3) -> void:
	global_position = destination
	velocity = Vector3.ZERO
	approach_velocity = Vector3.ZERO
	input.clear_jump()
	stamina.refill()
	if _state.id != MovementState.Id.AIR:
		_change_state(MovementState.Id.AIR)
	reset_physics_interpolation()
	teleported.emit()


## Call every tick that sprinting is possible. [param cost] is stamina per
## second; zero is free. After stamina runs out, sprint must be pressed again,
## which prevents stuttering in and out of sprint while the button is held.
func try_sprint(cost: float, delta: float) -> bool:
	if not input.sprint_held:
		_sprint_locked = false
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
	if Vector2(direction.x, direction.z).length_squared() < 0.01:
		return
	facing_yaw = rotate_toward(facing_yaw, atan2(-direction.x, -direction.z), turn_speed * delta)


func _change_state(next: MovementState.Id) -> void:
	var previous := _state.id
	var was_in_water := is_in_water()
	_state = _states[next]
	_state.enter(previous)
	state_changed.emit(previous, next)
	if is_in_water() and not was_in_water:
		water_entered.emit(approach_velocity.length())
	elif was_in_water and not is_in_water():
		water_exited.emit(velocity.length())
