class_name Targeting
extends RefCounted
## Finds what the player means to hit. Targets are nodes in the "targets" group
## with a get_aim_point() method.

const SOLID := 1


## The best target within [param reach] and a cone around [param direction].
static func find(from: Node3D, origin: Vector3, direction: Vector3, reach: float, cone_degrees: float, group: StringName = &"targets") -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var limit := deg_to_rad(cone_degrees)
	for node in from.get_tree().get_nodes_in_group(group):
		var candidate := node as Node3D
		if candidate == null or not candidate.is_inside_tree():
			continue
		var offset: Vector3 = aim_point(candidate) - origin
		var distance := offset.length()
		if distance > reach or distance < 0.01:
			continue
		var angle := direction.angle_to(offset)
		if angle > limit or not has_line_of_sight(from, origin, aim_point(candidate), candidate):
			continue
		# Prefer what the player looks at, then what is close.
		var score := angle / limit + distance / reach * 0.6
		if score < best_score:
			best_score = score
			best = candidate
	return best


static func aim_point(target: Node3D) -> Vector3:
	return target.call(&"get_aim_point") if target.has_method(&"get_aim_point") else target.global_position


static func has_line_of_sight(from: Node3D, origin: Vector3, point: Vector3, target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin, point, SOLID)
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	return from.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
