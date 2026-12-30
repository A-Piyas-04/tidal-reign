class_name Sovereign
extends Node3D
## The final boss: a captive leviathan in three phases. Each phase ends when a
## Crown pylon breaks. It moves by script rather than physics, so it can never
## get stuck; the player is hit by explicit reach tests.

signal phase_changed(number: int)
signal opened
signal freed

enum State {
	SLEEP, INTRO, CIRCLE, LUNGE_WARN, LUNGE, TAIL_WARN, TAIL, ORBS_WARN, ORBS,
	WHIRL_WARN, WHIRL, BEAM_WARN, BEAM, STUNNED, RECOVER, PYLON_BREAK, FREED,
}

const ORB: PackedScene = preload("res://scenes/enemies/boss/resonance_orb.tscn")
const DEBRIS: PackedScene = preload("res://scenes/enemies/boss/falling_debris.tscn")
const PILLAR_GROUP := &"boss_pillar"

@export var visual: SovereignVisual
@export var health: HealthComponent
@export var beam: ResonanceBeam
@export var cable: LooseCable
@export var crown: Node3D

@export_group("Arena")
## Middle of the arena floor.
@export var arena: Node3D
@export var arena_radius: float = 34.0
@export var cruise_height: float = 9.0
@export var debris_height: float = 26.0

@export_group("Movement")
@export var circle_radius: float = 21.0
@export var circle_speed: float = 9.0
@export var turn_rate: float = 1.5
@export var lunge_speed: float = 31.0

@export_group("Damage")
@export var bite_damage: float = 24.0
@export var tail_damage: float = 20.0
@export var whirl_damage: float = 8.0
@export var bite_reach: float = 3.4
@export var tail_reach: float = 11.0
## Extra damage taken while stunned.
@export var stunned_multiplier: float = 1.6
@export var stun_time: float = 5.0
@export var overheat_time: float = 6.0

var state: State = State.SLEEP
var phase: int = 1
var velocity: Vector3 = Vector3.ZERO

var _time: float = 0.0
var _length: float = 0.0
var _wait: float = 2.0
var _last_attack: State = State.CIRCLE
var _orbit_side: float = 1.0
var _aim: Vector3 = Vector3.FORWARD
var _has_hit: bool = false
var _count: int = 0
var _next: float = 0.0
var _beam_loop: int = 0
var _said_low: bool = false
var _cable_left: float = 0.0
var _is_long_stun: bool = false


func _ready() -> void:
	health.died.connect(func(_hit: HitInfo) -> void: _break_pylon())
	cable.pulled.connect(_on_cable_pulled)
	beam.source = self
	beam.stop()
	visual.set_pylons(3)


## Wakes the boss and starts the fight. A later phase can be set for tests.
func begin(start_phase: int = 1) -> void:
	phase = start_phase
	health.reset()
	if phase > 1:
		health.current = _phase_floor(phase - 1)
	visual.set_pylons(4 - phase)
	Game.boss_started.emit(&"sovereign", health)
	Audio.music(StringName("mus_boss_%d" % phase), 1.0)
	Audio.play(&"boss_roar", self)
	Fx.shake(0.8)
	visual.play_action(&"roar")
	_enter(State.INTRO, 2.6)
	Audio.say(StringName("boss_%d" % phase))


func is_vulnerable() -> bool:
	return state not in [State.SLEEP, State.INTRO, State.PYLON_BREAK, State.FREED]


func is_open() -> bool:
	return state == State.STUNNED


func take_hit(hit: HitInfo, multiplier: float, on_crown: bool) -> bool:
	if not is_vulnerable():
		return false
	if hit.category == &"burst" and cable.is_loose:
		cable.pull()
	var amount := hit.damage * multiplier * (stunned_multiplier if is_open() else 1.0)
	# A phase always ends exactly at its own limit.
	amount = minf(amount, health.current - _phase_floor(phase))
	health.apply(HitInfo.create(amount, hit.category, hit.position, Vector3.ZERO, hit.source))
	if on_crown:
		Audio.play(&"boss_hurt", self)
		visual.play_action(&"hurt")
	if not _said_low and phase == 3 and health.fraction() < 0.12:
		_said_low = true
		Audio.say(&"boss_low")
	if phase < 3 and health.current <= _phase_floor(phase) + 0.01:
		_break_pylon()
	return true


func _phase_floor(number: int) -> float:
	return health.maximum * [0.66, 0.33, 0.0][number - 1]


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
				_has_hit = false
				_enter(State.TAIL, 0.7)
		State.TAIL:
			_tail()
		State.ORBS_WARN:
			_warn(delta)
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
	global_position += velocity * delta
	_stay_inside()
	visual.set_motion(global_basis.inverse() * velocity, delta)


# --- Choosing what to do ---

func _circle(delta: float) -> void:
	var offset := global_position - arena.global_position
	var ahead := atan2(offset.x, offset.z) + _orbit_side * 0.6
	_swim_to(_point(ahead, circle_radius, cruise_height + sin(_time * 0.7) * 2.5), circle_speed * _pace(), delta)
	if _time >= _wait and is_instance_valid(Game.player) and not Game.player.health.is_dead:
		_choose_attack()


func _choose_attack() -> void:
	var options: Array[State] = [State.LUNGE_WARN, State.LUNGE_WARN, State.ORBS_WARN]
	if phase >= 2:
		options.append(State.WHIRL_WARN)
	if phase >= 3:
		options.append_array([State.BEAM_WARN, State.BEAM_WARN])
	options = options.filter(func(option: State) -> bool: return option != _last_attack)
	var next: State = options.pick_random()
	if _player_distance() < tail_reach and _last_attack != State.TAIL_WARN:
		next = State.TAIL_WARN
	_last_attack = next
	match next:
		State.LUNGE_WARN:
			_start_warning(next, 1.15 / _pace(), &"boss_lunge_warn", &"lunge_warn")
		State.TAIL_WARN:
			_start_warning(next, 0.95 / _pace(), &"boss_tail_warn", &"tail_warn")
		State.ORBS_WARN:
			_start_warning(next, 0.8, &"boss_lunge_warn", &"orbs")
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
	_enter(State.CIRCLE)


func _enter(next: State, length: float = 0.0) -> void:
	state = next
	_time = 0.0
	_length = length
	if next not in [State.LUNGE_WARN, State.TAIL_WARN, State.ORBS_WARN, State.WHIRL_WARN, State.BEAM_WARN]:
		visual.set_telegraph(0.0)


# --- Attacks ---

func _start_lunge() -> void:
	_has_hit = false
	Audio.play(&"boss_lunge", self)
	visual.play_action(&"lunge")
	_enter(State.LUNGE, 46.0 / lunge_speed)


func _lunge(delta: float) -> void:
	velocity = _aim * lunge_speed
	_face(_aim, delta, 6.0)
	var mouth := visual.get_mouth()
	if not _has_hit and is_instance_valid(Game.player):
		var reach := Geometry3D.get_closest_point_to_segment(Game.player.get_aim_point(), mouth, global_position)
		if reach.distance_to(Game.player.get_aim_point()) < bite_reach:
			_has_hit = true
			Audio.play(&"boss_bite", self)
			visual.play_action(&"bite")
			Fx.shake(0.6)
			_hurt_player(bite_damage, _aim * 11.0, 0.5)
	var hit := _cast(mouth, velocity * delta * 1.5, 1.6)
	if hit:
		velocity = -_aim * 5.0
		Fx.shake(1.0)
		Fx.spawn(&"bubbles_burst", mouth, -_aim, 3.0)
		if (hit as Node).is_in_group(PILLAR_GROUP):
			_stun(stun_time)
		else:
			_enter(State.RECOVER, 1.2)
	elif _time >= _length or _is_outside(mouth):
		_enter(State.RECOVER, 1.4)


func _tail() -> void:
	velocity = velocity.lerp(Vector3.ZERO, 0.1)
	rotate_y(TAU / _length * get_physics_process_delta_time())
	if _time > 0.1 and not _has_hit and _player_distance() < tail_reach:
		var offset := Game.player.get_aim_point() - global_position
		# The sweep is flat: rising or diving clears it.
		if absf(offset.y) < 3.2:
			_has_hit = true
			_hurt_player(tail_damage, offset.normalized() * 13.0, 0.45)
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
	var orb: ResonanceOrb = ORB.instantiate()
	get_parent().add_child(orb)
	var spread := Vector3(randf_range(-0.8, 0.8), randf_range(0.0, 0.7), randf_range(-0.8, 0.8))
	orb.launch(visual.get_mouth(), _to_player() + spread, self)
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
				_hurt_player(whirl_damage, -offset.normalized() * 9.0, 0.2)
	if _next <= 0.0:
		_next = 0.75
		_drop_debris(_point(randf() * TAU, sqrt(randf()) * arena_radius * 0.8, 0.0))
	if _time >= _length:
		_loosen_cable()
		_enter(State.RECOVER, 2.2)


func _drop_debris(near: Vector3) -> void:
	var debris: FallingDebris = DEBRIS.instantiate()
	debris.floor_height = arena.global_position.y
	debris.source = self
	debris.position = get_parent_node_3d().to_local(Vector3(near.x, arena.global_position.y + debris_height, near.z))
	get_parent().add_child(debris)


func _aim_beam(delta: float) -> void:
	var player_direction := _to_player()
	if state == State.BEAM:
		# Sweeps across at a steady rate; height follows slowly.
		_aim = _aim.rotated(Vector3.UP, 0.42 * _orbit_side * delta)
	_aim.y = move_toward(_aim.y, player_direction.y, 0.18 * delta)
	_aim = _aim.normalized()
	_face(_aim, delta, 4.0)
	beam.aim(visual.get_mouth(), _aim, delta)


func _stop_beam() -> void:
	beam.stop()
	Audio.stop_loop(_beam_loop)
	_beam_loop = 0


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
	Fx.shake(1.0)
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
	Audio.play(&"boss_roar", self)
	visual.play_action(&"roar")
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
	var offset := goal - global_position
	_drive(offset.limit_length(1.0) * speed, delta, 1.6)
	if face_travel and velocity.length() > 1.0:
		_face(velocity.normalized(), delta)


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


func _hurt_player(damage: float, push: Vector3, stagger: float) -> void:
	Game.player.receive_hit(HitInfo.create(damage, &"boss", Game.player.get_aim_point(), push, self, stagger))


func _exit_tree() -> void:
	_stop_beam()
