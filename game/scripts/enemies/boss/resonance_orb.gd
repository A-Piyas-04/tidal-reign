class_name ResonanceOrb
extends AnimatableBody3D
## Slow homing ball of sound. It turns too slowly to catch a player who dodges
## late, and any hit pops it.

@export var speed: float = 8.5
@export var turn_rate: float = 1.0
@export var lifetime: float = 8.0
@export var damage: float = 11.0
@export var radius: float = 0.7

var _velocity: Vector3 = Vector3.ZERO
var _source: Node3D
var _is_done: bool = false


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 0b100
	collision_mask = 0
	add_to_group(&"targets")


func launch(from: Vector3, direction: Vector3, source: Node3D) -> void:
	global_position = from
	_velocity = direction.normalized() * speed
	_source = source
	reset_physics_interpolation()


func get_aim_point() -> Vector3:
	return global_position


func receive_hit(_hit: HitInfo) -> bool:
	if _is_done:
		return false
	_pop()
	return true


func _physics_process(delta: float) -> void:
	if _is_done:
		return
	lifetime -= delta
	var player := Game.player
	if lifetime <= 0.0 or not is_instance_valid(player):
		_pop()
		return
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
	var arrives := (offset.length() - radius - 0.7) / speed
	if arrives < Enemy.WARNING and angle < 0.6:
		player.warn(self, maxf(arrives, 0.0))
	if offset.length() < radius + 0.7:
		player.receive_hit(HitInfo.create(damage, &"boss", global_position, _velocity.normalized() * 6.0, _source, 0.3))
		_pop()


func _pop() -> void:
	_is_done = true
	Fx.spawn(&"resonance_burst", global_position)
	Audio.play(&"boss_orb_burst", global_position)
	queue_free()
