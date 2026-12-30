class_name SurfState
extends MovementState
## Riding on top of the water. Speed is momentum: sprinting builds it, steering
## bends it, wave slopes push it, and once it is gone the water lets go. Riding
## fast off a crest throws the player into the air, and a jump timed on one goes
## much higher.

const CUT_TIME := 0.34

var _cut_left: float = 0.0
var _cut: Vector3 = Vector3.ZERO
var _cut_velocity: Vector3 = Vector3.ZERO
var _peak_climb: float = 0.0
var _crest_left: float = 0.0
var _hop_wait: float = 0.0


func _init(owner: Player) -> void:
	super(owner, Id.SURF)


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0
	_cut_left = 0.0
	_cut_velocity = Vector3.ZERO
	_peak_climb = 0.0
	_crest_left = 0.0
	_hop_wait = tuning.crest_wait


func next_state() -> Id:
	if player.is_on_floor() and player.water_depth < tuning.surf_start_depth - 0.1:
		return Id.GROUND
	if player.water_depth == -INF:
		return Id.AIR
	if player.input.consume_jump():
		return _jump()
	if player.input.descend_held and _can_dive():
		return Id.UNDERWATER
	if _ride_velocity().length() < tuning.surf_minimum_speed and not player.is_sprinting_allowed():
		return Id.SURFACE
	if _crest_left > 0.0 and _hop_wait <= 0.0 and _peak_climb > tuning.crest_climb and is_fast():
		player.velocity.y = _peak_climb * tuning.crest_throw + 2.0
		player.crested.emit()
		return Id.AIR
	return id


func physics_update(delta: float) -> void:
	_hop_wait = maxf(_hop_wait - delta, 0.0)
	var direction := player.input.planar_direction()
	var planar := _ride_velocity()
	var speed := planar.length()
	var heading := planar / speed if speed > 0.5 else direction.normalized()

	if direction != Vector3.ZERO and heading != Vector3.ZERO:
		var turn := heading.signed_angle_to(direction, Vector3.UP)
		heading = heading.rotated(Vector3.UP, clampf(turn, -tuning.surf_steering * delta, tuning.surf_steering * delta))
		# Pulling hard against the direction of travel brakes.
		if absf(turn) > 2.0:
			speed = move_toward(speed, tuning.surf_minimum_speed, tuning.surf_acceleration * delta)

	var ahead := heading * speed * delta
	var climb := WaterRegion.depth_at(player.global_position + ahead) - player.water_depth
	if absf(climb) > 1.0 or speed < 0.5:
		climb = 0.0
	var slope := climb / maxf(speed * delta, 0.001)
	if direction != Vector3.ZERO and player.try_sprint(tuning.surf_cost, delta):
		# Slower up the face of a wave, faster down its back.
		var pace := tuning.surf_speed - clampf(slope * tuning.surf_slope_speed, -3.5, 3.0)
		speed = move_toward(speed, pace * player.speed_factor, tuning.surf_acceleration * delta)
	else:
		speed = maxf(speed - (tuning.surf_coast_drag + slope * tuning.gravity) * delta, 0.0)
	_watch_for_crest(climb / delta, delta)
	_cut_left = maxf(_cut_left - delta, 0.0)
	_cut_velocity = _cut * tuning.surf_cut_speed * (_cut_left / CUT_TIME)
	_set_planar_velocity(heading * speed + _cut_velocity)

	# Follow the wave ahead, and correct towards standing exactly on it.
	var lift := climb / delta + player.water_depth * 9.0
	player.velocity.y = lerpf(player.velocity.y, lift, 1.0 - exp(-14.0 * delta))
	player.turn_towards(heading, tuning.surface_turn_speed, delta)


## A dodge while riding: throws the player sideways without losing speed.
## Returns the side it went to.
func cut() -> StringName:
	var heading := _ride_velocity().normalized()
	var intent := player.input.planar_direction()
	var side := heading.cross(Vector3.UP)
	var goes_right := intent.dot(side) >= 0.0
	_cut = side if goes_right else -side
	_cut_left = CUT_TIME
	return DashState.RIGHT if goes_right else DashState.LEFT


func is_fast() -> bool:
	return _ride_velocity().length() > tuning.surf_speed * 0.8


func _jump() -> Id:
	if not player.stamina.spend(tuning.launch_cost):
		player.velocity.y = tuning.jump_velocity
		player.jumped.emit()
		return Id.AIR
	var from_crest := _crest_left > 0.0 or _peak_climb > tuning.crest_climb * 0.7
	player.velocity.y = tuning.crest_launch_velocity if from_crest else tuning.launch_velocity
	player.launched.emit(from_crest)
	return Id.AIR


## A crest is where a climb gives way. It stays usable for a moment.
func _watch_for_crest(climb_speed: float, delta: float) -> void:
	_crest_left = maxf(_crest_left - delta, 0.0)
	_peak_climb = maxf(_peak_climb, climb_speed)
	if _crest_left <= 0.0 and _peak_climb > tuning.crest_climb * 0.7 and climb_speed < _peak_climb * 0.45:
		_crest_left = 0.18
	elif _crest_left <= 0.0 and climb_speed < 0.0:
		_peak_climb = 0.0


## Velocity along the path, without the sideways throw of a dodge.
func _ride_velocity() -> Vector3:
	return _planar_velocity() - _cut_velocity
