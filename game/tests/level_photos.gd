extends Node
## Photographs a level from chosen places, without starting its mission:
## python tools/gd.py window res://tests/level_photos.tscn -- --level=island --out=F:/.../name --views=x,y,z,tx,ty,tz;...

func _ready() -> void:
	var options := {"level": "island", "out": "", "views": ""}
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if options.has("quality"):
		Settings._values[&"quality"] = int(options.quality)
		Display.apply()
	var level := (load("res://scenes/levels/%s/%s.tscn" % [options.level, options.level]) as PackedScene).instantiate()
	level.get_node("Mission").free()
	level.set("mission", null)
	add_child(level)
	level.get_node("GameUi").hide()
	for child in level.get_node("GameUi").find_children("*", "Control", true, false):
		(child as Control).hide()
	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.far = 4000.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var number := 0
	for view: String in (options.views as String).split(";", false):
		var numbers := view.split_floats(",")
		camera.global_position = Vector3(numbers[0], numbers[1], numbers[2])
		camera.look_at(Vector3(numbers[3], numbers[4], numbers[5]))
		camera.make_current()
		for i in 50:
			await get_tree().process_frame
		for second in int(options.get("hold", "0")):
			await get_tree().create_timer(1.0).timeout
			print("view %d  second %d  fps %d  step %d  scale %.2f  gpu %.1f ms" % [number, second, Engine.get_frames_per_second(), Display._step, get_viewport().scaling_3d_scale, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
		var cost := 0.0
		var draw_calls := 0
		for i in 20:
			await get_tree().process_frame
			cost += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 20.0
		draw_calls = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [options.out, number])
		print("view %d  gpu %.1f ms  fps %d  draws %d  triangles %.2f M" % [number, cost, Engine.get_frames_per_second(), draw_calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		number += 1
	get_tree().quit()
