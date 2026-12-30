class_name DashState
extends MovementState
## A short burst in one direction. Aimed upwards underwater it becomes a leap.

var _direction: Vector3 = Vector3.FORWARD
var _speed: float = 0.0
var _time_left: float = 0.0
var _submerged: bool = false


func _init(owner: Player) -> void:
	super(owner, Id.DASH)


func enter(previous: Id) -> void:
	_submerged = previous == Id.UNDERWATER
	var intent := player.input.swim_direction() if _submerged else player.input.planar_direction()
	if intent.length_squared() < 0.04:
		intent = player.facing_direction()
	_direction = intent.normalized()
	_speed = tuning.underwater_dash_speed if _submerged else tuning.ground_dash_speed
	_time_left = tuning.underwater_dash_time if _submerged else tuning.ground_dash_time
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if _submerged else CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0 if _submerged else tuning.floor_snap


func next_state() -> Id:
	if _submerged and player.water_depth < tuning.surfacing_depth and player.velocity.y >= tuning.breach_speed:
		player.velocity.y = minf(player.velocity.y * tuning.breach_boost, tuning.maximum_breach_speed)
		return Id.AIR
	if _time_left > 0.0:
		return id
	if not _submerged:
		_set_planar_velocity(_direction * tuning.ground_sprint_speed)
	return player.resolve_state()


func physics_update(delta: float) -> void:
	_time_left -= delta
	if _submerged:
		player.velocity = _direction * _speed
	else:
		_set_planar_velocity(_direction * _speed)
		player.velocity.y -= tuning.gravity * delta
	player.turn_towards(_direction, tuning.ground_turn_speed * 2.0, delta)
