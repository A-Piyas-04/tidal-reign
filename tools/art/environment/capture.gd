extends SceneTree
## Renders screenshots of scenes and measures them.
##
##   python tools/gd.py window --resolution 480x270 --script <this file> -- <jobs.json>
##
## jobs.json is a list: {"scene": "res://...", "measure": true, "shots": [
##   {"out": "F:/.../a.png", "at": [x,y,z], "look": [x,y,z], "wait": 0.5, "fov": 70, "call": [["NodePath", "method", args...]]}]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	for job: Dictionary in jobs:
		var view := SubViewport.new()
		view.size = Vector2i(1920, 1080)
		view.msaa_3d = Viewport.MSAA_4X
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var scene: Node = (load(job.scene) as PackedScene).instantiate()
		view.add_child(scene)
		if not scene.has_node("Abilities"):
			var abilities := ShowcaseAbilities.new()
			abilities.name = "Abilities"
			scene.add_child(abilities)
		var camera := Camera3D.new()
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		view.add_child(camera)
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
		for shot: Dictionary in job.shots:
			camera.fov = shot.get("fov", 70.0)
			camera.position = _vector(shot.at)
			camera.look_at(_vector(shot.look))
			camera.current = true
			for change: Array in shot.get("set", []):
				scene.get_node(change[0]).set_indexed(change[1], change[2])
			for request: Array in shot.get("call", []):
				scene.get_node(request[0]).callv(request[1], request.slice(2).map(_argument))
			view.msaa_3d = shot.get("msaa", 2)
			await create_timer(shot.get("wait", 0.6), true, false, true).timeout
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(shot.out)
			if job.get("measure", false):
				# Other programs share the GPU, so report a quiet frame, not the mean.
				var times: Array[float] = []
				for i in 90:
					await process_frame
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
				var rid := view.get_viewport_rid()
				times.sort()
				print("%s  gpu %.2f ms (median %.2f)  draws %d  tris %d" % [shot.out.get_file(), times[9], times[45],
					RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		view.queue_free()
		await process_frame
	quit()


## A list of three numbers in a call stands for a Vector3.
func _argument(value: Variant) -> Variant:
	return _vector(value) if value is Array and value.size() == 3 and value[0] is float else value


func _vector(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])
