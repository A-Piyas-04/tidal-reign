extends Node
## Saves pictures of any scene:
## python tools/gd.py window --fixed-fps 60 res://tests/capture.tscn -- --scene=res://... --out=C:/folder/name --at=60,240 [--press=60:new]


func _ready() -> void:
	var options := {"scene": "", "out": "", "at": "120", "press": ""}
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var scene := (load(options["scene"]) as PackedScene).instantiate()
	add_child(scene)
	var presses := {}
	for entry: String in (options["press"] as String).split(",", false):
		presses[int(entry.get_slice(":", 0))] = entry.substr(entry.find(":") + 1)
	var frame := 0
	var wanted := Array((options["at"] as String).split(",")).map(func(text: String) -> int: return int(text))
	while frame <= wanted.max():
		await get_tree().process_frame
		if presses.has(frame):
			_press_button(scene, presses[frame])
		if wanted.has(frame):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [options["out"], frame])
		frame += 1
	print("captured")
	get_tree().quit()


func _press_button(scene: Node, text: String) -> void:
	for button in scene.find_children("*", "Button", true, false):
		if (button as Button).text.to_lower().begins_with(text.to_lower()) and (button as Button).is_visible_in_tree():
			(button as Button).pressed.emit()
			return
	push_error("No button starting with '%s'" % text)
