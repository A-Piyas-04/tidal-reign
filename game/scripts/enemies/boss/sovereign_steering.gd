class_name SovereignSteering
extends RefCounted
## Keeps the whole Sovereign, not only its head, out of the pillars and the cliffs.
## The body is a chain of circles seen from above. It bends along a curve and can
## fold its wings, which is how something this large slips between the pillars.

## Where bending begins, behind the head.
const NECK := -1.0
const WING_ROOT := 2.3
const MAXIMUM_CURL := 0.15
## Rock is felt this far off, so that contact begins gently.
const SKIN := 1.4
## How tightly it coils before a lunge.
const COIL := 0.1
const LUNGE_LENGTH := 46.0
## Trunk and tail: x, z and radius along the middle line.
const TRUNK: Array[Vector3] = [
	Vector3(0, -9.6, 1.5), Vector3(0, -7.4, 2.5), Vector3(0, -4.6, 3.6), Vector3(0, -1.6, 2.9), Vector3(0, 1.2, 2.6),
	Vector3(0, 3.8, 2.1), Vector3(0, 6.2, 1.6), Vector3(0, 8.8, 1.4), Vector3(0, 11.4, 0.9), Vector3(0, 14.0, 1.2), Vector3(0, 16.6, 1.5),
	Vector3(3.0, 9.0, 0.5), Vector3(-3.0, 9.0, 0.5), Vector3(3.7, 16.9, 0.6), Vector3(-3.7, 16.9, 0.6)]
const WINGS: Array[Vector3] = [
	Vector3(5.2, -2.0, 1.4), Vector3(5.2, 1.2, 1.4), Vector3(8.2, 0.6, 1.5), Vector3(10.9, 3.0, 0.7),
	Vector3(-5.2, -2.0, 1.4), Vector3(-5.2, 1.2, 1.4), Vector3(-8.2, 0.6, 1.5), Vector3(-10.9, 3.0, 0.7)]

## Middle and radius of each pillar, seen from above and from the arena's middle.
var pillars: Array[Vector3] = []
## Distance of the pillars from the middle, and the directions that lead between them.
var ring: float = 0.0
var gaps: Array[Vector2] = []
## Nothing of the body goes farther out than this.
var wall: float = 44.5

## 0 with the wings spread, 1 with them laid back along the body.
var fold: float = 0.0
## Bend of the body, one over its radius in metres.
var curl: float = 0.0
## Set while the body lies between two pillars.
var is_threading: bool = false

var _gap: int = -1


func _init(rocks: Array[Node], middle: Vector3) -> void:
	for rock: Node3D in rocks:
		var place := _flat(rock.global_position - middle)
		var reach := 0.0
		for shape: CollisionShape3D in rock.find_children("*", "CollisionShape3D", true, false):
			# Exported games may not fill in debug meshes, so real rocks go without one.
			var rock_shape := shape.shape as ConcavePolygonShape3D
			for corner in rock_shape.get_faces() if rock_shape else shape.shape.get_debug_mesh().get_faces():
				reach = maxf(reach, _flat(shape.global_transform * corner - middle).distance_to(place))
		pillars.append(Vector3(place.x, place.y, reach))
		ring += place.length() / rocks.size()
	pillars.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.x, a.y) < atan2(b.x, b.y))
	for i in pillars.size():
		var here := pillars[i]
		var next := pillars[(i + 1) % pillars.size()]
		gaps.append((Vector2(here.x, here.y) + Vector2(next.x, next.y)).normalized())


static func _flat(place: Vector3) -> Vector2:
	return Vector2(place.x, place.z)


## Where a point of the resting body is once the wings fold and the body bends. The
## creature shader does the same, so what is seen is what is kept clear.
static func deform(point: Vector3, wings: float, bend: float) -> Vector3:
	var out := maxf(absf(point.x) - WING_ROOT, 0.0)
	point.x -= signf(point.x) * out * 0.8 * wings
	point.z += out * 0.75 * wings
	point.y -= out * 0.3 * wings
	var along := point.z - NECK
	if along <= 0.0 or absf(bend) < 0.0005:
		return point
	var angle := along * bend
	var side := point.x
	return Vector3((1.0 - cos(angle)) / bend + side * cos(angle), point.y, NECK + sin(angle) / bend - side * sin(angle))


## Turns a goal into the next place to head for: around the pillars, and straight
## through the middle of a gap when the goal is on the other side of the ring.
func way_to(goal: Vector2, place: Vector2) -> Vector2:
	if gaps.is_empty():
		return goal
	var was_inside := place.length() < ring
	var stays := (goal.length() < ring) == was_inside
	if stays and not is_threading:
		_gap = -1
		if was_inside or place.distance_to(goal) < 12.0:
			return goal
		# Around the outside, not across.
		var turn := clampf(place.angle_to(goal), -0.6, 0.6)
		return place.normalized().rotated(turn) * maxf(goal.length(), ring + 12.0)
	if _gap < 0:
		_gap = _best_gap(goal if was_inside else place, place)
	var line := gaps[_gap]
	var along := place.dot(line)
	var step := 11.0 if goal.dot(line) > along else -11.0
	return line * (along + step)


## The gap that lies most nearly in the direction of both ends of the way.
func _best_gap(goal: Vector2, place: Vector2) -> int:
	var best := 0
	var best_score := -INF
	for i in gaps.size():
		var score := gaps[i].dot(goal.normalized()) + gaps[i].dot(place) / ring * 0.8
		if score > best_score:
			best_score = score
			best = i
	return best


## Folds the wings ahead of a tight place and spreads them after it.
## [param ahead] is where the body will be shortly.
func update_wings(place: Vector2, yaw: float, ahead: Vector2, wanted: float, delta: float) -> void:
	var need := wanted
	var near := _within_reach(place)
	for spot: Vector2 in [place, ahead]:
		for wing in WINGS:
			var at := spot + _turned(deform(Vector3(wing.x, 0, wing.y), 0.0, curl), yaw)
			for pillar in near:
				var free := at.distance_to(Vector2(pillar.x, pillar.y)) - pillar.z - wing.z
				need = maxf(need, 1.0 - smoothstep(0.6, 3.0, free))
			need = maxf(need, 1.0 - smoothstep(-1.0, 1.0, wall - at.length() - wing.z))
	fold = move_toward(fold, need, delta * (3.2 if need > fold else 0.9))
	is_threading = false
	for part in TRUNK:
		var at := place + _turned(deform(Vector3(part.x, 0, part.y), fold, curl), yaw)
		is_threading = is_threading or absf(at.length() - ring) < 5.0


## True if a lunge along this way either passes every pillar or strikes one squarely
## with the head. Grazing one would drag the body along the rock.
func can_lunge(from: Vector2, to: Vector2) -> bool:
	var way := (to - from).normalized()
	var struck := INF
	var grazed := INF
	for pillar in pillars:
		var offset := Vector2(pillar.x, pillar.y) - from
		var along := offset.dot(way)
		var beside := absf(offset.cross(way))
		if along < 0.0 or along > LUNGE_LENGTH or beside > pillar.z + 2.6:
			continue
		if beside < pillar.z * 0.8 and along > pillar.z + 12.0:
			struck = minf(struck, along)
		else:
			grazed = minf(grazed, along)
	return grazed == INF or struck < grazed


## True if a whole turn on the spot, with the body curled up, would touch nothing.
func has_room(place: Vector2, reach: float) -> bool:
	for pillar in pillars:
		if place.distance_to(Vector2(pillar.x, pillar.y)) < pillar.z + reach:
			return false
	return place.length() + reach < wall


## The pillars that some part of the body could touch from here.
func _within_reach(place: Vector2) -> Array[Vector3]:
	return pillars.filter(func(pillar: Vector3) -> bool: return place.distance_to(Vector2(pillar.x, pillar.y)) < 27.0)


static func _turned(point: Vector3, yaw: float) -> Vector2:
	return Vector2(point.x * cos(yaw) + point.z * sin(yaw), -point.x * sin(yaw) + point.z * cos(yaw))


## How to coil the body so that it can face this way here. INF if it cannot.
func coil_for(place: Vector2, yaw: float) -> float:
	var best := INF
	var least := 0.2
	for bend: float in [curl, 0.0, COIL, -COIL]:
		var depth := _depth(place, yaw, 1.0, bend)
		if depth < least - 0.1:
			least = depth
			best = bend
	return best


## Moves, turns and bends the body out of the rock by the least that will do.
## Returns the change of place in x and y, and of the yaw in z. While
## [param is_ramming], the head may touch a pillar.
func resolve(place: Vector2, yaw: float, is_ramming: bool) -> Vector3:
	var start := Vector3(place.x, place.y, yaw)
	var parts := TRUNK + WINGS
	var near := _within_reach(place)
	for step in 4:
		var is_clear := true
		for index in parts.size():
			var part := parts[index]
			var rest := Vector3(part.x, 0, part.y)
			var arm := _turned(deform(rest, fold, curl), yaw)
			var at := place + arm
			var normal := Vector2.ZERO
			var depth := 0.0
			for pillar in near if not is_ramming or index > 2 else []:
				var from := at - Vector2(pillar.x, pillar.y)
				var gap := from.length() - pillar.z - part.z
				if gap < SKIN and SKIN - gap > depth:
					depth = SKIN - gap
					normal = from.normalized()
			var edge := wall - at.length() - part.z
			if edge < SKIN and SKIN - edge > depth:
				depth = SKIN - edge
				normal = -at.normalized()
			if depth <= 0.0:
				continue
			is_clear = false
			# Soft in the outer skin, firm at the rock itself.
			var push := depth * lerpf(0.01, 0.4, minf(pow(depth / SKIN, 2.0), 1.0))
			var by_yaw := normal.dot(Vector2(arm.y, -arm.x))
			var by_curl := normal.dot(_turned(deform(rest, fold, curl + 0.004), yaw) - arm) / 0.004
			var share := push / (1.0 + by_yaw * by_yaw * 0.012 + by_curl * by_curl * 0.00004)
			place += normal * share
			yaw += by_yaw * 0.012 * share
			curl = clampf(curl + by_curl * 0.00004 * share, -MAXIMUM_CURL, MAXIMUM_CURL)
		if is_clear:
			break
	return Vector3(place.x, place.y, yaw) - start


## How far the worst part of the body reaches into rock, in metres. Negative while
## it is clear.
func overlap(place: Vector2, yaw: float) -> float:
	return _depth(place, yaw, fold, curl)


func _depth(place: Vector2, yaw: float, wings: float, bend: float) -> float:
	var worst := -INF
	var near := _within_reach(place)
	for part: Vector3 in TRUNK + WINGS:
		var at := place + _turned(deform(Vector3(part.x, 0, part.y), wings, bend), yaw)
		for pillar in near:
			worst = maxf(worst, pillar.z + part.z - at.distance_to(Vector2(pillar.x, pillar.y)))
		worst = maxf(worst, at.length() + part.z - wall)
	return worst
