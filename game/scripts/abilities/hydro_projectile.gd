class_name HydroProjectile
extends Node3D
## Moves by sweeping a sphere along its whole path each tick, so it cannot
## pass through a target at any speed.

@export_flags_3d_physics var collision_mask: int = 0b1000101
@export var gravity: float = 3.0

var _velocity: Vector3 = Vector3.ZERO
var _definition: AbilityDefinition
var _source: Player
var _time_left: float = 0.0
var _power: float = 1.0
var _shape: SphereShape3D = SphereShape3D.new()


func launch(origin: Vector3, direction: Vector3, definition: AbilityDefinition, source: Player, power: float = 1.0) -> void:
	_power = power
	if power > 1.0:
		scale = Vector3.ONE * sqrt(power)
	_definition = definition
	_source = source
	_velocity = direction * definition.speed
	_time_left = definition.range / definition.speed
	_shape.radius = definition.radius * sqrt(power)
	global_position = origin
	_face_travel()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return
	_velocity.y -= gravity * delta
	var motion := _velocity * delta
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.motion = motion
	query.collision_mask = collision_mask
	query.exclude = [_source.get_rid()] if is_instance_valid(_source) else []
	var space := get_world_3d().direct_space_state
	var travel := space.cast_motion(query)
	if travel[1] >= 1.0:
		global_position += motion
		_face_travel()
		return

	global_position += motion * travel[1]
	query.transform.origin = global_position
	query.motion = Vector3.ZERO
	query.margin = 0.05
	var contact := space.get_rest_info(query)
	_impact(contact)


func _impact(contact: Dictionary) -> void:
	var point: Vector3 = contact.get("point", global_position)
	var normal: Vector3 = contact.get("normal", -_velocity.normalized())
	var target := instance_from_id(contact["collider_id"]) if contact.has("collider_id") else null
	var hit := HitInfo.create(
		_definition.damage * _power, &"projectile", point, _velocity.normalized() * _definition.force * _power, _source,
		_definition.stagger * _power
	)
	hit.normal = normal
	HitInfo.deliver(target, hit)
	Fx.spawn(&"hydro_shot_impact", point, normal, sqrt(_power))
	Audio.play(&"hydro_shot_impact_armor" if target and target.is_in_group(&"armored") else &"hydro_shot_impact", point)
	queue_free()


func _face_travel() -> void:
	var direction := _velocity.normalized()
	if absf(direction.y) < 0.99:
		var size := scale
		look_at(global_position + direction)
		scale = size
