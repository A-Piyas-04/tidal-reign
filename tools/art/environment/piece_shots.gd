extends SceneTree
## Photographs kit pieces one by one and writes a contact sheet.
##
##   python tools/gd.py window --script <this file> -- <kit> <out.png> <columns> [piece ...]
## A piece name may end in @degrees to turn it, for example wall_4x4@180.

const CELL := Vector2i(640, 480)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var folder := "res://scenes/environment/%s/" % args[0]
	var names := args.slice(3)
	if names.is_empty():
		for file in DirAccess.get_files_at(folder):
			names.append(file.get_basename())
	var stage := SubViewport.new()
	stage.size = CELL
	stage.msaa_3d = Viewport.MSAA_4X
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(stage)
	var environment := Environment.new()
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.35, 0.45, 0.58)
	look.sky_horizon_color = Color(0.72, 0.76, 0.80)
	look.ground_bottom_color = Color(0.12, 0.13, 0.15)
	look.ground_horizon_color = Color(0.5, 0.52, 0.55)
	sky.sky_material = look
	environment.sky = sky
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.18, 0.21)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.75
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.ssao_enabled = true
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -148, 0)
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 32
	stage.add_child(camera)
	var columns := int(args[2])
	var rows := ceili(float(names.size()) / columns)
	var sheet := Image.create_empty(columns * CELL.x, rows * CELL.y, false, Image.FORMAT_RGB8)
	for i in names.size():
		var parts := names[i].split("@")
		var piece := (load(folder + parts[0] + ".tscn") as PackedScene).instantiate() as Node3D
		stage.add_child(piece)
		if parts.size() > 1:
			piece.rotation_degrees.y = float(parts[1])
		var box := AABB()
		var first := true
		for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
			var visual := node as MeshInstance3D
			var bounds := visual.global_transform * visual.get_aabb()
			box = bounds if first else box.merge(bounds)
			first = false
		var reach := box.size.length() * 0.5 / sin(deg_to_rad(16)) * 0.86
		camera.position = box.get_center() + Vector3(-0.55, 0.38, -1.0).normalized() * reach
		camera.far = reach * 4.0
		camera.near = reach * 0.02
		camera.look_at(box.get_center())
		for frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := stage.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
		piece.free()
	sheet.save_png(args[1])
	quit()
