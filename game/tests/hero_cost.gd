extends Node3D
## Measures what one character costs per frame on the processor, with and without secondary motion.
##
## python tools/gd.py window --disable-vsync --resolution 640x360 res://tests/hero_cost.tscn

const COUNT := 6
const FRAMES := 240


func _ready() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 9)
	add_child(camera)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for path: String in ["hero_male_visual", "hero_female_visual", "hero_female_tide_visual", "hero_male_storm_visual"]:
		for soft: bool in ([true, false] if path.contains("female") or path.contains("storm") else [true]):
			var bodies: Array[CharacterVisual] = []
			for i in COUNT:
				var body := (load("res://scenes/player/%s.tscn" % path) as PackedScene).instantiate() as CharacterVisual
				if not soft:
					body.set(&"soft_motion", null)
				add_child(body)
				body.position.x = (i - COUNT / 2.0) * 1.2
				bodies.append(body)
			var times: Array[int] = []
			var last := 0
			var gpu := 0.0
			for frame in FRAMES + 120:
				for body in bodies:
					body.set_motion(MovementState.Id.GROUND, Vector3(0, 0, -9), true, 1.0 / 60.0)
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				if frame >= 120:
					times.append(now - last)
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
				last = now
			times.sort()
			print("cost %-24s secondary motion %-5s  frame %.2f ms (slowest tenth %.2f), graphics %.2f ms for %d of them" % [path, soft, times[times.size() / 2] / 1000.0, times[times.size() * 9 / 10] / 1000.0, gpu / FRAMES, COUNT])
			for body in bodies:
				body.queue_free()
			await get_tree().process_frame
	get_tree().quit()
