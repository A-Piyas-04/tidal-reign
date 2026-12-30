class_name ResonanceOrb
extends AnimatableBody3D
## Slow homing ball of sound. It turns too slowly to catch a player who dodges late.
## Shots pop it. A blow at close range, or a well-timed shield, sends it back at
## the boss that made it.

@export var speed: float = 8.5
@export var turn_rate: float = 1.0
@export var lifetime: float = 8.0
@export var damage: float = 11.0
@export var radius: float = 0.7
@export var look: Node3D

@export_group("Sent back")
@export var return_speed: float = 34.0
@export var return_damage: float = 46.0

const GROWTH := 0.3
const RETURNERS: Array[StringName] = [&"blade", &"spear"]
## What the shader of its parts calls the change from the boss's colours to the hero's.
const TURNED := &"turned"

var is_returned: bool = false

var _velocity: Vector3 = Vector3.ZERO
var _source: Node3D
var _is_done: bool = false
## Set while it strikes the player: their shield's own wave must not pop it then.
var _is_touching: bool = false
var _age: float = 0.0
var _weight: int = 1
var _parts: Array[GeometryInstance3D] = []


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 0b100
	collision_mask = 0
	add_to_group(&"targets")
	if look:
		look.scale = Vector3.ONE * 0.05
		for part in look.find_children("*", "GeometryInstance3D", true, false):
			_parts.append(part)


func launch(from: Vector3, direction: Vector3, source: Node3D) -> void:
	global_position = from
	_velocity = direction.normalized() * speed
	_source = source
	_point_along()
	reset_physics_interpolation()


func get_aim_point() -> Vector3:
	return global_position


func receive_hit(hit: HitInfo) -> bool:
	if _is_done or is_returned or _is_touching:
		return false
	if hit and RETURNERS.has(hit.category):
		send_back()
	else:
		_pop()
	return true


## Turns it on its maker. [param weight] says how many counters it is worth.
func send_back(weight: int = 1) -> void:
	is_returned = true
	_weight = weight
	lifetime = 5.0
	_age = maxf(_age, GROWTH)
	remove_from_group(&"targets")
	collision_layer = 0
	_velocity = _way_back() * return_speed * 0.45
	for part in _parts:
		part.set_instance_shader_parameter(TURNED, 1.0)
	Fx.spawn(&"orb_return", global_position, _velocity)
	Audio.play(&"orb_return", global_position)
	Fx.hit_stop(0.075)
	Fx.shake(0.4)
	Fx.quake(0.3)
	Fx.vibrate(0.7, 0.9, 0.18)


func _physics_process(delta: float) -> void:
	if _is_done:
		return
	_age += delta
	lifetime -= delta
	if look:
		look.scale = Vector3.ONE * ease(clampf(_age / GROWTH, 0.05, 1.0), 0.4)
	if lifetime <= 0.0 or not is_instance_valid(Game.player):
		_pop()
	elif is_returned:
		_fly_back(delta)
	else:
		_hunt(delta)


func _hunt(delta: float) -> void:
	var player := Game.player
	var offset := player.get_aim_point() - global_position
	var angle := _velocity.angle_to(offset)
	if angle > 0.01:
		_velocity = _velocity.slerp(offset.normalized() * speed, minf(turn_rate * delta / angle, 1.0))
	var motion := _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + motion * 1.5, 1)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_pop()
		return
	global_position += motion
	_point_along()
	var arrives := (offset.length() - radius - 0.7) / speed
	if arrives < Enemy.WARNING and angle < 0.6:
		player.warn(self, maxf(arrives, 0.0))
	if offset.length() < radius + 0.7:
		_touch(player)


func _touch(player: Player) -> void:
	var hit := HitInfo.create(damage, &"boss", global_position, _velocity.normalized() * 6.0, _source, 0.3)
	_is_touching = true
	player.receive_hit(hit)
	_is_touching = false
	if hit.answer == &"perfect":
		send_back()
	else:
		_pop()


## Straight back through everything: it already cost good timing.
func _fly_back(delta: float) -> void:
	var boss := _source as Boss if is_instance_valid(_source) else null
	if boss == null:
		_pop()
		return
	var pace := move_toward(_velocity.length(), return_speed, return_speed * 2.5 * delta)
	_velocity = _way_back() * pace
	global_position += _velocity * delta
	_point_along()
	if global_position.distance_to(boss.get_counter_point()) < pace * delta + 1.2:
		boss.take_counter(return_damage, global_position, _weight)
		Fx.spawn(&"counter_burst", global_position, -_velocity)
		_pop()


func _way_back() -> Vector3:
	var goal := (_source as Boss).get_counter_point() if is_instance_valid(_source) and _source is Boss else global_position - _velocity
	return (goal - global_position).normalized()


## Its tail streams out behind it.
func _point_along() -> void:
	if look and _velocity.length_squared() > 0.01:
		var way := _velocity.normalized()
		look.global_basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).scaled(look.scale)


func _pop() -> void:
	_is_done = true
	Fx.spawn(&"resonance_burst", global_position)
	Audio.play(&"boss_orb_burst", global_position)
	if is_instance_valid(Game.player) and not is_returned:
		var near := 1.0 - smoothstep(2.0, 14.0, global_position.distance_to(Game.player.global_position))
		Fx.shake(0.35 * near)
	queue_free()
