extends Node3D
## Lays kit pieces out in a row to look at: --pieces=reef/sea_arch,coast/boulder_01

func _ready() -> void:
	var light := (load("res://scenes/environment/lighting/sunrise_clearing.tscn") as PackedScene).instantiate() as LevelLighting
	light.sun_heading = 40.0
	light.sun_elevation = 38.0
	add_child(light)
	var at := 0.0
	var tallest := 0.0
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--pieces="):
			continue
		for piece in argument.trim_prefix("--pieces=").split(","):
			var node := (load("res://scenes/environment/%s.tscn" % piece) as PackedScene).instantiate() as Node3D
			add_child(node)
			var box := AABB()
			for view: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				box = box.merge(view.global_transform * view.get_aabb())
			node.position = Vector3(at - box.position.x, -box.position.y, 0)
			at += box.size.x * 1.12 + 0.2
			tallest = maxf(tallest, box.size.y)
	var camera := Camera3D.new()
	camera.fov = 35.0
	add_child(camera)
	var away := maxf(at / 1.777, tallest * 1.2) / (2.0 * tan(deg_to_rad(17.5))) * 1.02
	camera.position = Vector3(at * 0.5, tallest * 0.5 + away * 0.22, away)
	camera.look_at(Vector3(at * 0.5, tallest * 0.42, 0))
	camera.current = true
