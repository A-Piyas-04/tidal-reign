class_name EnemyProjectile
extends Node3D
## Visible, dodgeable shot that sweeps its path so it cannot skip the player.

@export var impact_effect: StringName = &"bullet_impact"
@export var impact_sound: StringName = &"bullet_impact"
@export var radius: float = 0.12
@export var blast_radius: float = 0.0
@export var lifetime: float = 3.0

var _velocity: Vector3 = Vector3.ZERO
var _hit: HitInfo
var _has_whizzed: bool = false


func launch(from: Vector3, direction: Vector3, speed: float, damage: float, category: StringName, source: Node3D, stagger: float) -> void:
	global_position = from
	_velocity = direction * speed
	_hit = HitInfo.create(damage, category, from, direction * 3.0, source, stagger)
	if absf(direction.y) < 0.99:
		look_at(from + direction)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.motion = _velocity * delta
	query.collision_mask = 0b1000011
	var space := get_world_3d().direct_space_state
	var travel := space.cast_motion(query)
	global_position += query.motion * travel[1]
	_check_near_miss()
	if travel[1] >= 1.0:
		return
	query.transform.origin = global_position
	query.motion = Vector3.ZERO
	query.margin = 0.05
	var contact := space.get_rest_info(query)
	var normal: Vector3 = contact.get("normal", -_velocity.normalized())
	_hit.position = global_position
	_hit.normal = normal
	if blast_radius > 0.0:
		Explosion.at(self, global_position, blast_radius, _hit.damage, 0b1000010)
	elif contact.has("collider_id"):
		HitInfo.deliver(instance_from_id(contact["collider_id"]), _hit)
	Fx.spawn(impact_effect, global_position, normal)
	Audio.play(impact_sound, global_position)
	queue_free()


func _check_near_miss() -> void:
	if _has_whizzed or impact_sound != &"bullet_impact" or not is_instance_valid(Game.player):
		return
	if global_position.distance_to(Game.player.get_aim_point()) < 1.8:
		_has_whizzed = true
		Audio.play(&"bullet_whiz", global_position)
