class_name Enemy
extends CharacterBody3D
## Shared enemy behaviour: senses, being hit, stagger, being grabbed and thrown,
## and defeat. Subclasses decide how to move and how to attack.

signal defeated
signal alerted

enum State { IDLE, HUNT, TELEGRAPH, ATTACK, RECOVER, STAGGER, GRASPED, DEAD }

const DEEP_FALL := 9.0

@export var tuning: EnemyTuning
@export var visual: EnemyVisual
## Height of the aim point above the origin.
@export var aim_height: float = 0.0
@export var hurt_sound: StringName
@export var death_sound: StringName
@export var alert_sound: StringName

var patrol_points: Array[Vector3] = []
var starts_alerted: bool = false
var wake_delay: float = 0.0

var state: State = State.IDLE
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


func _ready() -> void:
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
	_attack_wait = randf_range(0.6, tuning.attack_interval.y)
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
	match state:
		State.IDLE:
			_idle(delta)
		State.HUNT:
			_attack_wait -= delta
			_hunt(delta)
			if _attack_wait <= 0.0 and _can_attack() and AttackTurns.request(self):
				_enter(State.TELEGRAPH, tuning.telegraph)
		State.TELEGRAPH:
			_telegraph(delta)
			_show_telegraph(clampf(_state_time / tuning.telegraph, 0.0, 1.0))
			if _state_time >= _state_length:
				_enter(State.ATTACK, 0.0)
		State.ATTACK:
			_attack(delta)
		State.RECOVER:
			_recover(delta)
			if _state_time >= _state_length:
				_enter(State.HUNT)
		State.STAGGER:
			_drift(delta)
			if _state_time >= _state_length:
				_thrown = false
				_enter(State.HUNT)
		State.DEAD:
			_drift(delta)
	if state != State.GRASPED:
		var speed_before := velocity.length()
		move_and_slide()
		if _thrown and get_slide_collision_count() > 0 and speed_before > DEEP_FALL:
			_hit_wall(speed_before)
	if visual:
		visual.set_motion(global_basis.inverse() * velocity, delta)


# --- Behaviour for subclasses ---

func _idle(_delta: float) -> void:
	pass


func _hunt(_delta: float) -> void:
	pass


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


# --- Shared tools ---

func finish_attack() -> void:
	_attack_wait = randf_range(tuning.attack_interval.x, tuning.attack_interval.y)
	_enter(State.RECOVER, tuning.recovery)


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
	_enter(State.HUNT)
	alerted.emit()
	for ally in get_tree().get_nodes_in_group(&"enemies"):
		if ally != self and (ally as Enemy).global_position.distance_to(global_position) < 18.0:
			(ally as Enemy).alert.call_deferred()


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
		if state == State.HUNT:
			_enter(State.IDLE)
		return
	if state == State.IDLE and starts_alerted:
		starts_alerted = false
		alert()
	_sense_wait -= delta
	if _sense_wait <= 0.0:
		_sense_wait = 0.2
		_sees_target = _can_see(target)
	if _sees_target:
		last_seen = target.get_aim_point()
		_unseen_time = 0.0
		if state == State.IDLE:
			alert()
	else:
		_unseen_time += delta
		if state == State.HUNT and _unseen_time > tuning.memory:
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
	velocity += hit.impulse * (1.0 - tuning.weight)
	if not is_alive():
		return true
	alert()
	if hurt_sound != &"":
		Audio.play(hurt_sound, global_position)
	var stagger := hit.stagger * tuning.stagger_factor
	if stagger > 0.12 and state != State.GRASPED:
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
	velocity = ((goal - get_aim_point()) * 8.0).limit_length(16.0)
	move_and_collide(velocity * delta)


func end_grasp(throw_velocity: Vector3) -> void:
	if state != State.GRASPED:
		return
	velocity = throw_velocity * (1.0 - tuning.weight)
	_thrown = throw_velocity != Vector3.ZERO
	_enter(State.STAGGER, 1.4 if _thrown else 0.5)


func _hit_wall(speed: float) -> void:
	_thrown = false
	var collider := get_slide_collision(0).get_collider()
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
