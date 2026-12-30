class_name Enemy
extends CharacterBody3D
## Shared enemy behaviour: senses, being hit, stagger, being grabbed and thrown,
## and defeat. Subclasses decide how to move and how to attack.

signal defeated
signal alerted

## NOTICE is the moment between hearing or seeing something and joining the fight.
## CAUGHT is being carried by something else, such as the Vortex.
enum State { IDLE, HUNT, TELEGRAPH, ATTACK, RECOVER, STAGGER, GRASPED, DEAD, NOTICE, CAUGHT }

const DEEP_FALL := 9.0
## Damage dealt, and time between attacks, on Easy, Normal and Hard.
const DAMAGE_BY_DIFFICULTY: Array[float] = [0.85, 0.85, 1.0]
const PAUSE_BY_DIFFICULTY: Array[float] = [1.5, 1.25, 1.0]
## How fast the next attack comes closer while the player cannot see this enemy.
const OUT_OF_VIEW_PACE := 0.4
## Half the angle the player's camera is taken to show, in degrees.
const VIEW_CONE := 52.0
## How far a call for help carries.
const CALL_RANGE := 18.0
## The player is told this long before a blow lands.
const WARNING := 0.45
## Keeps bodies in the same field from passing through each other.
const CAUGHT_SPACING := 1.3

@export var tuning: EnemyTuning
@export var visual: EnemyVisual
## Height of the aim point above the origin.
@export var aim_height: float = 0.0
## Height of the health bar above the origin.
@export var bar_height: float = 0.95
@export var hurt_sound: StringName
@export var death_sound: StringName
@export var alert_sound: StringName

var patrol_points: Array[Vector3] = []
var starts_alerted: bool = false
var wake_delay: float = 0.0

var state: State = State.IDLE
## Sent in for a fight: finds the player again instead of forgetting them.
var _is_relentless: bool = false
var health: HealthComponent
var target: Player
var last_seen: Vector3 = Vector3.ZERO

var _state_time: float = 0.0
var _state_length: float = 0.0
var _unseen_time: float = 0.0
var _attack_wait: float = 0.0
var _patrol_index: int = 0
var _thrown: bool = false
var _sense_wait: float = 0.0
var _sees_target: bool = false
## Counts down to joining in after an ally called.
var _called: float = INF
var _field: Node3D
## Turning of the body while helpless, kept apart from where the enemy faces.
var _tumble: Quaternion = Quaternion.IDENTITY
var _spin: Vector3 = Vector3.ZERO
var _flail: float = 0.0
var _visual_rest: Quaternion = Quaternion.IDENTITY
var _is_tumbling: bool = false
## Counts down to the next blow. INF while none is on its way.
var _blow_left: float = INF


func _ready() -> void:
	# Free of the turn of the marker that spawned it: facing is always in world directions.
	top_level = true
	collision_layer = 0b100
	collision_mask = 0b101
	add_to_group(&"targets")
	add_to_group(&"enemies")
	if tuning.can_be_grasped:
		add_to_group(&"graspable")
	if tuning.armored:
		add_to_group(&"armored")
	health = HealthComponent.new()
	health.maximum = tuning.health
	health.resistances = tuning.resistances
	add_child(health)
	health.died.connect(_on_died)
	_attack_wait = randf_range(1.0, tuning.attack_interval.y)
	if visual:
		_visual_rest = visual.quaternion
	# Spread the sight checks of a group over different ticks.
	_sense_wait = randf() * 0.2


func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * aim_height


func is_alive() -> bool:
	return state != State.DEAD


func _physics_process(delta: float) -> void:
	if wake_delay > 0.0:
		wake_delay -= delta
		return
	target = Game.player if is_instance_valid(Game.player) and not Game.player.health.is_dead else null
	_state_time += delta
	if state != State.DEAD:
		_sense(delta)
	_announce_blow(delta)
	match state:
		State.IDLE:
			_idle(delta)
		State.HUNT:
			_attack_wait -= delta * (1.0 if _is_in_view() else OUT_OF_VIEW_PACE)
			_hunt(delta)
			if state == State.HUNT and _attack_wait <= 0.0 and _can_attack() and AttackTurns.request(self):
				_enter(State.TELEGRAPH, tuning.telegraph)
		State.TELEGRAPH:
			_telegraph(delta)
			if state == State.TELEGRAPH:
				_show_telegraph(clampf(_state_time / tuning.telegraph, 0.0, 1.0))
			if state == State.TELEGRAPH and _state_time >= _state_length:
				_enter(State.ATTACK, 0.0)
		State.ATTACK:
			_attack(delta)
		State.RECOVER:
			_recover(delta)
			if _state_time >= _state_length:
				_enter(State.HUNT)
		State.NOTICE:
			_notice(delta)
			if state == State.NOTICE and _state_time >= _state_length:
				_enter(State.HUNT)
		State.CAUGHT:
			_flounder(delta)
		State.STAGGER:
			_drift(delta)
			if _state_time >= _state_length:
				_thrown = false
				_enter(State.HUNT)
		State.DEAD:
			_drift(delta)
	if state != State.GRASPED and state != State.CAUGHT:
		_move(delta)
	_show_tumble(delta)
	if visual:
		visual.set_motion(global_basis.inverse() * velocity, delta)
		visual.settle(delta)


# --- Behaviour for subclasses ---

func _idle(_delta: float) -> void:
	pass


func _hunt(_delta: float) -> void:
	pass


## The moment of noticing. Ends by itself, or earlier if the subclass says so.
func _notice(_delta: float) -> void:
	pass


## How long that moment lasts. Zero goes straight to the hunt.
func _notice_time() -> float:
	return 0.0


## Called every tick in which an enemy that is still calm sees the player.
func _spot_target(_delta: float) -> void:
	alert()


## Moves the body by [member velocity].
func _move(_delta: float) -> void:
	var speed_before := velocity.length()
	move_and_slide()
	if _thrown and get_slide_collision_count() > 0 and speed_before > DEEP_FALL:
		_hit_wall(speed_before, get_slide_collision(0).get_collider())


## A hit or a throw pushes the body.
func _push_by(impulse: Vector3) -> void:
	velocity += impulse


## Move while warning the player. Aim should settle here, not track perfectly.
func _telegraph(_delta: float) -> void:
	pass


## Runs every tick until it calls [method finish_attack].
func _attack(_delta: float) -> void:
	finish_attack()


func _recover(_delta: float) -> void:
	pass


## Uncontrolled movement while staggered or dead.
func _drift(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, 8.0 * delta)


func _can_attack() -> bool:
	return _sees_target and distance_to_target() <= tuning.attack_range


func _on_telegraph_started() -> void:
	pass


## Seconds from the end of the warning to the moment the blow arrives.
func _strike_delay() -> float:
	if tuning.projectile_speed <= 0.0:
		return 0.0
	return distance_to_target() / tuning.projectile_speed


## Tells the player when to dodge, equally long before every kind of blow.
func _announce_blow(delta: float) -> void:
	if state == State.TELEGRAPH and target:
		_blow_left = maxf(_state_length - _state_time, 0.0) + _strike_delay()
	elif _blow_left < INF:
		_blow_left -= delta
	if _blow_left <= WARNING and target:
		target.warn(self, maxf(_blow_left, 0.0))
		# Once is enough: it is set again by the next warning only.
		_blow_left = -INF if state == State.TELEGRAPH else INF


# --- Shared tools ---

func finish_attack() -> void:
	_attack_wait = randf_range(tuning.attack_interval.x, tuning.attack_interval.y) * PAUSE_BY_DIFFICULTY[AttackTurns.difficulty()]
	_enter(State.RECOVER, tuning.recovery)


## Damage of one hit at the chosen difficulty.
func attack_damage() -> float:
	return tuning.damage * DAMAGE_BY_DIFFICULTY[AttackTurns.difficulty()]


func distance_to_target() -> float:
	return get_aim_point().distance_to(target.get_aim_point()) if target else INF


func alert() -> void:
	if state != State.IDLE:
		return
	if target:
		last_seen = target.get_aim_point()
	_unseen_time = 0.0
	if alert_sound != &"":
		Audio.play(alert_sound, global_position)
	if visual:
		visual.play_action(&"alert")
	_called = INF
	var time := _notice_time()
	_enter(State.NOTICE if time > 0.0 else State.HUNT, time)
	alerted.emit()
	for ally in get_tree().get_nodes_in_group(&"enemies"):
		if ally != self and ally is Enemy and (ally as Enemy).global_position.distance_to(global_position) < CALL_RANGE:
			(ally as Enemy).call_to_fight()


## An ally shouts. Nobody reacts at the same instant.
func call_to_fight() -> void:
	if state == State.IDLE and _called == INF:
		_called = randf_range(0.25, 0.95)


## True while the player's camera could show this enemy.
func _is_in_view() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	return (-camera.global_basis.z).angle_to(get_aim_point() - camera.global_position) < deg_to_rad(VIEW_CONE)


func turn_to(direction: Vector3, delta: float, speed: float = tuning.turn_speed) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.001:
		return
	rotation.y = rotate_toward(rotation.y, atan2(-flat.x, -flat.z), speed * delta)


func steer(goal_velocity: Vector3, delta: float) -> void:
	velocity = velocity.move_toward(goal_velocity, tuning.acceleration * delta)


func _enter(next: State, length: float = 0.0) -> void:
	var previous := state
	state = next
	_state_time = 0.0
	_state_length = length
	if previous == State.TELEGRAPH:
		_show_telegraph(0.0)
	if next not in [State.ATTACK, State.RECOVER]:
		# Given up, or knocked out of it.
		_blow_left = INF
	if next == State.TELEGRAPH:
		_on_telegraph_started()
	elif next != State.ATTACK:
		AttackTurns.release(self)


func _show_telegraph(amount: float) -> void:
	if visual:
		visual.set_telegraph(amount)


func _sense(delta: float) -> void:
	if target == null:
		_sees_target = false
		if state in [State.HUNT, State.NOTICE, State.TELEGRAPH, State.ATTACK, State.RECOVER]:
			_enter(State.IDLE)
		return
	_called -= delta
	if state == State.IDLE and _called <= 0.0:
		alert()
	if state == State.IDLE and starts_alerted:
		starts_alerted = false
		_is_relentless = true
		alert()
	_sense_wait -= delta
	if _sense_wait <= 0.0:
		_sense_wait = 0.2
		_sees_target = _can_see(target)
	if _sees_target:
		last_seen = target.get_aim_point()
		_unseen_time = 0.0
		if state == State.IDLE:
			_spot_target(delta)
	else:
		_unseen_time += delta
		if state == State.HUNT and _unseen_time > tuning.memory:
			if _is_relentless:
				last_seen = target.get_aim_point()
				_unseen_time = 0.0
			else:
				_enter(State.IDLE)


func _can_see(player: Player) -> bool:
	var offset := player.get_aim_point() - get_aim_point()
	var distance := offset.length()
	if distance > tuning.sight_range:
		return false
	var in_cone := rad_to_deg((-global_basis.z).angle_to(offset)) <= tuning.sight_cone
	if state == State.IDLE and not in_cone and distance > tuning.hearing_range:
		return false
	return Targeting.has_line_of_sight(self, get_aim_point(), player.get_aim_point(), player)


# --- Being hit, grabbed and defeated ---

func receive_hit(hit: HitInfo) -> bool:
	if not is_alive() or not health.apply(hit):
		return false
	if state != State.CAUGHT:
		_push_by(hit.impulse * (1.0 - tuning.weight))
	if visual:
		visual.show_hit(hit.impulse, [0.45, 0.8, 1.0][Impact.weigh(hit)])
	if not is_alive():
		return true
	alert()
	if hurt_sound != &"":
		Audio.play(hurt_sound, global_position)
	var stagger := hit.stagger * tuning.stagger_factor
	if stagger > 0.12 and state != State.GRASPED and state != State.CAUGHT:
		if visual:
			visual.play_action(&"stagger" if stagger > 0.5 else &"hit")
		_enter(State.STAGGER, stagger)
	return true


func begin_grasp() -> bool:
	if not is_alive():
		return false
	alert()
	_enter(State.GRASPED)
	if visual:
		visual.play_action(&"stagger")
	return true


func move_grasped(goal: Vector3, delta: float) -> void:
	if state != State.GRASPED:
		return
	velocity = WaterGrasp.pull(velocity, goal - get_aim_point(), tuning.weight, delta)
	var hit := move_and_collide(velocity * delta)
	if hit:
		velocity = velocity.slide(hit.get_normal())


func end_grasp(throw_velocity: Vector3) -> void:
	if state != State.GRASPED:
		return
	velocity = throw_velocity * (1.0 - tuning.weight)
	_thrown = throw_velocity != Vector3.ZERO
	_enter(State.STAGGER, 1.4 if _thrown else 0.5)


## Something that moves bodies by itself, such as the Vortex, takes hold. Until
## [method end_caught] the enemy cannot act and only [method move_caught] moves it.
## False if there is nothing left to catch.
func begin_caught(field: Node3D) -> bool:
	if not is_alive():
		return false
	_field = field
	if state == State.CAUGHT:
		return true
	alert()
	_thrown = false
	_enter(State.CAUGHT)
	_flail = 0.0
	# Every body turns its own way.
	_spin = Vector3(randf_range(2.0, 4.0) * _any_sign(), randf_range(1.5, 3.5) * _any_sign(), randf_range(2.0, 4.0) * _any_sign())
	_is_tumbling = true
	return true


## Carries a caught enemy along for one tick, sliding along whatever is in the way.
func move_caught(carried: Vector3, delta: float) -> void:
	if state != State.CAUGHT:
		return
	velocity = carried
	var motion := (carried + _spread_out()) * delta
	for i in 3:
		var hit := move_and_collide(motion)
		if hit == null:
			break
		motion = hit.get_remainder().slide(hit.get_normal())


## Lets go. The enemy flies off, picks itself up and joins the fight again.
func end_caught(throw_velocity: Vector3) -> void:
	if state != State.CAUGHT:
		return
	_field = null
	velocity = throw_velocity
	_thrown = throw_velocity.length() > DEEP_FALL
	_enter(State.STAGGER, 1.3)


func _flounder(delta: float) -> void:
	# The field may vanish without a word, for example when the level changes.
	if not is_instance_valid(_field):
		end_caught(Vector3.ZERO)
		return
	_flail -= delta
	if _flail <= 0.0 and visual:
		_flail = 0.8
		visual.play_action(&"stagger")


func _spread_out() -> Vector3:
	var apart := Vector3.ZERO
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var other := node as Enemy
		if other == null or other == self or other.state != State.CAUGHT:
			continue
		var offset := global_position - other.global_position
		if offset.length() < CAUGHT_SPACING:
			apart += (offset.normalized() if offset.length() > 0.05 else Vector3.RIGHT) * (CAUGHT_SPACING - offset.length()) * 5.0
	return apart


## Turns only the visible body, and brings it upright again afterwards.
func _show_tumble(delta: float) -> void:
	if not _is_tumbling or visual == null:
		return
	if state == State.CAUGHT:
		var turn := _spin + Vector3(sin(_state_time * 3.1), cos(_state_time * 2.3), sin(_state_time * 1.7)) * 1.6
		_tumble = (Quaternion(turn.normalized(), turn.length() * delta) * _tumble).normalized()
	else:
		_tumble = _tumble.slerp(Quaternion.IDENTITY, 1.0 - exp(-5.0 * delta))
		if _tumble.get_angle() < 0.01 or TAU - _tumble.get_angle() < 0.01:
			_tumble = Quaternion.IDENTITY
			_is_tumbling = false
	visual.quaternion = _tumble * _visual_rest


func _any_sign() -> float:
	return 1.0 if randf() < 0.5 else -1.0


func _hit_wall(speed: float, collider: Object) -> void:
	_thrown = false
	receive_hit(HitInfo.create(speed * 1.6, &"grasp", global_position, Vector3.ZERO, Game.player, 0.9))
	if collider is Enemy:
		HitInfo.deliver(collider, HitInfo.create(speed * 1.6, &"grasp", global_position, velocity * 0.4, Game.player, 0.9))


func _on_died(_hit: HitInfo) -> void:
	_enter(State.DEAD)
	remove_from_group(&"targets")
	remove_from_group(&"graspable")
	remove_from_group(&"enemies")
	set_deferred(&"collision_layer", 0)
	collision_mask = 1
	if death_sound != &"":
		Audio.play(death_sound, global_position)
	if visual:
		visual.play_action(&"death")
	_on_defeat()
	defeated.emit()


## Drops, effects and removal. Subclasses may replace the timing.
func _on_defeat() -> void:
	PickupDrop.maybe(self)
	get_tree().create_timer(5.0, false).timeout.connect(queue_free)


func _exit_tree() -> void:
	AttackTurns.release(self)
