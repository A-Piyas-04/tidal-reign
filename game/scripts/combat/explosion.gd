class_name Explosion
extends RefCounted
## Area damage with falloff, sound and effect.


static func at(from: Node3D, point: Vector3, radius: float, damage: float, mask: int = 0b1000110) -> void:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, point)
	query.collision_mask = mask
	if from is CollisionObject3D:
		query.exclude = [(from as CollisionObject3D).get_rid()]
	for result in from.get_world_3d().direct_space_state.intersect_shape(query, 24):
		var body := result["collider"] as Node3D
		if body == null or not Targeting.has_line_of_sight(from, point, Targeting.aim_point(body), body):
			continue
		var offset := Targeting.aim_point(body) - point
		var falloff := clampf(1.0 - offset.length() / (radius * 1.3), 0.25, 1.0)
		var push := (offset.normalized() + Vector3.UP * 0.4).normalized() * 11.0 * falloff
		HitInfo.deliver(body, HitInfo.create(damage * falloff, &"shock", point, push, from, 0.6))
	Fx.spawn(&"explosion", point, Vector3.UP, radius / 4.0)
	Fx.shake(0.5)
	Audio.play(&"explosion", point)
