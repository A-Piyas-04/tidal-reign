class_name SentinelDrone
extends Enemy
## Autonomous guard machine that works in air and water. Orbits at range and
## charges a slow, explosive shock bolt. It has to turn its eye on the player
## first: the charge and the bolt come from the front. Shots bounce off its
## armour more than blades do, and it can be grabbed and thrown at others.

## Loaded when it appears: a preload would tie scripts and scenes in a circle.
const BOLT := "res://scenes/enemies/shock_bolt.tscn"
## Which parts of its flight it tries to keep, best first.
const COURSES: Array[Vector3] = [Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]
const LOOK_AHEAD := 1.6
const PERCH := 4.0
## Metres between the places it considers, how far from the player they may be, and
## how many it looks at in one tick.
const SEARCH_STEP := 1.2
const SEARCH_REACH := 14.0
const SEARCH_PACE := 14
const NOWHERE := Vector3i.MAX
const SIDES: Array[Vector3i] = [Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK, Vector3i.DOWN]

@export var hover_height: float = 1.1
## Seconds out of sight after which it knows where the player went, once a fight is on.
@export var scan_time: float = 1.2
## Eye to player, in degrees, before a charge may begin.
@export var aim_tolerance: float = 9.0
## Beyond this the charge fizzles out and it turns after the player.
@export var lose_angle: float = 38.0
@export var charge_turn: float = 1.9

var _bolt: PackedScene
var _orbit_side: float = 1.0
var _hum: int = 0
var _bob: float = 0.0
var _turn_rate: float = 0.0
## How far the eye is tipped up, in radians.
var _tip: float = 0.0
var _guard_yaw: float = 0.0
## Shares of circling, distance and height in its flight.
var _course: Vector3 = Vector3.ONE
var _look_wait: int = 0
## Places to fly to one after another while the player is hidden.
var _way: Array[Vector3] = []
var _way_time: float = 0.0
## Where it stays for a while after such a search.
var _perch: Vector3 = Vector3.ZERO
var _perch_time: float = 0.0
## The search for such a place: steps to each cell reached so far, and the cell before it.
var _search_from: Vector3 = Vector3.ZERO
var _steps: Dictionary[Vector3i, int] = {}
var _before: Dictionary[Vector3i, Vector3i] = {}
var _frontier: Array[Array] = []
## Spots round the player that a good place sees as well, and the best place that does not.
var _beside: Array[Vector3] = []
var _fallback: Vector3i = Vector3i.ZERO
var _enough: int = 0


func _ready() -> void:
	super()
	_bolt = load(BOLT)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_orbit_side = 1.0 if randf() < 0.5 else -1.0
	_bob = randf() * TAU
	(func() -> void: _guard_yaw = rotation.y).call_deferred()
	_hum = Audio.start_loop(&"drone_hum_loop", self)


## Where the eye and the muzzle point.
func front() -> Vector3:
	return Basis.from_euler(Vector3(_tip, rotation.y, 0.0)) * Vector3.FORWARD


## Turns eye and shell towards a point, with a start and a stop.
func _watch(point: Vector3, rate: float, delta: float) -> void:
	var offset := point - get_aim_point()
	var flat := Vector2(offset.x, offset.z).length()
	var error := angle_difference(rotation.y, atan2(-offset.x, -offset.z)) if flat > 0.3 else 0.0
	_turn_rate = move_toward(_turn_rate, clampf(error * 6.0, -rate, rate), 14.0 * delta)
	rotation.y = wrapf(rotation.y + _turn_rate * delta, -PI, PI)
	_tip = rotate_toward(_tip, clampf(atan2(offset.y, flat), -1.1, 0.9), rate * delta)
	(visual as DroneVisual).tip = _tip


func _off_target() -> float:
	return rad_to_deg(front().angle_to(target.get_aim_point() - get_aim_point())) if target else 180.0


func _notice_time() -> float:
	return 0.55


func _notice(delta: float) -> void:
	steer(Vector3.ZERO, delta)
	_watch(last_seen, tuning.turn_speed, delta)


func _can_attack() -> bool:
	return super() and _off_target() < aim_tolerance


func _idle(delta: float) -> void:
	_bob += delta
	var goal := Vector3.UP * sin(_bob * 1.6) * 0.3
	if not patrol_points.is_empty():
		var offset := patrol_points[_patrol_index] - global_position
		if offset.length() < 1.0:
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
		goal += offset.normalized() * tuning.move_speed
		_watch(patrol_points[_patrol_index], 1.8, delta)
	else:
		# Sweeps its eye across the place it guards.
		var sweep := Basis(Vector3.UP, _guard_yaw + sin(_bob * 0.45) * 1.1) * Vector3.FORWARD
		_watch(get_aim_point() + sweep * 10.0, 1.2, delta)
	steer(goal, delta)


func _hunt(delta: float) -> void:
	if target == null:
		return
	_bob += delta
	if _sees_target:
		_circle(target.get_aim_point(), delta)
	else:
		_search(delta)


## Circles the player at range, but only where it keeps them in view.
func _circle(centre: Vector3, delta: float) -> void:
	_watch(centre, tuning.turn_speed, delta)
	if _perch_time > 0.0:
		# Keeps the place it had to look for, instead of drifting out of view again.
		_perch_time -= delta
		var place: Vector3 = _way.back() if not _way.is_empty() else global_position
		if _sees_from(place, centre):
			_perch = place
		_forget_way()
		steer((_perch - global_position).limit_length(1.0) * tuning.move_speed, delta)
		return
	_forget_way()
	var offset := centre - global_position
	var flat := Vector3(offset.x, 0.0, offset.z)
	var inward := flat.normalized()
	var closer := 0.0
	if flat.length() > tuning.preferred_range.y:
		closer = 1.0
	elif flat.length() < tuning.preferred_range.x:
		closer = -1.0
	var rise := Vector3.UP * clampf(offset.y + hover_height + sin(_bob * 1.6) * 0.4, -1.0, 1.0)
	_look_wait -= 1
	if _look_wait <= 0:
		_look_wait = 6
		_choose_course(centre, inward, closer, rise)
	var around := inward.cross(Vector3.UP) * _orbit_side * 0.6
	var direction := around * _course.x + inward * closer * _course.y + rise * _course.z
	steer(direction.limit_length(1.0) * tuning.chase_speed, delta)


## Which parts of its flight to keep: circling, distance and height. It gives up
## whatever would take it into a wall or out of sight.
func _choose_course(centre: Vector3, inward: Vector3, closer: float, rise: Vector3) -> void:
	for course: Vector3 in COURSES:
		for side: float in [_orbit_side, -_orbit_side]:
			var direction: Vector3 = inward.cross(Vector3.UP) * side * 0.6 * course.x + inward * closer * course.y + rise * course.z
			var onward := direction.limit_length(1.0) * LOOK_AHEAD
			if _is_open(global_position, global_position + onward) and _sees_from(global_position + onward, centre):
				_course = course
				_orbit_side = side
				return
	_course = Vector3.ZERO


## Out of sight: it flies to the nearest place that looks at where the player is.
func _search(delta: float) -> void:
	_look_wait = 0
	# In a fight its scanner finds the player again after a moment, so cover buys time only.
	if _is_relentless and _unseen_time > scan_time:
		last_seen = target.get_aim_point()
	_watch(last_seen, tuning.turn_speed, delta)
	if _way.is_empty():
		_look_for_view(last_seen)
		steer(Vector3.ZERO, delta)
		return
	while _way.size() > 1 and _is_open(global_position, _way[1]):
		_way.remove_at(0)
	var onward := _way[0] - global_position
	steer(onward.limit_length(1.0) * tuning.chase_speed, delta)
	_way_time += delta
	if onward.length() < 0.35:
		_way.remove_at(0)
	if _way.is_empty() or _way_time > 6.0:
		_forget_way()


func _forget_way() -> void:
	_way.clear()
	_way_time = 0.0
	_frontier.clear()


## Spreads through the open space around it, towards the player first and a few steps
## each tick, until it comes to a place from which [param point] and the ground beside
## it can be seen. The result is the way there.
func _look_for_view(point: Vector3) -> void:
	if _frontier.is_empty():
		_search_from = global_position
		_steps = {Vector3i.ZERO: 0}
		_before.clear()
		_fallback = Vector3i.ZERO
		_beside.clear()
		for side: Vector3i in SIDES:
			if side.y == 0 and Targeting.has_line_of_sight(self, point, point + Vector3(side), target):
				_beside.append(point + Vector3(side))
		_put(Vector3i.ZERO, point)
	var reach := maxf(SEARCH_REACH, _search_from.distance_to(point) + 3.0)
	for i in SEARCH_PACE:
		var cell := _take_nearest()
		if cell == NOWHERE or _fallback != Vector3i.ZERO and _steps.size() > _enough:
			if _fallback != Vector3i.ZERO:
				_go_to(_fallback)
			else:
				_frontier.clear()
			return
		var place := _search_from + cell * SEARCH_STEP
		if cell != Vector3i.ZERO and place.distance_to(point) > 2.4 and _sees_from(place, point):
			if _beside.all(func(spot: Vector3) -> bool: return _sees_from(place, spot)):
				_go_to(cell)
				return
			if _fallback == Vector3i.ZERO:
				_fallback = cell
				_enough = _steps.size() + 150
		for side: Vector3i in SIDES:
			var next := cell + side
			var there := _search_from + next * SEARCH_STEP
			if _steps.has(next) or there.distance_to(point) > reach or not _is_open(place, there):
				continue
			_steps[next] = _steps[cell] + 1
			_before[next] = cell
			_put(next, point)


func _go_to(cell: Vector3i) -> void:
	_forget_way()
	_perch_time = PERCH
	_perch = _search_from + cell * SEARCH_STEP
	while cell != Vector3i.ZERO:
		_way.push_front(_search_from + cell * SEARCH_STEP)
		cell = _before[cell]


## The frontier is kept in rows by the length of the way that leads through a cell.
func _put(cell: Vector3i, point: Vector3) -> void:
	var row := _steps[cell] + int((_search_from + cell * SEARCH_STEP).distance_to(point) / SEARCH_STEP)
	while _frontier.size() <= row:
		_frontier.append([] as Array[Vector3i])
	(_frontier[row] as Array[Vector3i]).append(cell)


func _take_nearest() -> Vector3i:
	for row: Array[Vector3i] in _frontier:
		if not row.is_empty():
			return row.pop_back()
	return NOWHERE


func _sees_from(place: Vector3, point: Vector3) -> bool:
	return Targeting.has_line_of_sight(self, place + Vector3.UP * aim_height, point, target)


## Room for the whole shell all along the way.
func _is_open(from: Vector3, to: Vector3) -> bool:
	return not test_move(Transform3D(global_basis, from), to - from)


func _on_telegraph_started() -> void:
	Audio.play(&"drone_charge", self)


func _telegraph(delta: float) -> void:
	steer(Vector3.ZERO, delta)
	if target == null:
		return
	if _off_target() > lose_angle:
		_attack_wait = 0.6
		_enter(State.HUNT)
		return
	# Leads a little, and stops tracking just before the shot.
	if _state_time < _state_length * 0.85:
		_watch(target.get_aim_point() + target.velocity * 0.18, charge_turn, delta)


func _attack(_delta: float) -> void:
	var muzzle := visual.get_muzzle()
	# From the muzzle to what the eye looks at, so that the two agree up close.
	var distance := clampf(distance_to_target() if target else 20.0, 3.0, 30.0)
	var direction := (get_aim_point() + front() * distance - muzzle).normalized()
	var bolt: EnemyProjectile = _bolt.instantiate()
	get_tree().current_scene.add_child(bolt)
	bolt.launch(muzzle, direction, tuning.projectile_speed, attack_damage(), &"shock", self, tuning.attack_stagger)
	velocity -= direction * 4.0
	visual.play_action(&"fire")
	Audio.play(&"drone_fire", muzzle)
	finish_attack()


func _recover(delta: float) -> void:
	_hunt(delta)


func _drift(delta: float) -> void:
	if state == State.DEAD:
		velocity.y -= 12.0 * delta
	else:
		super(delta)


func _on_defeat() -> void:
	Audio.stop_loop(_hum)
	PickupDrop.maybe(self)
	Fx.spawn(&"drone_sparks", global_position)
	await get_tree().create_timer(0.7, false).timeout
	Explosion.at(self, global_position, 3.0, 25.0, 0b1000100)
	queue_free()


func _exit_tree() -> void:
	super()
	Audio.stop_loop(_hum)
