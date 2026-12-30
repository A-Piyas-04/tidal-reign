class_name HeightField
extends RefCounted
## Sculpts ground from simple shapes and turns it into mesh chunks with matching
## collision. Used only by the level builders.

const CELL := 1.0
const CHUNK := 56

var origin: Vector2
var width: int
var depth: int
var heights: PackedFloat32Array
## Vertex colours: red adds rock, green grass, blue path sand.
var paint: PackedColorArray
var noise := FastNoiseLite.new()
## Capsules of space to cut out of the ground: [from, to, radius].
var tunnels: Array[Array] = []


func _init(area: Rect2, base_height: float, noise_seed: int = 3) -> void:
	origin = area.position
	width = int(area.size.x / CELL) + 1
	depth = int(area.size.y / CELL) + 1
	heights.resize(width * depth)
	heights.fill(base_height)
	paint.resize(width * depth)
	paint.fill(Color(0, 0, 0))
	noise.seed = noise_seed
	noise.frequency = 0.02
	noise.fractal_octaves = 5


## Changes every point: [param shape] gets the place and its height and returns a new one.
func sculpt(shape: Callable, area: Rect2 = Rect2()) -> void:
	var whole := area.size == Vector2.ZERO
	for z in depth:
		var place_z := origin.y + z * CELL
		if not whole and (place_z < area.position.y or place_z > area.end.y):
			continue
		for x in width:
			var place := Vector2(origin.x + x * CELL, place_z)
			if whole or area.has_point(place):
				heights[z * width + x] = shape.call(place, heights[z * width + x])


## A hill with a flat or rounded top. [param rough] roughens its outline and sides.
func hill(center: Vector2, radius: float, top: float, falloff: float, rough: float = 0.3, stretch: Vector2 = Vector2.ONE, turn: float = 0.0) -> void:
	var reach := (radius + falloff) * maxf(stretch.x, stretch.y) * 1.5
	sculpt(func(place: Vector2, height: float) -> float:
		var offset := (place - center).rotated(-turn) / stretch
		var distance := offset.length() + noise.get_noise_2dv(place * 2.2) * falloff * rough
		var blend := 1.0 - smoothstep(radius, radius + falloff, distance)
		if blend <= 0.0:
			return height
		var bumps := noise.get_noise_2dv(place * 1.6 + Vector2(300, 0)) * rough * top * 0.35 * blend
		return maxf(height, lerpf(height, top + bumps, blend)),
		Rect2(center - Vector2.ONE * reach, Vector2.ONE * reach * 2.0))


## A walkable way through points (x, height, z), levelled across its width.
func path(points: Array[Vector3], half_width: float, shoulder: float, sandy: bool = false) -> void:
	var area := Rect2(points[0].x, points[0].z, 0, 0)
	for point in points:
		area = area.expand(Vector2(point.x, point.z))
	sculpt(func(place: Vector2, height: float) -> float:
		var best := INF
		var level := 0.0
		for i in points.size() - 1:
			var a := Vector2(points[i].x, points[i].z)
			var b := Vector2(points[i + 1].x, points[i + 1].z)
			var t := clampf((place - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			var distance := place.distance_to(a.lerp(b, t))
			if distance < best:
				best = distance
				level = lerpf(points[i].y, points[i + 1].y, t)
		var blend := 1.0 - smoothstep(half_width, half_width + shoulder, best)
		if sandy:
			var worn := 1.0 - smoothstep(half_width * 0.35, half_width * 1.1, best + noise.get_noise_2dv(place * 6.0) * 1.6)
			var index := _index(place)
			paint[index].b = maxf(paint[index].b, worn * 0.97)
		return lerpf(height, level, blend),
		area.grow(half_width + shoulder))


## Shows bare rock instead of sand, however flat it is.
func rocky(center: Vector2, radius: float) -> void:
	sculpt(func(place: Vector2, height: float) -> float:
		if place.distance_to(center) < radius:
			paint[_index(place)].r = 0.95
		return height,
		Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))


## Sinks a basin with a flat floor.
func basin(center: Vector2, radius: float, floor_height: float, falloff: float) -> void:
	var reach := radius + falloff * 1.5
	sculpt(func(place: Vector2, height: float) -> float:
		var distance := place.distance_to(center) + noise.get_noise_2dv(place * 2.0) * falloff * 0.35
		var blend := 1.0 - smoothstep(radius, radius + falloff, distance)
		return minf(height, lerpf(height, floor_height + noise.get_noise_2dv(place * 3.0) * 1.2, blend)),
		Rect2(center - Vector2.ONE * reach, Vector2.ONE * reach * 2.0))


func paint_at(place: Vector2) -> Color:
	return paint[_index(place)]


func _index(place: Vector2) -> int:
	return roundi((place.y - origin.y) / CELL) * width + roundi((place.x - origin.x) / CELL)


func tunnel(from: Vector3, to: Vector3, radius: float) -> void:
	tunnels.append([from, to, radius])


func height_at(place: Vector2) -> float:
	var fx := clampf((place.x - origin.x) / CELL, 0.0, width - 1.001)
	var fz := clampf((place.y - origin.y) / CELL, 0.0, depth - 1.001)
	var x := int(fx)
	var z := int(fz)
	var a := heights[z * width + x]
	var b := heights[z * width + x + 1]
	var c := heights[(z + 1) * width + x]
	var d := heights[(z + 1) * width + x + 1]
	return lerpf(lerpf(a, b, fx - x), lerpf(c, d, fx - x), fz - z)


func on_ground(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, height_at(Vector2(x, z)) + lift, z)


func normal_at(place: Vector2) -> Vector3:
	var reach := CELL
	return Vector3(
		height_at(place - Vector2(reach, 0)) - height_at(place + Vector2(reach, 0)), reach * 2.0,
		height_at(place - Vector2(0, reach)) - height_at(place + Vector2(0, reach))).normalized()


func _is_cut(point: Vector3) -> bool:
	for entry in tunnels:
		var nearest := Geometry3D.get_closest_point_to_segment(point, entry[0], entry[1])
		if nearest.distance_to(point) < entry[2]:
			return true
	return false


## Adds the ground to [param parent] as chunks and returns how many triangles it has.
func build(level: LevelBuilder, parent: Node3D, material: Material, folder: String, surface: String = "sand") -> int:
	var total := 0
	for cz in ceili(float(depth - 1) / CHUNK):
		for cx in ceili(float(width - 1) / CHUNK):
			total += _chunk(level, parent, material, folder, surface, cx, cz)
	return total


func _point(x: int, z: int) -> Vector3:
	return Vector3(origin.x + x * CELL, heights[z * width + x], origin.y + z * CELL)


func _chunk(level: LevelBuilder, parent: Node3D, material: Material, folder: String, surface: String, cx: int, cz: int) -> int:
	var x0 := cx * CHUNK
	var z0 := cz * CHUNK
	var x1 := mini(x0 + CHUNK, width - 1)
	var z1 := mini(z0 + CHUNK, depth - 1)
	var center := Vector3(origin.x + (x0 + x1) * 0.5 * CELL, 0.0, origin.y + (z0 + z1) * 0.5 * CELL)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	var across := x1 - x0 + 1
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var point := _point(x, z)
			vertices.append(point - center)
			normals.append(normal_at(Vector2(point.x, point.z)))
			colors.append(paint[z * width + x])
	for z in z1 - z0:
		for x in x1 - x0:
			var a := z * across + x
			for corner: Array in [[a, a + 1, a + across], [a + 1, a + across + 1, a + across]]:
				var middle := (vertices[corner[0]] + vertices[corner[1]] + vertices[corner[2]]) / 3.0 + center
				if _is_cut(middle):
					continue
				for index: int in corner:
					indices.append(index)
					faces.append(vertices[index])
	if indices.is_empty():
		return 0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var id := "ground_%d_%d" % [cx, cz]
	var body := level.add(StaticBody3D.new(), parent, id.to_pascal_case()) as StaticBody3D
	body.position = center
	body.set_meta(&"surface", surface)
	# Ground that can rise out of the sea, unlike a bridge or a deck over it.
	body.set_meta(&"land", true)
	var view := MeshInstance3D.new()
	view.mesh = level.save_mesh(arrays, "%s/%s.res" % [folder, id])
	view.material_override = material
	level.add(view, body, "Mesh")
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = level.save_resource(shape, "%s/%s_shape.res" % [folder, id])
	level.add(collision, body, "Collision")
	return indices.size() / 3
