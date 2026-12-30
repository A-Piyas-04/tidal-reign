class_name SurfState
extends MovementState
## Riding on top of the water. Speed is momentum: sprinting builds it, steering
## bends it, wave slopes push it, and once it is gone the water lets go.


func _init(owner: Player) -> void:
	super(owner, Id.SURF)


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0


func next_state() -> Id:
	if player.is_on_floor() and player.water_depth < tuning.surf_start_depth - 0.1:
		return Id.GROUND
	if player.water_depth == -INF:
		return Id.AIR
	if player.input.consume_jump():
		var launching := player.stamina.spend(tuning.launch_cost)
		player.velocity.y = tuning.launch_velocity if launching else tuning.jump_velocity
		if launching:
			player.launched.emit()
		else:
			player.jumped.emit()
		return Id.AIR
	if player.input.descend_held and _can_dive():
		return Id.UNDERWATER
	if _planar_velocity().length() < tuning.surf_minimum_speed and not player.is_sprinting_allowed():
		return Id.SURFACE
	return id


func physics_update(delta: float) -> void:
	var direction := player.input.planar_direction()
	var planar := _planar_velocity()
	var speed := planar.length()
	var heading := planar / speed if speed > 0.5 else direction.normalized()

	if direction != Vector3.ZERO and heading != Vector3.ZERO:
		var turn := heading.signed_angle_to(direction, Vector3.UP)
		heading = heading.rotated(Vector3.UP, clampf(turn, -tuning.surf_steering * delta, tuning.surf_steering * delta))
		# Pulling hard against the direction of travel brakes.
		if absf(turn) > 2.0:
			speed = move_toward(speed, tuning.surf_minimum_speed, tuning.surf_acceleration * delta)

	if direction != Vector3.ZERO and player.try_sprint(tuning.surf_cost, delta):
		speed = move_toward(speed, tuning.surf_speed * player.speed_factor, tuning.surf_acceleration * delta)
	else:
		speed = maxf(speed - tuning.surf_coast_drag * delta, 0.0)

	var ahead := heading * speed * delta
	var climb := WaterRegion.depth_at(player.global_position + ahead) - player.water_depth
	if absf(climb) < 1.0 and speed > 0.5:
		var slope := climb / (speed * delta)
		speed = clampf(speed - slope * tuning.gravity * tuning.surf_slope_pull * delta, 0.0, tuning.surf_speed * 1.25)
	else:
		climb = 0.0
	_set_planar_velocity(heading * speed)

	# Follow the wave ahead, and correct towards standing exactly on it.
	var lift := climb / delta + player.water_depth * 9.0
	player.velocity.y = lerpf(player.velocity.y, lift, 1.0 - exp(-14.0 * delta))
	player.turn_towards(heading, tuning.surface_turn_speed, delta)
