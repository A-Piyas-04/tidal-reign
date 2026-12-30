class_name Razorfin
extends Enemy
## Fast aquatic predator. It swims like a fish: only ever forwards, along its
## nose, and it has to swim round a curve to face another way. It circles the
## player, swings round until they are face to face, glides in as a warning and
## charges in a line that a dash or a side-step beats. It never leaves water.

@export var circle_radius: float = 9.5
@export var charge_speed: float = 15.0
@export var charge_time: float = 1.0
## Seconds at the start of a charge in which it still corrects its line.
@export var homing_time: float = 0.22
## However near it is, the bite never comes sooner than this after the lunge begins.
@export var reaction_time: float = 0.36
@export var homing_rate: float = 1.1
## A bite lands when the tip of the jaws is this close to the player's spine.
@export var bite_range: float = 0.95
## Keeps the body below the surface.
@export var minimum_depth: float = 1.2

@export_group("Swimming")
## How quickly turning starts and stops, in radians per second squared.
@export var turn_response: float = 13.0
## Turning rate while it lines up and warns, when it swims slowly.
@export var slow_turn_rate: float = 2.9
## Turning rate right after a bite, when it peels off past the player.
@export var leaving_turn_rate: float = 3.6
@export_range(10.0, 80.0) var steepest: float = 58.0
@export var warning_speed: float = 1.6

@export_group("Body")
@export var nose_reach: float = 1.28
@export var tail_reach: float = 1.3
@export var body_radius: float = 0.38
## Water left between its flanks and the player's body.
@export var clearance: float = 0.25

const PLAYER_RADIUS := 0.35
## Acceleration of a charge.
const FULL_PULL := 55.0
## Nose to player, in degrees, before a warning may begin.
const FACING := 13.0
## Distances between which a charge may begin.
const CHARGE_ROOM := Vector2(4.6, 12.5)
const FAN_YAWS: Array[float] = [0.0, 28.0, -28.0, 58.0, -58.0, 95.0, -95.0, 140.0, -140.0, 180.0]
const FAN_PITCHES: Array[float] = [0.0, 32.0, -32.0]

var _yaw: float = 0.0
var _pitch: float = 0.0
var _yaw_rate: float = 0.0
var _pitch_rate: float = 0.0
var _speed: float = 0.0
## Speed that outside forces gave it, on top of its own swimming.
var _push: Vector3 = Vector3.ZERO
var _shoved: float = 0.0
var _pressed: float = 0.0
var _orbit_side: float = 1.0
var _orbit_height: float = 0.0
var _home: Vector3 = Vector3.ZERO
var _has_bitten: bool = false
## The player dodged this charge: it can only shoot past now.
var _was_dodged: bool = false
var _charge_pull: float = FULL_PULL
var _passed: float = 0.0
var _is_lining_up: bool = false
## Where it was when it last saw the player, and how long ago that is.
var _saw_from: Vector3 = Vector3.INF
var _blind_time: float = 0.0
var _makes_room: bool = false
var _line_time: float = 0.0
var _probe: SphereShape3D
var _look_wait: int = 0
var _detour: Vector3 = Vector3.ZERO
## Free water ahead, as a share of how far it looks.
var _room_ahead: float = 1.0
var _anchor: Vector3 = Vector3.ZERO
var _anchor_time: float = 0.0
var _escape_time: float = 0.0
var _swim_sound: int = 0
var _call_wait: float = randf_range(1.5, 5.0)
var _swish_wait: float = 0.0


func _ready() -> void:
	super()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_orbit_side = _any_sign()
	_orbit_height = randf_range(-1.5, 1.5)
	_probe = SphereShape3D.new()
	_probe.radius = body_radius * 0.9
	_look_wait = randi() % 4
	_swim_sound = Audio.start_loop(&"razorfin_swim_loop", self)
	health.died.connect(func(_hit: HitInfo) -> void: _hush())
	_take_bearings.call_deferred()


## True while something other than its own swimming moves it.
func is_pushed() -> bool:
	return _push.length() > 0.4 or _shoved > 0.0 or state in [State.GRASPED, State.CAUGHT, State.STAGGER]


func nose_direction() -> Vector3:
	return -global_basis.z


func jaw_tip() -> Vector3:
	return global_position + nose_direction() * nose_reach


## Ends of the line that runs through its body, for measuring distances.
func body_axis() -> PackedVector3Array:
	return [
		global_position + nose_direction() * (nose_reach - body_radius),
		global_position - nose_direction() * (tail_reach - body_radius),
	]


func _physics_process(delta: float) -> void:
	super(delta)
	if is_alive() and wake_delay <= 0.0:
		_make_sounds(delta)


## Water rushes past it as fast as it swims, its tail swishes in sharp turns, and it
## calls now and then, more often when it hunts.
func _make_sounds(delta: float) -> void:
	var pace := clampf(velocity.length() / charge_speed, 0.0, 1.0)
	Audio.set_loop(_swim_sound, lerpf(0.35, 1.5, pace), lerpf(0.78, 1.45, pace))
	_swish_wait -= delta
	if _swish_wait <= 0.0 and absf(_yaw_rate) > 1.3 and state != State.ATTACK:
		_swish_wait = randf_range(0.7, 1.2)
		Audio.play(&"razorfin_swish", self)
	_call_wait -= delta
	if _call_wait <= 0.0 and state in [State.IDLE, State.HUNT, State.RECOVER]:
		_call_wait = randf_range(5.0, 9.0) if state == State.IDLE else randf_range(2.6, 4.8)
		Audio.play(&"razorfin_idle", self)


func _hush() -> void:
	Audio.stop_loop(_swim_sound, 0.5)
	_swim_sound = 0


func _exit_tree() -> void:
	super()
	_hush()


# --- Behaviour ---

func _idle(delta: float) -> void:
	_is_lining_up = false
	if patrol_points.is_empty():
		_orbit(_home, 6.5, tuning.move_speed, delta)
		return
	var goal := patrol_points[_patrol_index]
	if global_position.distance_to(goal) < 2.5:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
	_swim(goal - global_position, tuning.move_speed, delta)


func _hunt(delta: float) -> void:
	if target == null:
		return
	var centre := target.get_aim_point() if _sees_target else last_seen
	var wants_blood := _attack_wait <= 0.0 and _sees_target and target.water_depth > 0.6
	if wants_blood and AttackTurns.request(self):
		_line_up(centre, delta)
		return
	_stop_lining_up()
	if _look_round_the_rock(delta):
		return
	# Swims harder after somebody who gets away.
	var speed := tuning.chase_speed * remap(clampf(global_position.distance_to(centre), circle_radius + 2.0, circle_radius + 7.0), circle_radius + 2.0, circle_radius + 7.0, 1.0, 1.5)
	_orbit(centre + Vector3.UP * (_orbit_height + sin(_state_time * 0.5)), circle_radius, speed, delta)


## Circling behind a rock would go on for ever: once it has lost sight of the
## player it returns to where it last saw them, then goes in, and circles the
## other way from there. True while it does so.
func _look_round_the_rock(delta: float) -> bool:
	if _sees_target:
		_saw_from = global_position
		_blind_time = 0.0
		return false
	if _saw_from == Vector3.INF:
		return false
	if _blind_time < 0.6 and _blind_time + delta >= 0.6:
		_orbit_side = -_orbit_side
	_blind_time += delta
	if _blind_time < 0.6 or _blind_time > 12.0:
		return false
	var goal := _saw_from if _blind_time < 5.0 and global_position.distance_to(_saw_from) > 2.0 else last_seen
	if goal == last_seen:
		_blind_time = maxf(_blind_time, 5.0)
	if global_position.distance_to(last_seen) < 3.0:
		return false
	_swim(_slide_past(goal - global_position), tuning.chase_speed, delta)
	return true


## Swims round until the player is straight ahead and far enough for a charge.
func _line_up(centre: Vector3, delta: float) -> void:
	if not _is_lining_up:
		_is_lining_up = true
		_line_time = 0.0
		_makes_room = false
	_line_time += delta
	if _line_time > 7.0:
		_attack_wait = 1.2
		_orbit_side = -_orbit_side
		_stop_lining_up()
		return
	var offset := centre - global_position
	var distance := offset.length()
	var off_line := rad_to_deg(nose_direction().angle_to(offset))
	if distance < CHARGE_ROOM.x + 0.4 and off_line > FACING:
		_makes_room = true
	elif distance > 8.0:
		_makes_room = false
	if _makes_room:
		# Too close to turn on them: swim off first, past the player and not through.
		_swim(_slide_past(-offset), tuning.chase_speed, delta)
	else:
		_swim(offset, 4.6, delta, slow_turn_rate)


func _stop_lining_up() -> void:
	if _is_lining_up:
		_is_lining_up = false
		AttackTurns.release(self)


func _can_attack() -> bool:
	# Leaving the water is a real escape.
	if not _is_lining_up or not _sees_target or target.water_depth <= 0.6:
		return false
	var offset := target.get_aim_point() - global_position
	var is_near := offset.length() > CHARGE_ROOM.x and offset.length() < minf(CHARGE_ROOM.y, tuning.attack_range)
	return is_near and rad_to_deg(nose_direction().angle_to(offset)) < FACING


func _on_telegraph_started() -> void:
	_is_lining_up = false
	Audio.play(&"razorfin_charge", self)


## From the start of the charge until the jaws arrive.
func _strike_delay() -> float:
	var way := maxf(distance_to_target() - nose_reach - bite_range, 0.0)
	return maxf(reaction_time, way / charge_speed + charge_speed / FULL_PULL * 0.5)


## Glides in slowly with its eyes on the player and its tail wound up.
func _telegraph(delta: float) -> void:
	if target == null:
		return
	var offset := target.get_aim_point() - global_position
	var off_line := rad_to_deg(nose_direction().angle_to(offset))
	if off_line > 65.0 or offset.length() < 2.6 or target.water_depth <= 0.6:
		_attack_wait = 0.7
		_enter(State.HUNT)
		return
	_swim(offset, warning_speed, delta, slow_turn_rate)


func _attack(delta: float) -> void:
	if _state_time < 0.02:
		_has_bitten = false
		_was_dodged = false
		_charge_pull = _fair_acceleration()
		_passed = 0.0
		Audio.play(&"razorfin_lunge", self)
		if visual:
			visual.play_action(&"attack")
	# The line is corrected at the very start only, and a dodge settles the matter.
	_was_dodged = _was_dodged or target != null and target.is_evading()
	var is_homing := target != null and _state_time < homing_time and not _was_dodged
	var wanted := target.get_aim_point() - global_position if is_homing else nose_direction()
	_steer_nose(wanted, homing_rate if is_homing else 0.6, delta)
	_speed = move_toward(_speed, charge_speed, (_charge_pull if _state_time < reaction_time else FULL_PULL) * delta)
	if target:
		if not _was_dodged:
			_try_bite()
		if nose_direction().dot(target.get_aim_point() - global_position) < 0.0:
			_passed += delta
	var ahead := _clear(nose_direction(), nose_reach + 0.4 + _speed * 0.1)
	if _has_bitten or _passed > 0.12 or _state_time >= charge_time or ahead < 1.0:
		_orbit_side = -_orbit_side
		finish_attack()


## Full force, or less if it starts so close that nobody could react in time.
func _fair_acceleration() -> float:
	if target == null:
		return FULL_PULL
	var way := distance_to_target() - nose_reach - bite_range
	return clampf(2.0 * (way - _speed * reaction_time) / (reaction_time * reaction_time), 6.0, FULL_PULL)


func _try_bite() -> void:
	var spine := _nearest_on_player(jaw_tip())
	if jaw_tip().distance_to(spine) > bite_range or nose_direction().angle_to(spine - body_axis()[0]) > deg_to_rad(60.0):
		return
	_has_bitten = true
	Audio.play(&"razorfin_bite", global_position)
	if visual:
		visual.play_action(&"bite")
	var before := target.health.current
	var landed := target.receive_hit(HitInfo.create(attack_damage(), &"bite", spine, nose_direction() * 7.0, self, tuning.attack_stagger))
	_speed = minf(_speed, 5.0)
	if landed and target.health.current >= before:
		# Bounces off a shield.
		_push = -nose_direction() * 6.0


## Peels off past the player in a curve and swims clear before circling again.
func _recover(delta: float) -> void:
	if target == null:
		_swim(nose_direction(), tuning.move_speed, delta)
		return
	var away := global_position - target.get_aim_point()
	if _state_time < 0.2 and nose_direction().dot(away) > 0.0:
		_swim(nose_direction(), tuning.chase_speed, delta)
		return
	var curve := away.normalized() + away.cross(Vector3.UP).normalized() * 0.5 * _orbit_side
	_swim(_slide_past(curve), tuning.chase_speed, delta, leaving_turn_rate if away.length() < 3.5 else tuning.turn_speed)


func _drift(delta: float) -> void:
	if state == State.DEAD:
		velocity = velocity.lerp(Vector3.DOWN * 0.8, 1.0 - exp(-1.8 * delta))
		rotation.z = lerp_angle(rotation.z, PI * 0.9, 1.0 - exp(-1.2 * delta))
		return
	_speed = move_toward(_speed, 0.8, 9.0 * delta)
	_steer_nose(nose_direction(), 1.0, delta)


# --- Swimming ---

## Curves round a point, coming closer or drawing away as needed.
func _orbit(centre: Vector3, radius: float, speed: float, delta: float) -> void:
	var offset := global_position - centre
	var height := offset.y
	offset.y = 0.0
	var outward := offset.normalized() if offset.length() > 0.5 else -nose_direction()
	var around := outward.cross(Vector3.UP) * _orbit_side
	var wanted := around + outward * clampf((radius - offset.length()) / 3.5, -1.4, 1.4)
	wanted.y = clampf(-height / 5.0, -0.7, 0.7)
	_swim(wanted, speed, delta)


## Turns the nose towards [param wanted] and swims where the nose points.
func _swim(wanted: Vector3, speed: float, delta: float, rate: float = tuning.turn_speed) -> void:
	wanted = _find_way(_keep_distance(wanted.normalized()), delta)
	if _room_ahead < 0.95:
		# Slows down for obstacles, which also makes its turns tighter.
		speed = maxf(speed * _room_ahead, 1.4)
		rate = maxf(rate, lerpf(4.2, rate, _room_ahead))
	_steer_nose(wanted, rate, delta)
	_speed = move_toward(_speed, speed, tuning.acceleration * delta)


func _steer_nose(wanted: Vector3, rate: float, delta: float) -> void:
	var limit := deg_to_rad(steepest)
	var yaw_error := 0.0
	if Vector2(wanted.x, wanted.z).length() > 0.12 * wanted.length():
		yaw_error = angle_difference(_yaw, atan2(-wanted.x, -wanted.z))
	var pitch_goal := asin(clampf(wanted.normalized().y, -1.0, 1.0)) if wanted != Vector3.ZERO else 0.0
	pitch_goal = clampf(pitch_goal, -limit, minf(limit, _steepest_climb()))
	var urgent := _pitch > _steepest_climb()
	_yaw_rate = move_toward(_yaw_rate, clampf(yaw_error * 5.0, -rate, rate), turn_response * delta)
	var pitch_rate := 5.0 if urgent else rate * 0.8
	_pitch_rate = move_toward(_pitch_rate, clampf((pitch_goal - _pitch) * 5.0, -pitch_rate, pitch_rate), (60.0 if urgent else turn_response) * delta)
	_yaw = wrapf(_yaw + _yaw_rate * delta, -PI, PI)
	_pitch = clampf(_pitch + _pitch_rate * delta, -limit, limit)
	global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))


## How far up the nose may point without the body breaking the surface.
func _steepest_climb() -> float:
	var depth := WaterRegion.depth_at(global_position)
	if depth == -INF:
		return PI
	var room := depth - minimum_depth - maxf(velocity.y, 0.0) * 0.18
	return clampf(room * 0.4, -0.5, PI)


func _move(delta: float) -> void:
	if state == State.DEAD:
		super(delta)
		return
	_shoved = maxf(_shoved - delta, 0.0)
	_pressed = maxf(_pressed - delta, 0.0)
	_push = _push.lerp(Vector3.ZERO, 1.0 - exp(-(0.9 if _thrown else 4.5) * delta))
	if _push.length() < 0.05:
		_push = Vector3.ZERO
	var depth := WaterRegion.depth_at(global_position)
	if depth > -INF and depth < minimum_depth:
		_push.y = minf(_push.y, (depth - minimum_depth) * 2.0)
	if target:
		_speed = minf(_speed, _free_run() / delta)
	velocity = nose_direction() * _speed + _push
	var hit := move_and_collide(velocity * delta)
	if hit:
		_touch(hit, delta)
	if target:
		_stay_off_player()
	_notice_being_stuck(delta)


func _touch(hit: KinematicCollision3D, delta: float) -> void:
	var speed := velocity.length()
	if _thrown and speed > DEEP_FALL:
		_push = Vector3.ZERO
		_hit_wall(speed, hit.get_collider())
		return
	var normal := hit.get_normal()
	_push = _push.slide(normal)
	_detour = (nose_direction().slide(normal) + normal * 0.5).normalized()
	_look_wait = 0
	if hit.get_collider() is Enemy:
		# Two that meet give way sideways.
		_push += normal * 1.2
	elif absf(nose_direction().dot(normal)) < 0.2:
		move_and_collide(hit.get_remainder().slide(normal))
	else:
		_speed = move_toward(_speed, 1.2, 40.0 * delta)
		_pressed += 2.0 * delta
		if _pressed > 0.35:
			# Nose against a wall for too long: a flick of the body makes room to turn.
			_push += normal * 1.2
			_pressed = 0.0


## How far it can go before its head would touch the player.
func _free_run() -> float:
	var nose := body_axis()[0]
	var gap := body_radius + PLAYER_RADIUS + clearance
	var free := INF
	for axis in _player_axes():
		var offset := Geometry3D.get_closest_point_to_segment(nose, axis[0], axis[1]) - nose
		var ahead := offset.dot(nose_direction())
		var aside := (offset - nose_direction() * ahead).length()
		if ahead > 0.0 and aside < gap:
			free = minf(free, maxf(ahead - sqrt(gap * gap - aside * aside), 0.0))
	return free


## Last resort when the player swims into it: the bodies never share a place.
func _stay_off_player() -> void:
	for attempt in 3:
		for spine in _player_axes():
			var axis := body_axis()
			var nearest := Geometry3D.get_closest_points_between_segments(axis[0], axis[1], spine[0], spine[1])
			var offset := nearest[0] - nearest[1]
			var missing := body_radius + PLAYER_RADIUS + clearance - offset.length()
			if missing <= 0.002:
				continue
			var away := offset.normalized() if offset.length() > 0.02 else global_basis.x * _orbit_side
			var hit := move_and_collide(away * missing)
			if hit and hit.get_collider() is Enemy:
				# Sooner a moment too close to another of its kind than to the player.
				global_position += hit.get_remainder()
			elif hit:
				move_and_collide(hit.get_remainder().slide(hit.get_normal()))
			if missing > 0.03:
				_shoved = 0.15


## The player's upright capsule, and the visible body, which lies flat while swimming.
func _player_axes() -> Array[PackedVector3Array]:
	var middle := target.global_position + Vector3.UP * 0.9
	var axes: Array[PackedVector3Array] = [[middle - Vector3.UP * 0.55, middle + Vector3.UP * 0.55]]
	if target.presentation:
		var up := target.presentation.global_basis.y.normalized()
		axes.append([middle - up * 0.55, middle + up * 0.55] as PackedVector3Array)
	return axes


func _nearest_on_player(point: Vector3) -> Vector3:
	var axis: PackedVector3Array = _player_axes().back()
	return Geometry3D.get_closest_point_to_segment(point, axis[0], axis[1])


## Bends a direction so that it leads past the player instead of through.
func _slide_past(direction: Vector3) -> Vector3:
	var offset := target.get_aim_point() - global_position
	var distance := offset.length()
	direction = direction.normalized()
	if distance > 4.0 or direction.dot(offset) <= 0.0 and nose_direction().dot(offset) <= 0.0:
		return direction
	var inward := offset / maxf(distance, 0.01)
	var aside := nose_direction().slide(inward)
	if aside.length() < 0.25:
		aside = inward.cross(Vector3.UP) * _orbit_side
	return (aside.normalized() + direction.slide(inward) * 0.5 - inward * (0.5 if distance < 2.4 else 0.15)).normalized()


## Gives other razorfins room, and the player too unless it means to bite.
func _keep_distance(wanted: Vector3) -> Vector3:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var other := node as Razorfin
		if other == null or other == self:
			continue
		var offset := global_position - other.global_position
		if offset.length() < 4.0:
			wanted += offset.normalized() * (1.0 - offset.length() / 4.0) * 1.6
	if target and state == State.HUNT and not _is_lining_up and distance_to_target() < 4.5:
		wanted = _slide_past(wanted)
	return wanted.normalized() if wanted.length() > 0.05 else nose_direction()


# --- Finding a way ---

## [param wanted] if the water that way is free, or else the best way round.
func _find_way(wanted: Vector3, delta: float) -> Vector3:
	_escape_time -= delta
	if _escape_time > 0.0:
		_room_ahead = 0.5
		return _detour
	var reach := 2.4 + _speed * 0.75
	_look_wait -= 1
	if _look_wait > 0:
		return _detour if _detour != Vector3.ZERO else wanted
	_look_wait = 4
	_room_ahead = clampf((_clear(nose_direction(), reach) - 0.9) / (reach - 0.9), 0.05, 1.0)
	var goal_room := _clear(wanted, reach) / reach
	if goal_room > 0.97 and _room_ahead > 0.5:
		_detour = Vector3.ZERO
		return wanted
	_detour = _best_way(wanted, reach, 1.0)
	return _detour


func _best_way(wanted: Vector3, reach: float, will: float) -> Vector3:
	var best := wanted
	var best_score := -INF
	var flat := Vector3(wanted.x, 0.0, wanted.z).normalized()
	if flat == Vector3.ZERO:
		flat = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	for pitch in FAN_PITCHES:
		for yaw in FAN_YAWS:
			var way := flat.rotated(Vector3.UP, deg_to_rad(yaw))
			way = way.rotated(way.cross(Vector3.UP).normalized(), deg_to_rad(pitch))
			if pitch > 0.0 and _steepest_climb() < 0.3:
				continue
			var score := _clear(way, reach) / reach * 2.2 + (way.dot(wanted) + way.dot(nose_direction()) * 0.6) * will + way.dot(_detour) * 0.5
			if score > best_score:
				best_score = score
				best = way
	return best


## Metres of free water in a direction, up to [param reach].
func _clear(direction: Vector3, reach: float) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.motion = direction * reach
	query.collision_mask = 1
	return get_world_3d().direct_space_state.cast_motion(query)[0] * reach


## Whatever went wrong: if it hardly moved for a while, it leaves by the widest way.
func _notice_being_stuck(delta: float) -> void:
	_anchor_time += delta
	if _anchor_time < 0.8:
		return
	if global_position.distance_to(_anchor) < 0.4 and state in [State.IDLE, State.HUNT, State.RECOVER]:
		_escape_time = 1.1
		_orbit_side = -_orbit_side
		_detour = _best_way(nose_direction(), 6.0, 0.1)
	_anchor = global_position
	_anchor_time = 0.0


# --- Outside forces ---

func _push_by(impulse: Vector3) -> void:
	_push += impulse


func end_grasp(throw_velocity: Vector3) -> void:
	super(throw_velocity)
	_take_throw()


func end_caught(throw_velocity: Vector3) -> void:
	super(throw_velocity)
	_take_throw()


func _take_throw() -> void:
	if state == State.STAGGER:
		_push = velocity
		_speed = 0.0


## Reads its heading from where it was put.
func _take_bearings() -> void:
	_home = global_position
	_anchor = global_position
	var forward := nose_direction()
	_yaw = atan2(-forward.x, -forward.z)
	_pitch = asin(clampf(forward.y, -1.0, 1.0))
	global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
