class_name Targeting
extends RefCounted
## Finds what the player means to hit. Targets are nodes in the "targets" group
## with a get_aim_point() method.

const SOLID := 1


## The best target within [param reach] and a cone around [param direction].
static func find(from: Node3D, origin: Vector3, direction: Vector3, reach: float, cone_degrees: float, group: StringName = &"targets", nearness: float = 0.6) -> Node3D:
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
		var score := angle / limit + distance / reach * nearness
		if score < best_score:
			best_score = score
			best = candidate
	return best


## What is really hurt when [param body] is hit. Large enemies have several
## parts, and one strike or blast must not count once for each of them.
static func victim_of(body: Node3D) -> Node3D:
	return (body as SovereignHurtbox).sovereign if body is SovereignHurtbox else body


## One body for each thing that can be hurt. Weak points come first, or last.
static func one_each(bodies: Array[Node3D], weak_first: bool = true) -> Array[Node3D]:
	var sorted := bodies.duplicate()
	sorted.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _weakness(a) > _weakness(b) if weak_first else _weakness(a) < _weakness(b))
	var victims: Array[Node3D] = []
	var chosen: Array[Node3D] = []
	for body: Node3D in sorted:
		if not victims.has(victim_of(body)):
			victims.append(victim_of(body))
			chosen.append(body)
	return chosen


static func _weakness(body: Node3D) -> float:
	return (body as SovereignHurtbox).multiplier if body is SovereignHurtbox else 0.0


static func aim_point(target: Node3D) -> Vector3:
	return target.call(&"get_aim_point") if target.has_method(&"get_aim_point") else target.global_position


## Bars and grilles carry the "see_through" metadata: water reaches past them.
static func has_line_of_sight(from: Node3D, origin: Vector3, point: Vector3, target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin, point, SOLID)
	var ignored: Array[RID] = []
	if target is CollisionObject3D:
		ignored.append((target as CollisionObject3D).get_rid())
	for attempt in 4:
		query.exclude = ignored
		var hit := from.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return true
		var body := hit.collider as Node
		if target.is_ancestor_of(body):
			return true
		if not body.has_meta(&"see_through"):
			return false
		ignored.append(hit.rid)
	return false
