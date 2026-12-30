class_name SurfaceState
extends MovementState
## Swimming with the head above water. A damped spring holds the body at
## float_depth, so it follows waves and absorbs falls without bouncing.
## Swimming against a low ledge climbs out onto it.

const LEDGE_DEPTHS: Array[float] = [0.6, 1.2, 1.8]

var _pushing: float = 0.0


func _init(owner: Player) -> void:
	super(owner, Id.SURFACE)


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0
	_pushing = 0.0


func next_state() -> Id:
	if player.is_on_floor() and player.water_depth < tuning.swim_stop_depth:
		return Id.GROUND
	if player.water_depth < 0.0:
		return Id.AIR
	if player.input.consume_jump():
		return _leave_water(maxf(tuning.surface_jump_velocity, _climb_velocity()))
	if _pushing > tuning.climb_out_delay:
		_pushing = 0.0
		var climb := _climb_velocity()
		if climb > 0.0:
			return _leave_water(climb)
	if _wants_surf():
		return Id.SURF
	if player.input.descend_held and _can_dive():
		return Id.UNDERWATER
	return id


func physics_update(delta: float) -> void:
	var direction := player.input.planar_direction()
	var speed := tuning.surface_speed * player.speed_factor
	var blend := 1.0 - exp(-tuning.surface_response * delta)
	_set_planar_velocity(_planar_velocity().lerp(direction * speed, blend))

	var rest := tuning.vortex_float_depth if player.stance != &"" else tuning.float_depth
	var too_deep := player.water_depth - rest
	var lift := too_deep * tuning.buoyancy_stiffness - player.velocity.y * tuning.buoyancy_damping
	player.velocity.y += lift * delta
	player.turn_towards(direction, tuning.surface_turn_speed, delta)

	var is_pushing := player.is_on_wall() and direction.dot(-player.get_wall_normal()) > 0.5
	_pushing = _pushing + delta if is_pushing else 0.0


func _leave_water(speed: float) -> Id:
	player.velocity.y = speed
	player.jumped.emit()
	return Id.AIR


## The upward speed that reaches the ledge the player is swimming at, or 0.
func _climb_velocity() -> float:
	var direction := player.input.planar_direction()
	if direction == Vector3.ZERO:
		return 0.0
	if player.test_move(player.global_transform, Vector3.UP * tuning.climb_out_height):
		return 0.0
	var above := player.global_transform.translated(Vector3.UP * tuning.climb_out_height)
	# Rounded rocks have their first level spot further in than walls and decks.
	for depth: float in LEDGE_DEPTHS:
		if player.test_move(above, direction * depth):
			return 0.0
		var ledge := KinematicCollision3D.new()
		if not player.test_move(above.translated(direction * depth), Vector3.DOWN * tuning.climb_out_height, ledge):
			continue
		if ledge.get_normal().y < 0.7 or not ledge.get_collider() is StaticBody3D:
			continue
		var height := tuning.climb_out_height - ledge.get_travel().length()
		return sqrt(2.0 * tuning.gravity * (height + 0.35))
	return 0.0
