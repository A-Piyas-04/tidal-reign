class_name AirState
extends MovementState

var _coyote_left: float = 0.0


func _init(owner: Player) -> void:
	super(owner, Id.AIR)


func enter(previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0
	var walked_off := previous == Id.GROUND and player.velocity.y <= 0.0
	_coyote_left = tuning.coyote_time if walked_off else 0.0


func next_state() -> Id:
	if player.velocity.y <= 0.0:
		if player.is_on_floor() and player.water_depth <= tuning.swim_start_depth:
			player.landed.emit(-player.approach_velocity.y)
			return Id.GROUND
		if player.water_depth >= 0.0 and _wants_surf():
			return Id.SURF
		if player.water_depth >= tuning.float_depth:
			var plunging := player.velocity.y < -tuning.plunge_speed
			var diving := player.input.descend_held and _can_dive()
			return Id.UNDERWATER if plunging or diving else Id.SURFACE
	if _coyote_left > 0.0 and player.input.consume_jump():
		_coyote_left = 0.0
		player.velocity.y = tuning.jump_velocity
		player.jumped.emit()
	return id


func physics_update(delta: float) -> void:
	_coyote_left = maxf(_coyote_left - delta, 0.0)
	var direction := player.input.planar_direction()
	var planar := _planar_velocity()
	if direction == Vector3.ZERO:
		planar = planar.move_toward(Vector3.ZERO, tuning.air_drag * delta)
	else:
		# Steering never removes speed carried in from a sprint or a breach.
		var speed := maxf(tuning.ground_speed, planar.length())
		planar = planar.move_toward(direction * speed, tuning.air_acceleration * delta)
	_set_planar_velocity(planar)

	var falling := player.velocity.y < 0.0
	var pull := tuning.gravity * (tuning.fall_gravity_multiplier if falling else 1.0)
	player.velocity.y = maxf(player.velocity.y - pull * delta, -tuning.maximum_fall_speed)
	player.turn_towards(direction, tuning.air_turn_speed, delta)
