extends Node
## Finds out what a view costs: draws it again and again with one feature off.
## window res://tests/cost_probe.tscn -- --level=facility --view=x,y,z,tx,ty,tz

func _ready() -> void:
	var options := {"level": "facility", "view": "0,2,0,0,2,-10"}
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	var level := (load("res://scenes/levels/%s/%s.tscn" % [options.level, options.level]) as PackedScene).instantiate()
	level.get_node("Mission").free()
	level.set("mission", null)
	add_child(level)
	var camera := Camera3D.new()
	camera.fov = 68.0
	add_child(camera)
	var numbers := (options.view as String).split_floats(",")
	camera.global_position = Vector3(numbers[0], numbers[1], numbers[2])
	camera.look_at(Vector3(numbers[3], numbers[4], numbers[5]))
	camera.make_current()
	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var environment := get_viewport().get_world_3d().environment
	await _cost("warm up")
	await _cost("as it is")
	for feature: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled", "sdfgi_enabled", "fog_enabled"]:
		if environment.get(feature):
			environment.set(feature, false)
			await _cost("without " + feature)
			environment.set(feature, true)
	var root := get_viewport()
	for scale: float in [0.7, 0.5]:
		var before := root.scaling_3d_scale
		root.scaling_3d_scale = scale
		await _cost("at %.0f %% resolution" % (scale * 100.0))
		root.scaling_3d_scale = before
	var smoothing := root.msaa_3d
	root.msaa_3d = Viewport.MSAA_DISABLED
	await _cost("without MSAA")
	root.msaa_3d = smoothing
	var detail := root.mesh_lod_threshold
	root.mesh_lod_threshold = 12.0
	await _cost("with coarse models")
	root.mesh_lod_threshold = detail
	for sun: DirectionalLight3D in level.find_children("*", "DirectionalLight3D", true, false):
		sun.shadow_enabled = false
	await _cost("without sun shadows")
	for sun: DirectionalLight3D in level.find_children("*", "DirectionalLight3D", true, false):
		sun.shadow_enabled = true
	var plain := StandardMaterial3D.new()
	for kind: String in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for view: GeometryInstance3D in level.find_children("*", kind, true, false):
			view.set_meta(&"own", view.material_override)
			view.material_override = plain
		await _cost("plain material on " + kind)
		for view: GeometryInstance3D in level.find_children("*", kind, true, false):
			view.material_override = view.get_meta(&"own")
	for child in level.get_children():
		var part := child as Node3D
		if part and part.visible and part.name != "CameraRig":
			part.hide()
			await _cost("without part " + part.name)
			part.show()
	# Each shader, by what a plain grey surface in its place would save.
	var users := {}
	for view: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var used := view.material_override
		if used == null and view is MeshInstance3D and (view as MeshInstance3D).mesh:
			used = (view as MeshInstance3D).get_active_material(0)
		elif used == null and view is MultiMeshInstance3D and (view as MultiMeshInstance3D).multimesh.mesh:
			used = (view as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
		var key: String = (used as ShaderMaterial).shader.resource_path.get_file() if used is ShaderMaterial else "standard"
		users.get_or_add(key, []).append(view)
	for key: String in users:
		for view: GeometryInstance3D in users[key]:
			view.set_meta(&"own", view.material_override)
			view.material_override = plain
		await _cost("plain instead of %s (%d)" % [key, users[key].size()])
		for view: GeometryInstance3D in users[key]:
			view.material_override = view.get_meta(&"own")
	for kind: String in ["OmniLight3D", "SpotLight3D", "DirectionalLight3D", "WaterRegion", "MultiMeshInstance3D", "MeshInstance3D", "GPUParticles3D", "ReflectionProbe"]:
		var shown: Array[Node3D] = []
		for node: Node3D in level.find_children("*", kind, true, false):
			if node.visible:
				node.hide()
				shown.append(node)
		if not shown.is_empty():
			await _cost("without %d %s" % [shown.size(), kind])
		for node in shown:
			node.show()
	get_tree().quit()


func _cost(title: String) -> void:
	for i in 40:
		await get_tree().process_frame
	var total := 0.0
	for i in 30:
		await get_tree().process_frame
		total += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 30.0
	print("%5.1f ms  %s" % [total, title])
