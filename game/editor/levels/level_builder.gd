class_name LevelBuilder
extends RefCounted
## Assembles a level scene from code, so it can be rebuilt at any time.

var root: Node3D
var random := RandomNumberGenerator.new()


func _init(scene_root: Node3D, random_seed: int = 11) -> void:
	root = scene_root
	random.seed = random_seed


func add(node: Node, parent: Node, node_name: String = "") -> Node:
	if node_name != "":
		node.name = node_name
	parent.add_child(node, true)
	return node


## An empty node at a path below the root, made on demand: "Reef/Crystals".
func folder(path: String) -> Node3D:
	var current: Node = root
	for part in path.split("/"):
		var next := current.get_node_or_null(part)
		if next == null:
			next = add(Node3D.new(), current, part)
		current = next
	return current as Node3D


func scene(path: String, parent: Node, at: Vector3, yaw: float = 0.0, size: float = 1.0, node_name: String = "", tilt: Vector3 = Vector3.ZERO) -> Node3D:
	if not ResourceLoader.exists(path):
		push_error("LevelBuilder: missing %s" % path)
		return null
	var made := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	made.transform = Transform3D(Basis.from_euler(Vector3(tilt.x, deg_to_rad(yaw), tilt.z)).scaled(Vector3.ONE * size), at)
	add(made, parent, node_name if node_name != "" else path.get_file().get_basename().to_pascal_case())
	return made


func marker(type: Marker3D, path: String, at: Vector3, yaw: float = 0.0) -> Marker3D:
	type.position = at
	type.rotation.y = deg_to_rad(yaw)
	var parent := path.get_base_dir()
	add(type, folder(parent) if parent != "" else root, path.get_file())
	return type


func checkpoint(id: StringName, order: int, at: Vector3, yaw: float) -> void:
	var made := Checkpoint.new()
	made.id = id
	made.order = order
	marker(made, "Checkpoints/" + String(id).to_pascal_case(), at, yaw)


func zone(path: String, at: Vector3, size: Vector3, yaw: float = 0.0) -> MissionZone:
	var made := MissionZone.new()
	made.position = at
	made.rotation.y = deg_to_rad(yaw)
	add(made, folder(path.get_base_dir()), path.get_file())
	add(box_shape(size), made, "Shape")
	return made


func box_shape(size: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	return collision


## Invisible solid box, for simple collision under detailed models.
func blocker(parent: Node, at: Vector3, size: Vector3, yaw: float = 0.0, surface: String = "rock", node_name: String = "Blocker", tilt: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation = Vector3(tilt, deg_to_rad(yaw), 0.0)
	body.set_meta(&"surface", surface)
	add(body, parent, node_name)
	add(box_shape(size), body, "Shape")
	return body


func light(parent: Node, at: Vector3, color: Color, energy: float, reach: float, shadow: bool = false) -> OmniLight3D:
	var made := OmniLight3D.new()
	made.position = at
	made.light_color = color
	made.light_energy = energy
	made.omni_range = reach
	made.shadow_enabled = shadow
	made.distance_fade_enabled = true
	made.distance_fade_begin = reach * 4.0
	made.distance_fade_length = reach
	add(made, parent, "Light")
	return made


## A fight: waves of [scene path, position, delay].
func encounter(path: String, at: Vector3, waves: Array, music: StringName = &"mus_combat", after: StringName = &"") -> Encounter:
	var made := Encounter.new()
	made.position = at
	made.combat_music = music
	made.after_music = after
	add(made, folder(path.get_base_dir()), path.get_file())
	for i in waves.size():
		var wave := add(Node3D.new(), made, "Wave%d" % (i + 1)) as Node3D
		for entry: Array in waves[i]:
			var spawn := EnemySpawn.new()
			spawn.enemy = load(entry[0])
			spawn.position = (entry[1] as Vector3) - at
			spawn.delay = entry[2] if entry.size() > 2 else 0.0
			spawn.rotation.y = deg_to_rad(entry[3] if entry.size() > 3 else 0.0)
			add(spawn, wave, "Spawn")
	return made


## Many copies of one mesh in a single draw. Split into cells so distance culling works.
func scatter(parent: Node, mesh: Mesh, material: Material, places: Array[Transform3D], node_name: String, reach: float, shadows: bool = false, cell: float = 40.0) -> void:
	var cells: Dictionary[Vector2i, Array] = {}
	for place in places:
		var key := Vector2i(floori(place.origin.x / cell), floori(place.origin.z / cell))
		cells.get_or_add(key, []).append(place)
	for key in cells:
		var group: Array = cells[key]
		var center := Vector3.ZERO
		for place: Transform3D in group:
			center += place.origin / group.size()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = group.size()
		for i in group.size():
			var place: Transform3D = group[i]
			multi.set_instance_transform(i, Transform3D(place.basis, place.origin - center))
		var view := MultiMeshInstance3D.new()
		view.multimesh = multi
		view.position = center
		view.material_override = material
		view.visibility_range_end = reach
		view.visibility_range_end_margin = reach * 0.1
		view.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add(view, parent, node_name)


## A tunnel of rock seen from inside. [param rings] are [centre, radius] along its way.
## Returns the points of its wall.
func cave(parent: Node, rings: Array, material: Material, file: String, sides: int = 22, rough: float = 0.55) -> PackedVector3Array:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.16
	noise.fractal_octaves = 3
	var centers: Array[Vector3] = []
	var radii: Array[float] = []
	for i in rings.size() - 1:
		var from: Vector3 = rings[i][0]
		var to: Vector3 = rings[i + 1][0]
		var steps := maxi(int(from.distance_to(to) / 1.4), 1)
		for s in steps:
			var t := float(s) / steps
			var before: Vector3 = rings[maxi(i - 1, 0)][0]
			var after: Vector3 = rings[mini(i + 2, rings.size() - 1)][0]
			centers.append(from.cubic_interpolate(to, before, after, t))
			radii.append(lerpf(rings[i][1], rings[i + 1][1], smoothstep(0.0, 1.0, t)))
	centers.append(rings[-1][0])
	radii.append(rings[-1][1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for r in centers.size():
		var ahead := (centers[mini(r + 1, centers.size() - 1)] - centers[maxi(r - 1, 0)]).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		var up := side.cross(ahead)
		for s in sides:
			var angle := TAU * s / sides
			var direction := side * cos(angle) + up * sin(angle)
			var point := centers[r] + direction * radii[r]
			var push := noise.get_noise_3dv(point) * rough * radii[r] * 0.6
			tool.add_vertex(point + direction * push)
	for r in centers.size() - 1:
		for s in sides:
			var a := r * sides + s
			var b := r * sides + (s + 1) % sides
			for index: int in [a, a + sides, b, b, a + sides, b + sides]:
				tool.add_index(index)
	tool.generate_normals()
	var arrays := tool.commit_to_arrays()
	var body := StaticBody3D.new()
	body.set_meta(&"surface", "rock")
	add(body, parent, "Cave")
	var view := MeshInstance3D.new()
	view.mesh = save_mesh(arrays, file)
	view.material_override = material
	add(view, body, "Mesh")
	var shape := view.mesh.create_trimesh_shape()
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = save_resource(shape, file.replace(".res", "_shape.res"))
	add(collision, body, "Collision")
	return arrays[Mesh.ARRAY_VERTEX]


## Lets marines find their way inside [param area], over all fixed collision there.
func navigation(area: AABB, path: String) -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	for node in root.find_children("*", "CollisionShape3D", true, false):
		var collision := node as CollisionShape3D
		var body := collision.get_parent()
		if not body is StaticBody3D or body is AnimatableBody3D or body is BreakableTarget:
			continue
		var place := Transform3D.IDENTITY
		var up: Node = collision
		while up is Node3D and up != root:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		var faces: PackedVector3Array
		if collision.shape is ConcavePolygonShape3D:
			faces = (collision.shape as ConcavePolygonShape3D).get_faces()
		else:
			faces = collision.shape.get_debug_mesh().get_faces() if not collision.shape is BoxShape3D else _box_faces((collision.shape as BoxShape3D).size)
		var bounds := place * _bounds(faces)
		if bounds.intersects(area):
			source.add_faces(faces, place)
	var mesh := NavigationMesh.new()
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.9
	mesh.agent_max_climb = 0.25
	mesh.agent_max_slope = 40.0
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.region_min_size = 12.0
	mesh.filter_baking_aabb = area
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	print("navigation polygons ", mesh.get_polygon_count())
	var region := NavigationRegion3D.new()
	region.navigation_mesh = save_resource(mesh, path)
	add(region, root, "Navigation")


static func _bounds(faces: PackedVector3Array) -> AABB:
	var box := AABB(faces[0], Vector3.ZERO)
	for point in faces:
		box = box.expand(point)
	return box


static func _box_faces(size: Vector3) -> PackedVector3Array:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh.get_faces()


## Saves a mesh with simpler versions for a distance.
func save_mesh(arrays: Array, path: String) -> ArrayMesh:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(25.0, 60.0, [])
	return save_resource(importer.get_mesh(), path)


func save_resource(resource: Resource, path: String) -> Resource:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	resource.take_over_path(path)
	return resource


## Player, camera, interface, mission: what every level has.
func standard(level_id: StringName, start: Vector3, yaw: float) -> void:
	var level := root as LevelRoot
	level.level_id = level_id
	var player := scene("res://scenes/player/player.tscn", root, start, yaw, 1.0, "Player")
	var rig := scene("res://scenes/player/third_person_camera.tscn", root, start, 0.0, 1.0, "CameraRig")
	rig.set("target", player)
	var ui := (load("res://scenes/ui/game_ui.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	add(ui, root, "GameUi")
	ui.set("player", player)
	var mission := MissionRunner.new()
	mission.level = root
	mission.plan = load("res://resources/missions/%s.tres" % level_id)
	add(mission, root, "Mission")
	level.player = player
	level.mission = mission


## Reports nodes the mission plan needs but the level lacks. Returns true if none.
func verify() -> bool:
	var fine := true
	var marks: Array[StringName] = []
	for node in root.find_children("*", "Checkpoint", true, false):
		marks.append((node as Checkpoint).id)
	for step in ((root as LevelRoot).mission as MissionRunner).plan.steps:
		for path in step.targets:
			if root.get_node_or_null(path) == null:
				push_error("%s needs a node at %s" % [step.id, path])
				fine = false
		for entry in step.start_calls + step.end_calls:
			var node := root.get_node_or_null(entry.get_slice(":", 0))
			if node == null or not node.has_method(entry.get_slice(":", 1)):
				push_error("%s cannot call %s" % [step.id, entry])
				fine = false
		if step.checkpoint != &"" and not marks.has(step.checkpoint):
			push_error("%s needs checkpoint %s" % [step.id, step.checkpoint])
			fine = false
	return fine


func save(path: String) -> void:
	_own(root)
	var packed := PackedScene.new()
	var result := packed.pack(root)
	if result == OK:
		result = ResourceSaver.save(packed, path)
	print("saved %s: %s" % [path, error_string(result)])


func _own(node: Node) -> void:
	for child in node.get_children():
		if child.owner == null or child.owner == node:
			child.owner = root
		# What an instanced scene contains stays its own.
		if child.scene_file_path == "":
			_own(child)
