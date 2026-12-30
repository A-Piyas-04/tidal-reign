class_name SentinelDrone
extends Enemy
## Autonomous guard machine that works in air and water. Orbits at range and
## charges a slow, explosive shock bolt. Shots bounce off its armour more than
## blades do, and it can be grabbed and thrown at others.

const BOLT: PackedScene = preload("res://scenes/enemies/shock_bolt.tscn")

@export var hover_height: float = 2.4

var _orbit_side: float = 1.0
var _hum: int = 0
var _bob: float = 0.0
var _aim: Vector3 = Vector3.FORWARD


func _ready() -> void:
	super()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_orbit_side = 1.0 if randf() < 0.5 else -1.0
	_bob = randf() * TAU
	_hum = Audio.start_loop(&"drone_hum_loop", self)


func _idle(delta: float) -> void:
	_bob += delta
	var goal := Vector3.UP * sin(_bob * 1.6) * 0.3
	if not patrol_points.is_empty():
		var offset := patrol_points[_patrol_index] - global_position
		if offset.length() < 1.0:
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
		goal += offset.normalized() * tuning.move_speed
		turn_to(offset, delta)
	steer(goal, delta)


func _hunt(delta: float) -> void:
	if target == null:
		return
	_bob += delta
	var centre := target.get_aim_point() if _sees_target else last_seen
	var offset := centre - global_position
	turn_to(offset, delta)
	var flat := Vector3(offset.x, 0.0, offset.z)
	var direction := flat.normalized().cross(Vector3.UP) * _orbit_side * 0.6
	if flat.length() > tuning.preferred_range.y:
		direction += flat.normalized()
	elif flat.length() < tuning.preferred_range.x:
		direction -= flat.normalized()
	direction.y = clampf(offset.y + hover_height + sin(_bob * 1.6) * 0.4, -1.0, 1.0)
	if test_move(global_transform, direction.normalized() * 1.2):
		_orbit_side = -_orbit_side
		direction = direction.slide(get_wall_normal() if is_on_wall() else Vector3.UP)
	steer(direction.limit_length(1.0) * tuning.chase_speed, delta)


func _on_telegraph_started() -> void:
	Audio.play(&"drone_charge", self)


func _telegraph(delta: float) -> void:
	steer(Vector3.ZERO, delta)
	if target and _state_time < _state_length * 0.85:
		_aim = (target.get_aim_point() + target.velocity * 0.18 - get_aim_point()).normalized()
	turn_to(_aim, delta, tuning.turn_speed * 2.0)


func _attack(_delta: float) -> void:
	var muzzle := visual.get_muzzle() if visual else get_aim_point()
	var bolt: EnemyProjectile = BOLT.instantiate()
	get_tree().current_scene.add_child(bolt)
	bolt.launch(muzzle, _aim, tuning.projectile_speed, tuning.damage, &"shock", self, tuning.attack_stagger)
	velocity -= _aim * 4.0
	if visual:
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
