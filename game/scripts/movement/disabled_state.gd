class_name DisabledState
extends MovementState
## No player control: staggered, defeated or in a cutscene. The body still
## falls, floats and slows down naturally.

var _time_left: float = 0.0


func _init(owner: Player) -> void:
	super(owner, Id.DISABLED)


func hold(seconds: float) -> void:
	_time_left = maxf(_time_left, seconds)


func release() -> void:
	_time_left = 0.0


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0
	player.input.clear_jump()


func next_state() -> Id:
	return id if _time_left > 0.0 else player.resolve_state()


func physics_update(delta: float) -> void:
	_time_left -= delta
	if player.water_depth >= tuning.float_depth:
		player.velocity = player.velocity.lerp(Vector3.ZERO, 1.0 - exp(-tuning.underwater_drag * delta))
		return
	var drag := tuning.ground_deceleration * 0.5 if player.is_on_floor() else tuning.air_drag
	_set_planar_velocity(_planar_velocity().move_toward(Vector3.ZERO, drag * delta))
	player.velocity.y = maxf(player.velocity.y - tuning.gravity * delta, -tuning.maximum_fall_speed)
