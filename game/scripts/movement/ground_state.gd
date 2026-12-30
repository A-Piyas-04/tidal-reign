class_name GroundState
extends MovementState


func _init(owner: Player) -> void:
	super(owner, Id.GROUND)


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = tuning.floor_snap


func next_state() -> Id:
	if player.water_depth > tuning.swim_start_depth:
		return Id.SURFACE
	if player.water_depth > tuning.surf_start_depth and _wants_surf():
		return Id.SURF
	if player.input.consume_jump():
		player.velocity.y = tuning.jump_velocity
		player.jumped.emit()
		return Id.AIR
	if not player.is_on_floor():
		return Id.AIR
	return id


func physics_update(delta: float) -> void:
	var direction := player.input.planar_direction()
	var speed := tuning.ground_speed
	if direction != Vector3.ZERO and player.try_sprint(tuning.ground_sprint_cost, delta):
		speed = tuning.ground_sprint_speed
	var wading := clampf(player.water_depth / tuning.swim_start_depth, 0.0, 1.0)
	speed *= lerpf(1.0, tuning.wade_speed_factor, wading) * player.speed_factor

	var target := direction * speed
	var planar := _planar_velocity()
	var speeding_up := target.length_squared() >= planar.length_squared()
	var rate := tuning.ground_acceleration if speeding_up else tuning.ground_deceleration
	_set_planar_velocity(planar.move_toward(target, rate * delta))
	player.velocity.y -= tuning.gravity * delta
	player.turn_towards(direction, tuning.ground_turn_speed, delta)
