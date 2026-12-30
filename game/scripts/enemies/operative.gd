class_name Operative
extends Enemy
## Armed marine. Notices with his ears and eyes, turns head, chest and feet in
## that order, and only then aims. Shots leave along the barrel, so getting
## behind him makes him stop and turn. Groups spread out, and one moves while
## another fires. Deep water is fatal to them.

## What he does while nothing is wrong, and when something might be.
enum Duty { POST, PATROL, CURIOUS, INVESTIGATE, LOOK_ROUND }

## Loaded when he appears: a preload would tie scripts and scenes in a circle.
const BULLET := "res://scenes/enemies/bullet.tscn"

@export var burst: int = 3
@export var burst_interval: float = 0.13
@export var spread_degrees: float = 1.6
@export var melee_range: float = 1.9
@export var gravity: float = 22.0
@export var laser: MeshInstance3D

@export_group("Aiming")
## The laser shows, and he fires, only with the body and the rifle this close to
## the player, in degrees.
@export var body_tolerance: float = 18.0
@export var rifle_tolerance: float = 12.0
## Turning rates of the feet, in radians per second.
@export var calm_turn: float = 2.1
@export var alert_turn: float = 3.6
@export var aiming_turn: float = 1.5

const ALERT_LINES: Array[StringName] = [&"guard_alert_1", &"guard_alert_2", &"guard_alert_3"]
const SEARCH_LINES: Array[StringName] = [&"guard_search_1", &"guard_search_2", &"guard_search_3"]
const EYE_HEIGHT := 1.62
## Awareness at which he stops and looks towards a sound.
const SUSPICION := 0.3
## Half angles in which he sees, measured from where his head points.
const FIGHT_CONE := 88.0
## Marines closer together than this move apart.
const SPACING := 3.2

# Shared, so a group does not talk over itself.
static var _next_line: int = 0

## 0 is unaware, 1 is certain.
var awareness: float = 0.0

var _bullet: PackedScene
var _agent: NavigationAgent3D
var _body: OperativeVisual
var _shots_left: int = 0
var _next_shot: float = 0.0
var _drowning: float = 0.0
var _travelled: float = 0.0
var _was_searching: bool = false
## Where it goes for a clear view when cover hides the player.
var _flank: Vector3 = Vector3.INF
var _flank_time: float = 0.0
var _turn_rate: float = 0.0
var _is_turning: bool = false
var _off_target: float = 0.0
## Where he stands and shoots from, chosen again every few seconds.
var _spot: Vector3 = Vector3.INF
var _spot_time: float = 0.0
var _duty: Duty = Duty.POST
var _duty_time: float = 0.0
var _post: Vector3 = Vector3.ZERO
var _post_yaw: float = 0.0
var _clue: Vector3 = Vector3.ZERO
var _calm_wait: float = 0.0
var _glance_time: float = 0.0
var _glance: Vector2 = Vector2.ZERO
var _stance_yaw: float = 0.0
## Loudness that is still ringing from a landing or a dash.
var _noise: float = 0.0
var _player_fall: float = 0.0


func _ready() -> void:
	super()
	_bullet = load(BULLET)
	_body = visual as OperativeVisual
	_agent = NavigationAgent3D.new()
	_agent.radius = 0.5
	_agent.path_desired_distance = 0.7
	_agent.target_desired_distance = 1.0
	add_child(_agent)
	laser.visible = false
	alerted.connect(_call_out.bind(ALERT_LINES))
	_glance_time = randf_range(0.3, 1.5)
	_remember_post.call_deferred()


func _physics_process(delta: float) -> void:
	var is_waiting := wake_delay > 0.0
	super(delta)
	_make_footsteps(delta)
	if is_waiting or state == State.GRASPED or state == State.CAUGHT:
		return
	var depth := WaterRegion.depth_at(global_position)
	if depth > 1.3:
		velocity = velocity.lerp(Vector3.DOWN * 1.2, 1.0 - exp(-3.0 * delta))
		_drowning += delta
		if _drowning > 1.2 and is_alive():
			health.apply(HitInfo.create(9999.0, &"burst", global_position, Vector3.ZERO, Game.player))
	else:
		_drowning = 0.0
		velocity.y -= gravity * delta


# --- Senses ---

## Sees what lies in front of his face, not what his body happens to be turned to.
func _can_see(player: Player) -> bool:
	var eye := global_position + Vector3.UP * EYE_HEIGHT
	var offset := player.get_aim_point() - eye
	if offset.length() > tuning.sight_range:
		return false
	var cone := tuning.sight_cone if state == State.IDLE else FIGHT_CONE
	if rad_to_deg(_flat_angle(_body.get_gaze(), offset)) > cone:
		return false
	return Targeting.has_line_of_sight(self, eye, player.get_aim_point(), player)


## Seeing only adds to his awareness; see [method _grow_aware].
func _spot_target(_delta: float) -> void:
	pass


func _sense(delta: float) -> void:
	super(delta)
	_noise = maxf(_noise - delta * 2.0, 0.0)
	if target == null:
		return
	if target.get_state_id() == MovementState.Id.DASH:
		_noise = maxf(_noise, 2.0)
	if target.is_on_floor():
		# A fall ends with a thud.
		_noise = maxf(_noise, clampf(_player_fall / 6.0, 0.0, 2.2))
		_player_fall = 0.0
	else:
		_player_fall = maxf(-target.velocity.y, 0.0)
	if state == State.IDLE:
		_grow_aware(delta)
	elif not _sees_target and _hearing() > 0.0:
		last_seen = target.get_aim_point()


## How loud the player is: 1 is an ordinary run, heard at [member EnemyTuning.hearing_range].
func _loudness() -> float:
	var speed := target.velocity.length()
	var loud := 0.0 if speed < 0.4 else remap(clampf(speed, 2.5, 9.0), 2.5, 9.0, 0.3, 1.9)
	if target.is_submerged():
		loud *= 0.25
	for ability in target.abilities.get_abilities():
		if ability.is_active:
			loud = maxf(loud, 1.5 if ability.definition.id == &"hydro_shield" else 2.6)
	return maxf(loud, _noise)


## 0 when he hears nothing, 1 right next to a loud noise.
func _hearing() -> float:
	var reach := tuning.hearing_range * _loudness()
	return clampf(1.0 - distance_to_target() / reach, 0.0, 1.0) if reach > 0.1 else 0.0


## Certainty fills quickly when the player is close, in front or loud, and slowly
## when they are far off, at the edge of view or creeping up behind.
func _grow_aware(delta: float) -> void:
	var gain := 0.0
	var distance := distance_to_target()
	if _sees_target:
		gain = remap(clampf(distance, 5.0, tuning.sight_range), 5.0, tuning.sight_range, 3.4, 0.65)
		var off := rad_to_deg(_flat_angle(_body.get_gaze(), target.global_position - global_position))
		gain *= 1.0 if off < 35.0 else 0.5
	var heard := _hearing()
	if heard > 0.0:
		gain += 0.35 + heard * 1.4
	elif distance < 2.2:
		gain += 0.2
	if gain > 0.0:
		_clue = target.get_aim_point()
		_calm_wait = 2.0
		# A sound far off makes him look, but only seeing makes him sure.
		var certain := _sees_target or distance < 4.0 or _loudness() > 2.0
		awareness = minf(awareness + gain * delta, 1.0 if certain else maxf(awareness, 0.85))
	else:
		_calm_wait -= delta
		if _calm_wait <= 0.0:
			awareness = maxf(awareness - 0.12 * delta, 0.0)
	if awareness >= 1.0:
		alert()


func _enter(next: State, length: float = 0.0) -> void:
	var previous := state
	super(next, length)
	if next != State.TELEGRAPH and next != State.ATTACK:
		laser.visible = false
	match next:
		State.IDLE:
			if previous != State.IDLE:
				awareness = 0.2
				_body.raise_rifle(false)
				_set_duty(Duty.LOOK_ROUND)
		State.NOTICE:
			awareness = 1.0
		State.STAGGER, State.GRASPED, State.CAUGHT, State.DEAD:
			_body.stop_aiming()
			_body.look_ahead()
			_turn_rate = 0.0


# --- Calm: post, patrol, and wondering about a noise ---

func _idle(delta: float) -> void:
	_duty_time += delta
	if awareness > SUSPICION and _duty in [Duty.POST, Duty.PATROL, Duty.LOOK_ROUND]:
		_set_duty(Duty.CURIOUS)
	match _duty:
		Duty.POST:
			if _flat_distance(_post) > 1.4:
				_body.look_ahead()
				_travel(_post, tuning.move_speed * 0.7, delta, true)
				return
			_walk(Vector3.ZERO, delta)
			_look_about(delta, _post_yaw, true)
			if not patrol_points.is_empty():
				_set_duty(Duty.PATROL)
		Duty.PATROL:
			_patrol(delta)
		Duty.CURIOUS:
			_walk(Vector3.ZERO, delta)
			_body.look_at_point(_clue, 6.0, _duty_time > 0.25)
			if _duty_time > 0.6:
				_face_to(_clue - global_position, calm_turn, delta)
			if _duty_time > 1.7:
				_set_duty(Duty.INVESTIGATE)
		Duty.INVESTIGATE:
			_body.look_at_point(_clue, 4.0)
			if _flat_distance(_clue) < 1.6 or _duty_time > 9.0 or _duty_time > 1.0 and Vector2(velocity.x, velocity.z).length() < 0.2:
				_set_duty(Duty.LOOK_ROUND)
			else:
				_travel(_clue, tuning.move_speed * 0.75, delta, true)
		Duty.LOOK_ROUND:
			_walk(Vector3.ZERO, delta)
			_look_about(delta, _stance_yaw, true)
			if _duty_time > 5.0:
				_set_duty(Duty.POST)


func _set_duty(duty: Duty) -> void:
	_duty = duty
	_duty_time = 0.0
	if duty == Duty.LOOK_ROUND:
		_stance_yaw = rotation.y
		_glance_time = 0.0


func _patrol(delta: float) -> void:
	var goal := patrol_points[_patrol_index]
	if _flat_distance(goal) < 1.2:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		_set_duty(Duty.LOOK_ROUND)
		# Shorter than a real search.
		_duty_time = 2.2
		return
	_glance_time -= delta
	if _glance_time <= 0.0:
		_glance_time = randf_range(1.0, 2.2)
		_glance = Vector2(randf_range(0.5, 1.0) * _any_sign(), 0.0) if randf() < 0.6 else Vector2.ZERO
	_body.look_at_point(_eye() + _gaze_from(rotation.y), 3.0)
	_travel(goal, tuning.move_speed * 0.7, delta, true)


## Looks here and there, and now and then shifts his feet to face another way.
func _look_about(delta: float, middle: float, shifts: bool) -> void:
	_glance_time -= delta
	if _glance_time <= 0.0:
		_glance_time = randf_range(1.1, 2.8)
		# Mostly from one side to the other, so that a glance reads as one.
		var across := -signf(_glance.x) if _glance.x != 0.0 and randf() < 0.75 else _any_sign()
		_glance = Vector2(randf_range(0.3, 1.1) * across, randf_range(-0.12, 0.08))
		if shifts and randf() < 0.4:
			_stance_yaw = wrapf(middle + randf_range(-0.8, 0.8), -PI, PI)
	_body.look_at_point(_eye() + _gaze_from(_stance_yaw if shifts else rotation.y), 3.2, absf(_glance.x) > 0.6)
	_face_to(Basis(Vector3.UP, _stance_yaw) * Vector3.FORWARD, calm_turn * 0.7, delta)


func _gaze_from(yaw: float) -> Vector3:
	return Basis.from_euler(Vector3(_glance.y, yaw + _glance.x, 0.0)) * Vector3.FORWARD * 12.0


# --- Noticing ---

func _notice_time() -> float:
	return 2.2


## Head first, then chest, then feet, and only then the rifle.
func _notice(delta: float) -> void:
	_walk(Vector3.ZERO, delta)
	var offset := last_seen - global_position
	_body.look_at_point(last_seen, 9.0, _state_time > 0.12)
	if _state_time > 0.3:
		_face_to(offset, alert_turn, delta, 8.0)
	if _state_time > 0.55 and _off_body(last_seen) < 60.0:
		_body.raise_rifle(true)
	if _state_time > 0.95 and _off_body(last_seen) < 25.0:
		_enter(State.HUNT)


# --- Fighting ---

func _hunt(delta: float) -> void:
	if target == null:
		return
	if not _sees_target and _unseen_time > 2.0 and not _was_searching:
		_was_searching = true
		_call_out(SEARCH_LINES)
	elif _sees_target:
		_was_searching = false
	if not _sees_target:
		_search(delta)
		return
	_flank = Vector3.INF
	var offset := target.global_position - global_position
	_watch(target.get_aim_point(), delta)
	if _attack_wait <= 0.25 and AttackTurns.is_free(self) and offset.length() < tuning.attack_range:
		# Plants his feet to shoot.
		_walk(Vector3.ZERO, delta)
	elif offset.length() < melee_range + 0.4:
		_walk_safely(-_flat(offset) * tuning.move_speed, delta)
	else:
		_keep_position(offset, delta)


## Faces a point with eyes, rifle and feet, each as far as it can.
func _watch(point: Vector3, delta: float) -> void:
	_body.look_at_point(point, 8.0, true)
	_face_to(point - global_position, alert_turn, delta, 10.0)
	if _off_body(point) < 60.0:
		_body.raise_rifle(true)
		_body.aim_at_point(point, 5.0)
	else:
		_body.stop_aiming()


func _keep_position(offset: Vector3, delta: float) -> void:
	_spot_time -= delta
	var is_there := _spot == Vector3.INF or _flat_distance(_spot) < 0.7
	if _spot_time <= 0.0 or is_there and _is_crowded():
		_spot_time = randf_range(2.4, 4.6)
		_spot = _choose_spot(offset)
	if is_there:
		_walk(Vector3.ZERO, delta)
		return
	var is_far := offset.length() > tuning.preferred_range.y + 3.0
	_travel(_spot, tuning.chase_speed if is_far else tuning.move_speed, delta, false)


## A place in firing range with a clear view, away from the others and better
## still behind something low.
func _choose_spot(offset: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	var has_map := _has_map()
	var here := atan2(-offset.x, -offset.z)
	for i in 10:
		var around := Vector3.BACK.rotated(Vector3.UP, here + randf_range(-1.3, 1.3)) * randf_range(tuning.preferred_range.x, tuning.preferred_range.y)
		var place := Vector3(target.global_position.x, global_position.y, target.global_position.z) + around
		if has_map:
			place = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), place)
		if absf(place.y - global_position.y) > 1.5 or not Targeting.has_line_of_sight(self, place + Vector3.UP * 1.4, target.get_aim_point(), target):
			continue
		var score := -_flat_distance(place) * 0.35
		for ally in _allies():
			var gap := ally.global_position.distance_to(place)
			var spread := rad_to_deg(_flat_angle(ally.global_position - target.global_position, place - target.global_position))
			score += minf(gap, 7.0) * 0.5 + minf(spread, 50.0) * 0.03
		if _is_taken(place):
			score -= 6.0
		var low := place + Vector3.UP * 0.6
		if not Targeting.has_line_of_sight(self, low, target.global_position + Vector3.UP * 0.6, target):
			score += 2.5
		if score > best_score:
			best_score = score
			best = place
	return best


## Somebody else stands there or is on the way there.
func _is_taken(place: Vector3) -> bool:
	for ally: Operative in _allies():
		for theirs: Vector3 in [ally.global_position, ally._flank, ally._spot]:
			if theirs != Vector3.INF and theirs.distance_to(place) < SPACING:
				return true
	return false


func _is_crowded() -> bool:
	return _allies().any(func(ally: Enemy) -> bool: return ally.global_position.distance_to(global_position) < SPACING * 0.7)


func _allies() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node != self and node is Operative and (node as Enemy).is_alive():
			found.append(node)
	return found


## Turns to where the player went, goes there, looks about, then tries the other
## side of whatever hides them.
func _search(delta: float) -> void:
	_flank_time -= delta
	if _unseen_time < 1.1 or _off_body(last_seen) > 75.0 and _flat_distance(last_seen) < 12.0:
		_walk(Vector3.ZERO, delta)
		_watch(last_seen, delta)
		return
	if _is_relentless and _unseen_time > 1.5 and _flank_time <= 0.0:
		_flank_time = 3.0
		last_seen = target.get_aim_point()
		_flank = _find_view(last_seen)
	elif not _is_relentless and _unseen_time > tuning.memory * 0.55 and _flank == Vector3.INF:
		_flank = _find_view(last_seen)
	var goal := last_seen if _flank == Vector3.INF else _flank
	if _flat_distance(goal) < (1.4 if _flank == Vector3.INF else 0.5):
		_walk(Vector3.ZERO, delta)
		_body.stop_aiming()
		# Nothing to see from here after all: try elsewhere soon.
		_flank_time = minf(_flank_time, 0.7)
		_look_about(delta, atan2(-(last_seen.x - global_position.x), -(last_seen.z - global_position.z)), true)
		return
	_stance_yaw = rotation.y
	_body.stop_aiming()
	_body.look_at_point(last_seen, 6.0)
	_travel(goal, tuning.chase_speed, delta, true)


func _find_view(of: Vector3) -> Vector3:
	var map := _agent.get_navigation_map()
	var best := Vector3.INF
	var turn := randf() * TAU
	for i in 12:
		var around := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / 12.0) * (4.0 if i % 2 else 7.5)
		var place := NavigationServer3D.map_get_closest_point(map, Vector3(of.x, global_position.y, of.z) + around)
		# Tops of crates count as walkable too, but there is no way up.
		if absf(place.y - global_position.y) > 1.5 or place.distance_to(global_position) < 1.5:
			continue
		if best != Vector3.INF and place.distance_to(global_position) >= best.distance_to(global_position):
			continue
		if _is_taken(place):
			continue
		if Targeting.has_line_of_sight(self, place + Vector3.UP * 1.5, of, target):
			best = place
	return best


func _can_attack() -> bool:
	return super() and _body.is_rifle_up() and _is_on_target() and Vector2(velocity.x, velocity.z).length() < 1.2


## Body and barrel both point at the player.
func _is_on_target() -> bool:
	return _off_body(target.global_position) < body_tolerance and _off_rifle() < rifle_tolerance


func _on_telegraph_started() -> void:
	_off_target = 0.0


func _strike_delay() -> float:
	return 0.0 if distance_to_target() < melee_range else super()


func _telegraph(delta: float) -> void:
	_walk(Vector3.ZERO, delta)
	# The aim lags behind and settles, so moving sideways beats it.
	if not _hold_aim(7.0, delta):
		return
	if not laser.visible:
		# Warning time only counts while he really has them.
		_state_time = maxf(_state_time - delta, 0.0)


func _attack(delta: float) -> void:
	_walk(Vector3.ZERO, delta)
	if _state_time < 0.02:
		_shots_left = burst
		_next_shot = 0.0
		if target and distance_to_target() < melee_range and _off_body(target.global_position) < 50.0:
			_strike()
			return
	if not _hold_aim(1.6, delta):
		return
	_next_shot -= delta
	if _next_shot > 0.0:
		return
	if _shots_left <= 0:
		finish_attack()
		return
	if not laser.visible:
		_break_off()
		return
	_shots_left -= 1
	_next_shot = burst_interval
	_fire()


## Keeps the rifle on the player. False if they got away from it, in which case he
## has given up the shot and turns after them.
func _hold_aim(pace: float, delta: float) -> bool:
	if target == null:
		return false
	var point := target.get_aim_point() if _sees_target else last_seen
	_body.look_at_point(point, 8.0, true)
	_body.aim_at_point(point, pace)
	_face_to(point - global_position, aiming_turn, delta, 6.0)
	laser.visible = _is_on_target()
	_off_target = 0.0 if laser.visible else _off_target + delta
	if _off_target > 0.45 or _off_body(target.global_position) > 40.0:
		_break_off()
		return false
	if laser.visible:
		_draw_laser()
	return true


func _break_off() -> void:
	_attack_wait = randf_range(0.35, 0.8)
	_enter(State.HUNT)


func _recover(delta: float) -> void:
	_hunt(delta)


func _drift(delta: float) -> void:
	if is_on_floor():
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 18.0 * delta)
		velocity = Vector3(flat.x, velocity.y, flat.z)


func _strike() -> void:
	visual.play_action(&"attack")
	laser.visible = false
	var push := (target.global_position - global_position).normalized() * 6.0 + Vector3.UP * 2.0
	target.receive_hit(HitInfo.create(attack_damage() * 1.5, &"shock", target.get_aim_point(), push, self, 0.35))
	finish_attack()


func _fire() -> void:
	var muzzle := _body.get_muzzle()
	var direction := _body.get_rifle_direction()
	var side := direction.cross(Vector3.UP).normalized()
	var spread := deg_to_rad(spread_degrees)
	direction = direction.rotated(side, randf_range(-spread, spread)).rotated(Vector3.UP, randf_range(-spread, spread))
	var bullet: EnemyProjectile = _bullet.instantiate()
	get_tree().current_scene.add_child(bullet)
	bullet.launch(muzzle, direction, tuning.projectile_speed, attack_damage(), &"bullet", self, tuning.attack_stagger)
	visual.play_action(&"fire")
	Fx.spawn(&"muzzle_flash", muzzle, direction)
	Audio.play(&"rifle_fire", muzzle)


func _draw_laser() -> void:
	var muzzle := _body.get_muzzle()
	var direction := _body.get_rifle_direction()
	var query := PhysicsRayQueryParameters3D.create(muzzle, muzzle + direction * tuning.attack_range * 1.4, 0b11)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = hit["position"] if hit else query.to
	var length := maxf(muzzle.distance_to(end), 0.05)
	laser.global_transform = Transform3D(Basis.looking_at(direction).scaled_local(Vector3(1.0, 1.0, length)), muzzle.lerp(end, 0.5))


# --- Feet ---

## Turns the feet with a start and a stop, once the target is [param slack]
## degrees off. Until then head and chest cover the difference.
func _face_to(direction: Vector3, rate: float, delta: float, slack: float = 28.0) -> void:
	if Vector2(direction.x, direction.z).length() < 0.05:
		return
	var error := angle_difference(rotation.y, atan2(-direction.x, -direction.z))
	if absf(error) > 2.3:
		# Straight behind him either way is as short: he follows his eyes.
		var way := signf(_turn_rate) if absf(_turn_rate) > 0.4 else _body.look_side()
		if way != 0.0 and way != signf(error):
			error += TAU * way
	if absf(error) > deg_to_rad(slack):
		_is_turning = true
	elif absf(error) < deg_to_rad(minf(slack * 0.4, 5.0)):
		_is_turning = false
	var wanted := clampf(error * 6.0, -rate, rate) if _is_turning else 0.0
	_turn_rate = move_toward(_turn_rate, wanted, 18.0 * delta)
	rotation.y = wrapf(rotation.y + _turn_rate * delta, -PI, PI)


func _travel(goal: Vector3, speed: float, delta: float, face_path: bool) -> void:
	_agent.target_position = goal
	var next := _agent.get_next_path_position() if _has_map() else goal
	var direction := next - global_position
	direction.y = 0.0
	if direction.length() < 0.05 or _has_map() and _agent.is_navigation_finished() and goal.distance_to(global_position) < 1.2:
		_walk(Vector3.ZERO, delta)
		return
	if face_path:
		_face_to(direction, alert_turn, delta, 4.0)
		# Does not set off sideways: slow until he faces the way he goes.
		speed *= clampf(1.25 - _off_body(global_position + direction) / 90.0, 0.1, 1.0)
	_walk_safely(direction.normalized() * speed, delta)


## Refuses steps that would walk off an edge.
func _walk_safely(goal: Vector3, delta: float) -> void:
	if goal.length() > 0.1 and is_on_floor():
		var ahead := global_position + goal.normalized() * 0.9 + Vector3.UP * 0.6
		var query := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 2.2, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or WaterRegion.depth_at(hit["position"]) > 0.9:
			goal = Vector3.ZERO
			_spot_time = minf(_spot_time, 0.3)
	_walk(goal, delta)


func _walk(goal: Vector3, delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(goal, tuning.acceleration * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)


func _make_footsteps(delta: float) -> void:
	if not is_on_floor() or not is_alive():
		return
	_travelled += Vector2(velocity.x, velocity.z).length() * delta
	if _travelled < 1.7:
		return
	_travelled = 0.0
	var ground := get_last_slide_collision()
	var surface: String = "metal"
	if ground and ground.get_collider() is Node:
		surface = (ground.get_collider() as Node).get_meta(&"surface", "metal")
	Audio.play(StringName("footstep_" + surface), global_position)


# --- Small tools ---

func _call_out(lines: Array[StringName]) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_line:
		return
	_next_line = now + 14_000
	Audio.say(lines.pick_random())


func _remember_post() -> void:
	_post = global_position
	_post_yaw = rotation.y
	_stance_yaw = rotation.y


func _has_map() -> bool:
	var map := _agent.get_navigation_map()
	return NavigationServer3D.map_get_iteration_id(map) > 0 and not NavigationServer3D.map_get_regions(map).is_empty()


func _eye() -> Vector3:
	return global_position + Vector3.UP * EYE_HEIGHT


## Degrees between where the body faces and a point, seen from above.
func _off_body(point: Vector3) -> float:
	return rad_to_deg(_flat_angle(-global_basis.z, point - global_position))


## Degrees between where the barrel points and the player.
func _off_rifle() -> float:
	var from := _body.get_muzzle()
	if from.distance_to(target.get_aim_point()) < 1.4:
		from = global_position + Vector3.UP * 1.35
	return rad_to_deg(_body.get_rifle_direction().angle_to(target.get_aim_point() - from))


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


static func _flat(direction: Vector3) -> Vector3:
	return Vector3(direction.x, 0.0, direction.z).normalized()


static func _flat_angle(from: Vector3, to: Vector3) -> float:
	return absf(Vector2(from.x, from.z).angle_to(Vector2(to.x, to.z)))
