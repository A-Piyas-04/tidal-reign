extends "preview.gd"
## Development tool: films the finished visuals the way the game drives them.
##   python tools/gd.py window --script <this file> -- scene=res://... out=sheet.png light=day|under
##     w= h= frames=8 yaw=60 dist=4 fov=30 height=0.9 runs=name,name,...
## A run is state:vx:vy:vz:sprint:tilt:action:seconds:warmup, joined by commas; one row each.

const STEP := 1.0 / 60.0
# The game's own names are not available to a tool script.
const STATES: Array[String] = ["GROUND", "AIR", "SURFACE", "UNDERWATER", "SURF", "DASH", "DISABLED"]


func _run() -> void:
	var w := int(_args.get("w", "260"))
	var h := int(_args.get("h", "300"))
	var frames := int(_args.get("frames", "8"))
	var runs := str(_args["runs"]).split(",")
	var view := SubViewport.new()
	view.size = Vector2i(w, h)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	_light(view, _args.get("light", "day"))
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = float(_args.get("fov", "30"))
	cam.near = 0.02
	var yaw := deg_to_rad(float(_args.get("yaw", "60")))
	var pitch := deg_to_rad(float(_args.get("pitch", "8")))
	var target := Vector3(0.0, float(_args.get("height", "0.9")), 0.0)
	cam.look_at_from_position(target + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * float(_args.get("dist", "4.6")), target)
	var sheet := Image.create(w * frames, h * runs.size(), false, Image.FORMAT_RGB8)
	for row in runs.size():
		var p := runs[row].split(":")
		var pivot := Node3D.new()
		pivot.position.y = 0.9
		view.add_child(pivot)
		var body: Node3D = (load(str(_args["scene"])) as PackedScene).instantiate()
		pivot.add_child(body)
		body.event.connect(func(id: StringName) -> void: print(runs[row], " event ", id)) if body.has_signal(&"event") else null
		var velocity := Vector3(float(p[1]), float(p[2]), float(p[3]))
		pivot.rotation.x = -deg_to_rad(float(p[5]))
		var warm := float(p[8]) if p.size() > 8 else 1.2
		await _play(body, p, velocity, warm)
		if p[6] != "":
			body.call(&"play_action", StringName(p[6]))
		for i in frames:
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(i * w, row * h))
			await _play(body, p, velocity, float(p[7]) / frames)
		pivot.queue_free()
	sheet.save_png(str(_args["out"]))
	quit()


func _play(body: Node3D, p: PackedStringArray, velocity: Vector3, seconds: float) -> void:
	var tree := body.find_children("*", "AnimationTree", true, false)[0] as AnimationTree
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for i in maxi(roundi(seconds / STEP), 1):
		if p[0] == "enemy":
			body.call(&"set_motion", velocity, STEP)
		elif p[0] != "menu":
			body.call(&"set_motion", STATES.find(p[0]), velocity, p[4] == "1", STEP)
		tree.advance(STEP)
	await process_frame
