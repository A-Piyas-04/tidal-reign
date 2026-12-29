class_name SurfaceState
extends MovementState
## Swimming with the head above water. A damped spring holds the body at
## float_depth, so it follows waves and absorbs falls without bouncing.


func _init(owner: Player) -> void:
	super(owner, Id.SURFACE)


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0


func next_state() -> Id:
	if player.is_on_floor() and player.water_depth < tuning.swim_stop_depth:
		return Id.GROUND
	if player.water_depth < 0.0:
		return Id.AIR
	if player.input.consume_jump():
		player.velocity.y = tuning.surface_jump_velocity
		player.jumped.emit()
		return Id.AIR
	if player.input.descend_held and _can_dive():
		return Id.UNDERWATER
	return id


func physics_update(delta: float) -> void:
	var direction := player.input.planar_direction()
	var speed := tuning.surface_speed
	if direction != Vector3.ZERO and player.try_sprint(tuning.surface_sprint_cost, delta):
		speed = tuning.surface_sprint_speed
	var blend := 1.0 - exp(-tuning.surface_response * delta)
	_set_planar_velocity(_planar_velocity().lerp(direction * speed, blend))

	var too_deep := player.water_depth - tuning.float_depth
	var lift := too_deep * tuning.buoyancy_stiffness - player.velocity.y * tuning.buoyancy_damping
	player.velocity.y += lift * delta
	player.turn_towards(direction, tuning.surface_turn_speed, delta)
