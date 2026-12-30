class_name Sovereign
extends Boss
## The final boss: a captive leviathan in three phases. Each phase ends when a
## Crown pylon breaks. It moves by script rather than physics, so it can never
## get stuck; the player is hit by explicit reach tests.

enum State {
	SLEEP, INTRO, CIRCLE, LUNGE_WARN, LUNGE, TAIL_WARN, TAIL, ORBS_WARN, ORBS,
	WHIRL_WARN, WHIRL, BEAM_WARN, BEAM, STUNNED, RECOVER, PYLON_BREAK, FREED, APPROACH,
}

const ORB := "res://scenes/enemies/boss/resonance_orb.tscn"
const DEBRIS := "res://scenes/enemies/boss/falling_debris.tscn"
const PILLAR_GROUP := &"boss_pillar"
## It steers for a point this far ahead on its circle.
const LOOK_AHEAD := 0.6
## Turn of the beam in radians per second.
const BEAM_SWEEP := 0.42

@export var visual: SovereignVisual
@export var beam: ResonanceBeam
@export var cable: LooseCable
@export var crown: Node3D
@export var tail: Node3D

@export_group("Arena")
## Middle of the arena floor.
@export var arena: Node3D
@export var arena_radius: float = 34.0
@export var cruise_height: float = 9.0
@export var debris_height: float = 26.0
## The cliffs: no part of the body goes farther out.
@export var wall_radius: float = 44.5

@export_group("Movement")
@export var circle_radius: float = 32.0
@export var circle_speed: float = 9.0
@export var turn_rate: float = 1.5
@export var lunge_speed: float = 31.0

@export_group("Damage")
@export var bite_damage: float = 24.0
@export var tail_damage: float = 20.0
@export var whirl_damage: float = 7.0
@export var bite_reach: float = 3.4
@export var tail_reach: float = 11.0
@export var overheat_time: float = 6.0

var _orb_scene: PackedScene
var _debris_scene: PackedScene
var state: State = State.SLEEP
var velocity: Vector3 = Vector3.ZERO
var steering: SovereignSteering

var _time: float = 0.0
var _length: float = 0.0
var _wait: float = 2.0
var _last_attack: State = State.CIRCLE:
	set(value):
		_attack_before = _last_attack
		_last_attack = value
var _attack_before: State = State.CIRCLE
var _orbit_side: float = 1.0
var _aim: Vector3 = Vector3.FORWARD
var _has_hit: bool = false
var _before: Vector3 = Vector3.INF
## Set once the player has been told about the present attack.
var _is_announced: bool = false
var _count: int = 0
## The water it draws in before it spits, while that can be seen.
var _gather: Node3D
var _next: float = 0.0
var _beam_loop: int = 0
var _said_low: bool = false
var _cable_left: float = 0.0
var _planned: State = State.CIRCLE
## Set while it would rather swim to where it can lunge than attack otherwise.
var _seeks_lunge: bool = false
var _last_yaw: float = 0.0
var _coil: float = 0.0
## Turned per tick.
var _spin: float = 0.0
## Moved out of the way of rock per tick.
var _shove: Vector3 = Vector3.ZERO
## How freely it can turn here, from 0 to 1.
var _freedom: float = 1.0


func _ready() -> void:
	# Not preloaded: scenes and scripts that need each other can stall loading.
	_orb_scene = load(ORB)
	_debris_scene = load(DEBRIS)
	health.died.connect(func(_hit: HitInfo) -> void: _break_pylon())
	cable.pulled.connect(_on_cable_pulled)
	beam.source = self
	beam.countered.connect(_on_beam_countered)
	beam.stop()
	visual.set_pylons(3)


## Wakes the boss and starts the fight. A later phase can be set for tests.
func begin(start_phase: int = 1) -> void:
	phase = start_phase
	steering = SovereignSteering.new(get_tree().get_nodes_in_group(PILLAR_GROUP), arena.global_position)
	steering.wall = wall_radius
	_last_yaw = global_rotation.y
	health.reset()
	if phase > 1:
		health.current = phase_floor(phase - 1)
	visual.set_pylons(4 - phase)
	Game.boss_started.emit(&"sovereign", health)
	Audio.music(StringName("mus_boss_%d" % phase), 1.0)
	_roar()
	_enter(State.INTRO, 2.6)
	Audio.say(StringName("boss_%d" % phase))


func is_vulnerable() -> bool:
	return state not in [State.SLEEP, State.INTRO, State.PYLON_BREAK, State.FREED]


func is_open() -> bool:
	return state == State.STUNNED


func get_counter_point() -> Vector3:
	return visual.get_mouth()


func stagger(seconds: float) -> void:
	_stop_beam()
	_stun(seconds)


func take_hit(hit: HitInfo, multiplier: float, on_weak_point: bool) -> bool:
	if is_vulnerable() and hit.category == &"burst" and cable.is_loose:
		cable.pull()
	return super(hit, multiplier, on_weak_point)


func _on_struck(on_weak_point: bool) -> void:
	visual.flash()
	if on_weak_point:
		Audio.play(&"boss_hurt", self)
		visual.play_action(&"hurt")
	if not _said_low and phase == 3 and health.fraction() < 0.12:
		_said_low = true
		Audio.say(&"boss_low")


func _end_phase() -> void:
	_break_pylon()


func _physics_process(delta: float) -> void:
	_time += delta
	_cable_left -= delta
	if cable.is_loose and _cable_left <= 0.0:
		cable.set_loose(false)
	match state:
		State.INTRO:
			_face(_to_player(), delta)
			_drive(Vector3.ZERO, delta, 2.0)
			if _time >= _length:
				_start_circling(0.8)
		State.CIRCLE:
			_circle(delta)
		State.LUNGE_WARN:
			_warn(delta)
			if _time < _length * 0.8:
				_aim = _to_player()
			_face(_aim, delta, 3.0)
			_drive(-_aim * 3.0, delta, 3.0)
			if _time >= _length:
				_start_lunge()
		State.LUNGE:
			_lunge(delta)
		State.TAIL_WARN:
			_warn(delta)
			_drive(_to_player() * 5.0, delta, 2.0)
			if _time >= _length:
				Audio.play(&"boss_tail", self)
				visual.play_action(&"tail")
				Fx.spawn(&"tail_wave", global_position)
				Impact.quake(global_position, 0.55, 30.0)
				_has_hit = false
				_enter(State.TAIL, 0.7)
		State.TAIL:
			_tail()
		State.ORBS_WARN:
			_warn(delta)
			if is_instance_valid(_gather):
				_gather.global_position = visual.get_mouth()
			_face(_to_player(), delta)
			_drive(Vector3.ZERO, delta, 2.0)
			if _time >= _length:
				_count = 2 + phase
				_next = 0.0
				_enter(State.ORBS, 10.0)
		State.ORBS:
			_fire_orbs(delta)
		State.WHIRL_WARN:
			_warn(delta)
			_swim_to(_point(0.0, 0.0, cruise_height), circle_speed * 1.6, delta)
			if _time >= _length:
				_next = 0.0
				_enter(State.WHIRL, 7.0)
		State.WHIRL:
			_whirl(delta)
		State.BEAM_WARN:
			_warn(delta)
			_drive(Vector3.ZERO, delta, 2.0)
			_aim_beam(delta)
			if _time >= _length:
				beam.start_firing()
				_beam_loop = Audio.start_loop(&"boss_beam_loop", self)
				visual.play_action(&"beam")
				_enter(State.BEAM, 5.8)
		State.BEAM:
			_drive(Vector3.ZERO, delta, 2.0)
			_aim_beam(delta)
			if _time >= _length:
				_stop_beam()
				_stun(overheat_time)
		State.STUNNED:
			_drive(Vector3.DOWN * (0.6 if global_position.y > _point(0, 0, 4.0).y else 0.0), delta, 2.5)
			if _time >= _length:
				visual.set_exposed(false)
				visual.play_action(&"recover")
				_start_circling(1.0)
		State.APPROACH:
			_approach(delta)
		State.RECOVER:
			_swim_to(_point(0.0, 0.0, cruise_height), circle_speed * 0.7, delta)
			if _time >= _length:
				_start_circling(randf_range(0.8, 1.8) / _pace())
		State.PYLON_BREAK:
			_drive(Vector3.UP * 0.8, delta, 1.5)
			if _time >= _length:
				_next_phase()
		State.FREED:
			_drive(Vector3.UP * 0.4, delta, 1.0)
	_announce_blow()
	global_position += velocity * delta
	_stay_inside()
	if steering:
		_keep_clear(delta)
	visual.set_motion(global_basis.inverse() * velocity, delta)


# --- Choosing what to do ---

func _circle(delta: float) -> void:
	var offset := global_position - arena.global_position
	var ahead := atan2(offset.x, offset.z) + _orbit_side * LOOK_AHEAD
	_swim_to(_point(ahead, circle_radius / cos(LOOK_AHEAD), cruise_height + sin(_time * 0.7) * 2.5), circle_speed * _pace(), delta)
	if _time < _wait or not is_instance_valid(Game.player) or Game.player.health.is_dead:
		return
	# Not from between two pillars, unless it takes too long to get through.
	if not steering.is_threading or _time > _wait + 3.0:
		_choose_attack()


func _choose_attack() -> void:
	if _player_distance() < tail_reach and _last_attack != State.TAIL_WARN and steering.has_room(_flat(global_position), 12.5):
		_last_attack = State.TAIL_WARN
		_begin_attack(State.TAIL_WARN)
		return
	var options: Array[State] = [State.ORBS_WARN]
	if _can_lunge():
		options.append_array([State.LUNGE_WARN, State.LUNGE_WARN])
	elif _seeks_lunge:
		# Out here the cliff is in the way of the tail. In the middle it can turn.
		_last_attack = State.LUNGE_WARN
		_planned = State.LUNGE_WARN
		_enter(State.APPROACH, 7.0)
		return
	if phase >= 2:
		options.append(State.WHIRL_WARN)
	if phase >= 3:
		options.append_array([State.BEAM_WARN, State.BEAM_WARN])
	var fresh := options.filter(func(option: State) -> bool: return option != _last_attack)
	if fresh.is_empty() and _time < _wait + 3.0:
		return
	# Three kinds in turn, where the phase has that many.
	var freshest := fresh.filter(func(option: State) -> bool: return option != _attack_before)
	if not freshest.is_empty():
		fresh = freshest
	var next: State = (options if fresh.is_empty() else fresh).pick_random()
	_last_attack = next
	# These two need the middle of the arena, where the whole body can turn.
	if next in [State.WHIRL_WARN, State.BEAM_WARN]:
		_planned = next
		_enter(State.APPROACH, 6.0)
	else:
		_begin_attack(next)


func _can_lunge() -> bool:
	# Not from between two pillars. In the middle, the tail always lies near some.
	if steering.is_threading and steering_place().length() > 7.0:
		return false
	if not steering.can_lunge(steering_place(), _flat(Game.player.global_position)):
		return false
	var way := Game.player.global_position - global_position
	_coil = steering.coil_for(steering_place(), atan2(-way.x, -way.z))
	return _coil != INF


func _approach(delta: float) -> void:
	_swim_to(_point(0.0, 0.0, cruise_height), circle_speed * 1.5, delta)
	if _planned == State.LUNGE_WARN:
		if _can_lunge():
			_begin_attack(State.LUNGE_WARN)
		elif _time >= _length:
			_begin_attack(State.ORBS_WARN)
	elif _flat(global_position).length() < 4.0 or _time >= _length:
		_begin_attack(_planned)


func _begin_attack(next: State) -> void:
	_is_announced = false
	match next:
		State.LUNGE_WARN:
			_start_warning(next, 1.15 / _pace(), &"boss_lunge_warn", &"lunge_warn")
		State.TAIL_WARN:
			_start_warning(next, 0.95 / _pace(), &"boss_tail_warn", &"tail_warn")
		State.ORBS_WARN:
			_start_warning(next, 0.8, &"boss_orb_charge", &"orbs")
			_gather = Fx.spawn(&"orb_gather", visual.get_mouth())
		State.WHIRL_WARN:
			_start_warning(next, 2.0, &"boss_roar", &"whirl")
		State.BEAM_WARN:
			_aim = _to_player().rotated(Vector3.UP, -0.9 * _orbit_side)
			_start_warning(next, 1.4, &"boss_beam_warn", &"beam_warn")
			beam.start_warning()


func _pace() -> float:
	return 1.0 + 0.12 * (phase - 1)


func _start_warning(next: State, length: float, sound: StringName, action: StringName) -> void:
	Audio.play(sound, self)
	visual.play_action(action)
	# Never less than the promised warning.
	_enter(next, maxf(length, 0.75))


func _warn(_delta: float) -> void:
	visual.set_telegraph(clampf(_time / _length, 0.0, 1.0))


func _start_circling(wait: float) -> void:
	_wait = wait
	_orbit_side = -_orbit_side if randf() < 0.35 else _orbit_side
	_seeks_lunge = _last_attack != State.LUNGE_WARN and randf() < 0.5
	_enter(State.CIRCLE)


func _enter(next: State, length: float = 0.0) -> void:
	state = next
	_time = 0.0
	_length = length
	if next not in [State.LUNGE_WARN, State.TAIL_WARN, State.ORBS_WARN, State.WHIRL_WARN, State.BEAM_WARN]:
		visual.set_telegraph(0.0)


# --- Attacks ---

## Tells the player when to dodge, the same moment ahead as for every other enemy.
## Orbs and wreckage announce themselves.
func _announce_blow() -> void:
	if _is_announced or not is_instance_valid(Game.player):
		return
	var left := INF
	match state:
		State.LUNGE_WARN:
			left = _length - _time + _seconds_to_bite()
		State.LUNGE:
			left = _seconds_to_bite() if not _has_hit else INF
		State.TAIL_WARN:
			if _player_distance() < tail_reach * 1.2:
				left = _length - _time + 0.1
		State.BEAM:
			left = _seconds_to_beam()
	if left <= Enemy.WARNING:
		# The beam can come round again.
		_is_announced = state != State.BEAM
		Game.player.warn(self, left)


## How long the jaws need to reach the player along the present aim. INF if they miss.
func _seconds_to_bite() -> float:
	var offset := Game.player.get_aim_point() - visual.get_mouth()
	var along := offset.dot(_aim)
	if along < 0.0 or (offset - _aim * along).length() > bite_reach + 1.5:
		return INF
	return maxf(along - bite_reach, 0.0) / lunge_speed


func _seconds_to_beam() -> float:
	var mouth := visual.get_mouth()
	var offset := Game.player.get_aim_point() - mouth
	var width := beam.radius + 0.35
	if absf(offset.y - _aim.y * offset.length()) > width + 0.6:
		return INF
	var half := width / maxf(offset.length(), 1.0)
	# The whole head swings, so the beam crosses near water faster than it turns.
	var sweep := BEAM_SWEEP * (1.0 + global_position.distance_to(mouth) / maxf(offset.length(), 1.0))
	var angle := _flat(_aim, false).angle_to(_flat(offset, false)) * -_orbit_side
	var arrives := maxf(angle - half, 0.0) / sweep
	if angle < -half or arrives > Enemy.WARNING:
		return INF
	arrives = beam.next_pulse(arrives)
	if arrives > (angle + half) / sweep or arrives <= 0.0:
		return INF
	var query := PhysicsRayQueryParameters3D.create(mouth, mouth + offset, 1)
	return arrives if get_world_3d().direct_space_state.intersect_ray(query).is_empty() else INF


func _start_lunge() -> void:
	_has_hit = false
	Audio.play(&"boss_lunge", self)
	Fx.spawn(&"lunge_wave", global_position, -_aim)
	visual.play_action(&"lunge")
	_enter(State.LUNGE, SovereignSteering.LUNGE_LENGTH / lunge_speed)


func _lunge(delta: float) -> void:
	# Wedged between rocks: it gives up instead of pushing on.
	var is_stuck := _time > 0.25 and global_position.distance_to(_before) < lunge_speed * delta * 0.2
	_before = global_position
	velocity = _aim * lunge_speed
	_face(_aim, delta, 6.0)
	var mouth := visual.get_mouth()
	if not _has_hit and is_instance_valid(Game.player):
		var reach := Geometry3D.get_closest_point_to_segment(Game.player.get_aim_point(), mouth, global_position)
		if reach.distance_to(Game.player.get_aim_point()) < bite_reach:
			_has_hit = true
			Audio.play(&"boss_bite", self)
			visual.play_action(&"bite")
			Fx.spawn(&"pressure_wave", mouth, -_aim, 0.7)
			Impact.quake(mouth, 0.7)
			hurt_player(bite_damage, _aim * 11.0, 0.5)
	var hit := _cast(mouth, velocity * delta * 1.5, 1.6)
	if hit:
		velocity = -_aim * 5.0
		Impact.quake(mouth, 1.0, 60.0)
		Fx.spawn(&"bubbles_burst", mouth, -_aim, 3.0)
		Fx.spawn(&"rock_crash", mouth, -_aim)
		if (hit as Node).is_in_group(PILLAR_GROUP):
			_stun(stun_time)
		else:
			_enter(State.RECOVER, 1.2)
	elif is_stuck or _time >= _length or (_is_outside(mouth) and _flat(mouth).dot(_flat(_aim, false)) > 0.0):
		_enter(State.RECOVER, 1.4)


func _tail() -> void:
	velocity = velocity.lerp(Vector3.ZERO, 0.1)
	rotate_y(TAU / _length * get_physics_process_delta_time())
	if _time > 0.1 and not _has_hit and _player_distance() < tail_reach:
		var offset := Game.player.get_aim_point() - global_position
		# The sweep is flat: rising or diving clears it.
		if absf(offset.y) < 3.2:
			_has_hit = true
			hurt_player(tail_damage, offset.normalized() * 13.0, 0.45)
	if _time >= _length:
		_enter(State.RECOVER, 0.9)


func _fire_orbs(delta: float) -> void:
	_face(_to_player(), delta)
	_drive(Vector3.ZERO, delta, 2.0)
	_next -= delta
	if _next > 0.0:
		return
	if _count <= 0:
		_enter(State.RECOVER, 0.8)
		return
	_count -= 1
	_next = 0.45
	var orb: ResonanceOrb = _orb_scene.instantiate()
	get_parent().add_child(orb)
	var spread := Vector3(randf_range(-0.8, 0.8), randf_range(0.0, 0.7), randf_range(-0.8, 0.8))
	orb.launch(visual.get_mouth(), _to_player() + spread, self)
	velocity -= _to_player() * 2.5
	Fx.shake(0.16)
	Audio.play(&"boss_orb_fire", visual.get_mouth())


func _whirl(delta: float) -> void:
	_swim_to(_point(0.0, 0.0, cruise_height), circle_speed, delta, false)
	rotate_y(2.2 * delta)
	_next -= delta
	var player := Game.player
	if is_instance_valid(player):
		var offset := global_position - player.get_aim_point()
		var strength := 15.0 * smoothstep(arena_radius * 1.2, 8.0, offset.length())
		player.velocity += (offset.normalized() + offset.normalized().cross(Vector3.UP) * 0.5) * strength * delta
		if _next <= 0.0:
			_drop_debris(player.global_position + player.velocity * 0.7)
			if offset.length() < 5.5:
				hurt_player(whirl_damage, -offset.normalized() * 9.0, 0.2)
	if _next <= 0.0:
		_next = 0.75
		for i in 2 if arena_radius > 45.0 else 1:
			_drop_debris(_point(randf() * TAU, sqrt(randf()) * arena_radius * 0.8, 0.0))
	if _time >= _length:
		_loosen_cable()
		_enter(State.RECOVER, 2.2)


func _drop_debris(near: Vector3) -> void:
	var debris: FallingDebris = _debris_scene.instantiate()
	debris.floor_height = arena.global_position.y
	debris.source = self
	debris.position = get_parent_node_3d().to_local(Vector3(near.x, arena.global_position.y + debris_height, near.z))
	get_parent().add_child(debris)


func _aim_beam(delta: float) -> void:
	var player_direction := _to_player()
	if state == State.BEAM:
		# Sweeps across at a steady rate; height follows slowly.
		_aim = _aim.rotated(Vector3.UP, BEAM_SWEEP * _orbit_side * delta)
	_aim.y = move_toward(_aim.y, player_direction.y, 0.18 * delta)
	_aim = _aim.normalized()
	_face(_aim, delta, 4.0)
	beam.aim(visual.get_mouth(), _aim, delta)


func _stop_beam() -> void:
	beam.stop()
	Audio.stop_loop(_beam_loop)
	_beam_loop = 0


## Water is thrown back at its mouth when the beam meets a well-timed shield.
func _on_beam_countered(at: Vector3) -> void:
	var pulse: ResonanceOrb = _orb_scene.instantiate()
	get_parent().add_child(pulse)
	pulse.launch(at, visual.get_mouth() - at, self)
	pulse.send_back(counters_needed)


func _roar() -> void:
	Audio.play(&"boss_roar", self)
	visual.play_action(&"roar")
	Fx.spawn(&"pressure_wave", visual.get_mouth(), Vector3.UP, 2.0)
	Impact.quake(visual.get_mouth(), 0.8, 80.0)


# --- Openings, phases and the end ---

func _stun(seconds: float) -> void:
	Audio.play(&"boss_stunned", self)
	visual.play_action(&"stunned")
	visual.set_exposed(true)
	_enter(State.STUNNED, seconds)
	opened.emit()


func _loosen_cable() -> void:
	if phase == 2:
		cable.set_loose(true)
		_cable_left = 9.0
		Game.show_hint("Pull the loose cable with {ability_grasp}", 5.0)


func _on_cable_pulled() -> void:
	if is_vulnerable() and state != State.STUNNED:
		Fx.spawn(&"drone_sparks", cable.global_position, Vector3.UP, 2.0)
		_stop_beam()
		_stun(stun_time)


func _break_pylon() -> void:
	_stop_beam()
	cable.set_loose(false)
	visual.set_exposed(false)
	visual.set_pylons(3 - phase)
	visual.play_action(&"pylon_break")
	Audio.play(&"boss_pylon_break", self)
	Fx.spawn(&"pylon_break", crown.global_position)
	Fx.spawn(&"pressure_wave", crown.global_position, Vector3.UP, 1.6)
	Impact.quake(crown.global_position, 1.0, 70.0)
	Fx.hit_stop(0.1)
	for orb in get_tree().get_nodes_in_group(&"targets"):
		if orb is ResonanceOrb:
			(orb as ResonanceOrb).receive_hit(null)
	_enter(State.PYLON_BREAK, 3.2)


func _next_phase() -> void:
	if phase >= 3:
		Audio.play(&"boss_freed", self)
		visual.play_action(&"freed")
		_enter(State.FREED)
		Game.boss_ended.emit()
		freed.emit()
		return
	phase += 1
	Audio.play(&"boss_phase", self)
	_roar()
	Audio.music(StringName("mus_boss_%d" % phase), 1.5)
	Audio.say(StringName("boss_%d" % phase))
	_last_attack = State.CIRCLE
	_start_circling(1.6)
	phase_changed.emit(phase)


# --- Movement and geometry ---

func _to_player() -> Vector3:
	if not is_instance_valid(Game.player):
		return -global_basis.z
	return (Game.player.get_aim_point() - visual.get_mouth()).normalized()


func _player_distance() -> float:
	return global_position.distance_to(Game.player.get_aim_point()) if is_instance_valid(Game.player) else INF


func _point(angle: float, radius: float, height: float) -> Vector3:
	return arena.global_position + Vector3(sin(angle) * radius, height, cos(angle) * radius)


func _is_outside(point: Vector3) -> bool:
	var offset := point - arena.global_position
	return Vector2(offset.x, offset.z).length() > arena_radius or offset.y < 1.0


func _stay_inside() -> void:
	var offset := global_position - arena.global_position
	var flat := Vector2(offset.x, offset.z).limit_length(arena_radius)
	global_position = arena.global_position + Vector3(flat.x, clampf(offset.y, 3.0, debris_height), flat.y)


func _drive(goal: Vector3, delta: float, rate: float) -> void:
	velocity = velocity.lerp(goal, 1.0 - exp(-rate * delta))


func _swim_to(goal: Vector3, speed: float, delta: float, face_travel: bool = true) -> void:
	var way := steering.way_to(_flat(goal), _flat(global_position))
	goal = Vector3(arena.global_position.x + way.x, goal.y, arena.global_position.z + way.y)
	var offset := goal - global_position
	var hurry := 1.35 if steering.is_threading else 1.0
	_drive(offset.limit_length(1.0) * speed * hurry, delta, 1.6)
	if face_travel and velocity.length() > 1.0:
		_face(velocity.normalized(), delta, turn_rate * (1.8 if steering.is_threading else 1.0))


## Bends the body along its path, folds the wings where it is tight, and keeps every
## part of it out of the rock.
func _keep_clear(delta: float) -> void:
	var place := _flat(global_position)
	var yaw := global_rotation.y
	if state != State.TAIL:
		yaw = _turn_where_free(place, yaw)
	var rate := clampf(_spin / delta, -4.0, 4.0)
	var bend := clampf(-rate / maxf(velocity.length(), 9.0), -0.09, 0.09)
	var wings := 0.0
	match state:
		State.LUNGE_WARN:
			wings = smoothstep(0.1, 0.6, _time / _length)
			bend = _coil
		State.LUNGE:
			wings = 1.0
			bend = 0.0
		State.TAIL_WARN:
			bend = 0.1 * smoothstep(0.3, 1.0, _time / _length)
		State.TAIL:
			wings = 1.0
			bend = -SovereignSteering.MAXIMUM_CURL
	steering.curl = lerpf(steering.curl, bend, 1.0 - exp(-(9.0 if state == State.TAIL else 2.2) * delta))
	steering.update_wings(place, yaw, place + _flat(velocity, false) * 0.5, wings, delta)
	var change := steering.resolve(place, yaw, state in [State.LUNGE, State.STUNNED])
	_shove = _shove.lerp(Vector3(change.x, 0.0, change.y).limit_length(0.1 + velocity.length() * delta), 0.4)
	global_position += _shove
	_stay_inside()
	# So much body cannot change its turning at once, whatever aim and rock ask for.
	var turn := angle_difference(_last_yaw, yaw) + clampf(change.z, -0.03, 0.03)
	var is_braking := turn * _spin < 0.0 or absf(turn) < absf(_spin)
	_spin = move_toward(_spin, lerpf(_spin, turn, 0.35), 0.04 if state == State.TAIL else (0.008 if is_braking else 0.004))
	rotate_y(angle_difference(global_rotation.y, _last_yaw + _spin))
	if _shove.length_squared() > 0.0000001:
		var out := _shove.normalized()
		velocity -= out * minf(velocity.dot(out), 0.0)
	_last_yaw = global_rotation.y
	visual.set_shape(steering.fold, steering.curl)
	var along := 9.0 - SovereignSteering.NECK
	tail.transform = Transform3D(Basis(Vector3.UP, along * steering.curl) * Basis(Vector3.RIGHT, PI * 0.5), SovereignSteering.deform(Vector3(0, 0, 9), 0.0, steering.curl))


## Turns only as far as the body has room, so that it never pushes against rock.
func _turn_where_free(place: Vector2, wish: float) -> float:
	var turn := angle_difference(_last_yaw, wish)
	var limit := maxf(steering.overlap(place, _last_yaw), -0.5)
	var share := 0.0
	for part: float in [1.0, 0.5, 0.2]:
		if steering.overlap(place, _last_yaw + turn * part) <= limit:
			share = part
			break
	_freedom = move_toward(_freedom, share, 0.07)
	rotate_y(turn * (_freedom - 1.0))
	return _last_yaw + turn * _freedom


## Where the body is, for [SovereignSteering].
func steering_place() -> Vector2:
	return _flat(global_position)


## Seen from above: a place measured from the middle of the arena, or a direction.
func _flat(vector: Vector3, is_place: bool = true) -> Vector2:
	if is_place:
		vector -= arena.global_position
	return Vector2(vector.x, vector.z)


func _face(direction: Vector3, delta: float, rate: float = turn_rate) -> void:
	if direction.length_squared() < 0.01 or absf(direction.y) > 0.97:
		return
	var goal := Basis.looking_at(direction).get_rotation_quaternion()
	global_basis = Basis(global_basis.get_rotation_quaternion().slerp(goal, 1.0 - exp(-rate * delta)))


func _cast(from: Vector3, motion: Vector3, radius: float) -> Object:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, from + motion)
	query.collision_mask = 1
	for result in get_world_3d().direct_space_state.intersect_shape(query, 4):
		if (result["collider"] as Node).is_in_group(PILLAR_GROUP):
			return result["collider"]
	var others := get_world_3d().direct_space_state.intersect_shape(query, 1)
	return others[0]["collider"] if others else null


func _exit_tree() -> void:
	_stop_beam()
