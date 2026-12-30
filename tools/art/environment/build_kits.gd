extends SceneTree
## Turns the .glb and .json files in temp/env_built into game meshes and scenes.
##
##   python tools/gd.py headless --script <project>/tools/art/environment/build_kits.gd -- [kit or file name ...]
##
## With "materials" as the first word it only writes the plants' materials again.
## Leaf textures must have been packed by pack_foliage.py and imported before.
##
## For every piece it saves assets/environments/<kit>/<piece>.res (with LODs) and
## scenes/environment/<kit>/<piece>.tscn. Downloaded materials are generated;
## modelled pieces name a material in resources/materials/.

const BUILT := "/../temp/env_built/"

## How each plant looks and stands, for foliage_wind.gdshader:
## tint, crown centre height, how round it shades, wind, height of full bend.
const PLANTS: Dictionary[String, Dictionary] = {
	"grass_medium_01": {"tint": Color(1.15, 1.25, 0.95), "crown": -0.35, "rounded": 0.85, "crown_radius": 0.75, "wind": 0.05, "stiff": 0.32, "dry": 0.4},
	"grass_medium_02": {"tint": Color(0.82, 0.98, 0.62), "crown": -0.35, "rounded": 0.85, "crown_radius": 0.75, "wind": 0.06, "stiff": 0.38, "dry": 0.45},
	"fern_02": {"tint": Color(1.24, 1.26, 1.0), "crown": -0.1, "rounded": 0.7, "crown_radius": 0.55, "wind": 0.04, "stiff": 0.5, "dry": 0.12},
	"shrub_02": {"tint": Color(1.02, 1.2, 0.86), "crown": 0.35, "rounded": 0.75, "crown_radius": 0.95, "wind": 0.05, "stiff": 1.2, "dry": 0.15, "depth": 0.35, "glow": 0.4},
	"shrub_03": {"tint": Color(0.85, 1.0, 0.8), "crown": 0.0, "rounded": 0.7, "crown_radius": 0.3, "wind": 0.03, "stiff": 0.35, "dry": 0.1},
	"shrub_04": {"tint": Color(1.0, 1.25, 0.8), "crown": 0.0, "rounded": 0.7, "crown_radius": 0.35, "wind": 0.03, "stiff": 0.35, "dry": 0.15},
	"shrub_sorrel_01": {"tint": Color(1.1, 1.3, 1.0), "crown": -0.05, "rounded": 0.8, "crown_radius": 0.09, "wind": 0.01, "stiff": 0.06, "dry": 0.05},
	"island_tree_01_leaves": {"tint": Color(1.12, 1.28, 1.05), "crown": 2.9, "rounded": 0.8, "crown_radius": 2.7, "wind": 0.05, "stiff": 3.5, "dry": 0.12},
	"island_tree_02_leaves": {"tint": Color(1.12, 1.28, 1.05), "crown": 2.2, "rounded": 0.8, "crown_radius": 2.2, "wind": 0.05, "stiff": 3.0, "dry": 0.12},
}

var _materials: Dictionary[String, Material] = {}


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.has("materials"):
		_write_foliage()
		quit()
		return
	var root_folder := ProjectSettings.globalize_path("res://").trim_suffix("/") + BUILT
	for kit in DirAccess.get_directories_at(root_folder):
		for file in DirAccess.get_files_at(root_folder + kit):
			if not file.ends_with(".json"):
				continue
			var base := file.get_basename()
			if not wanted.is_empty() and not wanted.has(kit) and not wanted.has(base):
				continue
			_build(root_folder + kit + "/" + base)
	quit()


func _build(path: String) -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path + ".glb", state, 8 | 64) != OK:
		push_error("cannot read " + path)
		return
	var meshes: Dictionary[String, ImporterMesh] = {}
	for node in state.get_nodes():
		if node.mesh >= 0:
			meshes[node.original_name] = state.get_meshes()[node.mesh].mesh
	var kit: String = info.kit
	DirAccess.make_dir_recursive_absolute("res://assets/environments/%s" % kit)
	DirAccess.make_dir_recursive_absolute("res://scenes/environment/%s" % kit)
	var saved: Dictionary[String, ArrayMesh] = {}
	for piece: Dictionary in info.pieces:
		var piece_name: String = piece.name
		if piece.has("uses"):
			continue
		if not meshes.has(piece_name):
			push_error("no mesh called %s in %s: %s" % [piece_name, path, meshes.keys()])
			continue
		var source := meshes[piece_name]
		# Simplifying loose leaves only removes them, so plants would stand bare at a distance.
		if source.get_surface_count() > 0 and not _has_leaves(source):
			source.generate_lods(60.0, 25.0, [])
		var mesh := source.get_mesh()
		for i in mesh.get_surface_count():
			var material_name := source.get_surface_material(i).resource_name if source.get_surface_material(i) else ""
			mesh.surface_set_material(i, _material(material_name, info.get("materials", {})))
		var mesh_path := "res://assets/environments/%s/%s.res" % [kit, piece_name]
		ResourceSaver.save(mesh, mesh_path, ResourceSaver.FLAG_COMPRESS)
		mesh.take_over_path(mesh_path)
		saved[piece_name] = mesh
	for piece: Dictionary in info.pieces:
		var source_name: String = piece.get("uses", piece.name)
		if piece.get("scene", true) and saved.has(source_name):
			_save_scene(kit, piece, saved[source_name], meshes)
	print("built ", kit, "/", path.get_file(), "  pieces ", info.pieces.size())


func _has_leaves(source: ImporterMesh) -> bool:
	for i in source.get_surface_count():
		if source.get_surface_material(i) and PLANTS.has(source.get_surface_material(i).resource_name.get_slice(".", 0)):
			return true
	return false


func _save_scene(kit: String, piece: Dictionary, mesh: ArrayMesh, meshes: Dictionary[String, ImporterMesh]) -> void:
	var piece_name: String = piece.name
	var mesh_name: String = piece.get("uses", piece_name)
	var collision: String = piece.collision
	var holder: Node3D
	if collision == "none":
		holder = Node3D.new()
	else:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		holder = body
	holder.name = piece_name.to_pascal_case()
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	holder.add_child(visual)
	visual.owner = holder
	var shapes: Array[Shape3D] = []
	var places: Array[Vector3] = []
	match collision:
		"box":
			var box := BoxShape3D.new()
			box.size = mesh.get_aabb().size.max(Vector3.ONE * 0.05)
			shapes.append(box)
			places.append(mesh.get_aabb().get_center())
		"hull":
			shapes.append(mesh.create_convex_shape(true, true))
		"mesh":
			shapes.append(meshes[mesh_name + "__col"].get_mesh().create_trimesh_shape())
		"hulls":
			# One hull for every collision object the modelling script added.
			for other: String in meshes:
				if other.begins_with(mesh_name + "__col"):
					shapes.append(meshes[other].get_mesh().create_convex_shape(true, false))
	holder.set_meta(&"surface", piece.get("surface", _surface_of(kit, piece_name)))
	_add_children(kit, piece, holder)
	for i in shapes.size():
		var node := CollisionShape3D.new()
		node.name = "Collision" if i == 0 else "Collision%d" % (i + 1)
		node.shape = shapes[i]
		if i < places.size():
			node.position = places[i]
		holder.add_child(node)
		node.owner = holder
	var packed := PackedScene.new()
	packed.pack(holder)
	ResourceSaver.save(packed, "res://scenes/environment/%s/%s.tscn" % [kit, piece_name])
	holder.free()


## Moving parts and lights described by the modelling script.
func _add_children(kit: String, piece: Dictionary, holder: Node3D) -> void:
	for part: Dictionary in piece.get("children", []):
		var child: Node3D
		if part.has("mesh"):
			var visual := MeshInstance3D.new()
			visual.mesh = load("res://assets/environments/%s/%s.res" % [kit, part.mesh])
			child = visual
		elif part.has("scene"):
			child = (load(part.scene) as PackedScene).instantiate()
		elif part.has("light"):
			var light: Light3D
			if part.light == "spot":
				var spot := SpotLight3D.new()
				spot.spot_range = part.reach
				spot.spot_angle = part.get("angle", 40.0)
				spot.spot_angle_attenuation = 1.4
				light = spot
			else:
				var omni := OmniLight3D.new()
				omni.omni_range = part.reach
				light = omni
			light.light_color = Color(part.color[0], part.color[1], part.color[2])
			light.light_energy = part.energy
			light.light_specular = part.get("shine", 0.25)
			light.distance_fade_enabled = true
			light.distance_fade_begin = 45.0
			light.distance_fade_length = 15.0
			child = light
		else:
			child = Marker3D.new() if part.get("marker", false) else Node3D.new()
		child.name = part.name
		var at: Array = part.get("at", [0, 0, 0])
		child.position = Vector3(at[0], at[1], at[2])
		var turned: Array = part.get("turn", [0, 0, 0])
		child.rotation_degrees = Vector3(turned[0], turned[1], turned[2])
		var parent: Node = holder.get_node(part.parent) if part.has("parent") else holder
		parent.add_child(child)
		child.owner = holder
		child.visible = part.get("visible", true)


func _surface_of(kit: String, piece_name: String) -> String:
	for word: String in ["wood", "tree", "trunk", "pier", "pinnace", "dutch", "crate"]:
		if piece_name.contains(word):
			return "wood"
	return "rock" if kit in ["coast", "reef", "abyss"] else "metal"


func _material(material_name: String, described: Dictionary) -> Material:
	# Blender numbers copies: "oak.001" is "oak".
	if material_name.right(3).is_valid_int() and material_name.contains("."):
		material_name = material_name.get_slice(".", 0)
	if _materials.has(material_name):
		return _materials[material_name]
	var result: Material
	if described.has(material_name):
		result = _downloaded_material(material_name, described[material_name])
	else:
		var path := "res://resources/materials/%s.tres" % material_name
		if ResourceLoader.exists(path):
			result = load(path)
		else:
			push_error("no material " + path)
			result = StandardMaterial3D.new()
	_materials[material_name] = result
	return result


func _downloaded_material(material_name: String, info: Dictionary) -> Material:
	var path := "res://resources/materials/props/%s.tres" % material_name.to_lower()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var material := ORMMaterial3D.new()
	var glass := material_name.contains("glass")
	if info.albedo:
		material.albedo_texture = load(info.albedo)
	if info.arm:
		material.orm_texture = load(info.arm)
	if info.normal:
		material.normal_enabled = true
		material.normal_texture = load(info.normal)
	if info.emission:
		material.emission_enabled = true
		material.emission_texture = load(info.emission)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if glass:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif info.alpha != "OPAQUE":
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.4
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var leafy := false
		for word: String in ["fern", "shrub", "grass", "leaves"]:
			leafy = leafy or material_name.contains(word)
		if leafy:
			return _save_foliage(path, info)
	ResourceSaver.save(material, path)
	material.take_over_path(path)
	return material


func _save_foliage(path: String, info: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/environment/foliage_wind.gdshader")
	if (info.albedo as String).ends_with("_diff.jpg"):
		push_error("%s has no leaf cut-out: run pack_foliage.py" % path)
	material.set_shader_parameter(&"albedo_texture", load(info.albedo))
	var plant := path.get_file().get_basename()
	if info.normal and not plant.begins_with("grass"):
		material.set_shader_parameter(&"normal_texture", load(info.normal))
	var looks: Dictionary = PLANTS.get(plant, {})
	for entry: Array in [["tint", &"tint"], ["crown", &"crown_height"], ["rounded", &"rounded"], ["crown_radius", &"crown_radius"], ["wind", &"wind_strength"], ["stiff", &"stiffness_height"], ["dry", &"dryness"], ["depth", &"depth_shade"], ["glow", &"translucency"]]:
		if looks.has(entry[0]):
			material.set_shader_parameter(entry[1], looks[entry[0]])
	ResourceSaver.save(material, path)
	material.take_over_path(path)
	return material


func _write_foliage() -> void:
	var folder := ProjectSettings.globalize_path("res://").trim_suffix("/") + BUILT + "coast/"
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"):
			continue
		var described: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(folder + file)) as Dictionary).get("materials", {})
		for material_name: String in described:
			if PLANTS.has(material_name):
				_save_foliage("res://resources/materials/props/%s.tres" % material_name, described[material_name])
				print("plant material ", material_name)
