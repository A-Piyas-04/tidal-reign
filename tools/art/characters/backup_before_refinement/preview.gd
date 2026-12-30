extends SceneTree
## Development tool: shows character files without importing them and saves
## screenshots. Run with:
##   python tools/gd.py window --script <this file> -- key=value ...
## glb=path[,path] out=prefix light=day|under|menu tex=folder id=name anim=glb:clip:time,...
## shape=blink:1,look_x:0.5
## shots=name:yaw:height:distance:fov[:pitch] separated by commas

var _args: Dictionary[String, String] = {}
var _materials: GDScript


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	var size := Vector2i(int(_args.get("w", "900")), int(_args.get("h", "1100")))
	var here: String = (get_script() as Script).resource_path.get_base_dir()
	var view := SubViewport.new()
	view.size = size
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	_light(view, _args.get("light", "day"))
	var x := 0.0
	var ids: PackedStringArray = str(_args.get("id", "")).split(",")
	var index := 0
	for path: String in str(_args["glb"]).split(","):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) != OK:
			printerr("cannot load ", path)
			continue
		var model := doc.generate_scene(state)
		view.add_child(model)
		model.position.x = x
		x += 1.0
		var mats: GDScript = load(here + "/materials.gd")
		var id: String = ids[mini(index, ids.size() - 1)]
		index += 1
		var set: Dictionary = mats.call("build", id, _load_texture.bind(_args.get("tex", "")))
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for s: int in mesh.mesh.get_surface_count():
				var m := mesh.mesh.surface_get_material(s)
				var key: String = m.resource_name if m else ""
				if set.has(key):
					mesh.set_surface_override_material(s, set[key])
		if _args.has("clay"):
			var clay := StandardMaterial3D.new()
			clay.albedo_color = Color(0.55, 0.55, 0.58)
			clay.roughness = 0.6
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = clay
	for pair: String in str(_args.get("shape", "")).split(",", false):
		for mesh: MeshInstance3D in view.find_children("Face", "MeshInstance3D", true, false):
			mesh.set("blend_shapes/" + pair.get_slice(":", 0), float(pair.get_slice(":", 1)))
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.near = 0.02
	for i: int in 4:
		await process_frame
	for shot: String in str(_args["shots"]).split(","):
		var p := shot.split(":")
		var yaw := deg_to_rad(float(p[1]))
		var pitch := deg_to_rad(float(p[5])) if p.size() > 5 else 0.0
		var target := Vector3((x - 1.0) * 0.5, float(p[2]), 0.0)
		if p.size() > 6:
			target.x += float(p[6])
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		cam.fov = float(p[4])
		cam.look_at_from_position(target + dir * float(p[3]), target)
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s_%s.png" % [_args["out"], p[0]])
	quit()


func _load_texture(file: String, folder: String) -> Texture2D:
	var path := folder + "/" + file
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	image.generate_mipmaps(false)
	return ImageTexture.create_from_image(image)


func _light(view: Node, kind: String) -> void:
	var env := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	var fill := DirectionalLight3D.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 0.25
	env.ssao_intensity = 1.5
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	sun.rotation_degrees = Vector3(-38, 145, 0)
	fill.rotation_degrees = Vector3(-10, -120, 0)
	match kind:
		"day":
			sun.light_energy = 1.6
			sun.light_color = Color(1.0, 0.95, 0.87)
			fill.light_energy = 0.15
		"under":
			sky_material.sky_top_color = Color(0.1, 0.45, 0.6)
			sky_material.sky_horizon_color = Color(0.03, 0.25, 0.4)
			sky_material.ground_bottom_color = Color(0.0, 0.05, 0.12)
			sky_material.ground_horizon_color = Color(0.03, 0.25, 0.4)
			sun.light_color = Color(0.45, 0.85, 1.0)
			sun.light_energy = 0.9
			sun.rotation_degrees = Vector3(-75, 150, 0)
			fill.light_energy = 0.1
			env.fog_enabled = true
			env.fog_light_color = Color(0.03, 0.22, 0.35)
			env.fog_density = 0.04
		"menu":
			sky_material.sky_top_color = Color(0.08, 0.25, 0.5)
			sky_material.sky_horizon_color = Color(0.12, 0.35, 0.6)
			sky_material.ground_bottom_color = Color(0.01, 0.03, 0.08)
			sky_material.ground_horizon_color = Color(0.05, 0.2, 0.4)
			sun.light_energy = 1.3
			sun.light_color = Color(1.0, 0.94, 0.88)
			fill.light_energy = 0.9
			fill.light_color = Color(0.45, 0.75, 1.0)
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	view.add_child(sun)
	view.add_child(fill)
