extends PlayTest
## Plays the hero's moves in a real level through key presses and saves a sheet of frames of each.
##
## python tools/gd.py window --fixed-fps 60 --resolution 960x540 res://tests/move_film.tscn -- --do=jump,combo
##   --hero=protagonist_male --outfit=guardian|riptide --cam=side|back|front|game --every=4 --count=12 --out=F:/.../folder
##   --cost=4  times that many seconds of the move at full speed instead (without --fixed-fps, with --disable-vsync)

const LAND := Vector3(-44.0, 0.0, 123.0)
const SEA := Vector3(-40.0, 0.0, 190.0)

var options := {"do": "jump", "hero": "protagonist_female", "cam": "side", "every": "4", "count": "12", "out": "", "away": "4.2", "level": "island", "outfit": "guardian"}
var eye: Camera3D
var frames: Array[Image] = []


func level_scene() -> PackedScene:
	return load("res://scenes/levels/%s/%s.tscn" % [options.level, options.level])


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	Game.protagonist_id = StringName(options.hero)
	Game.wear(Game.protagonist_id, StringName(options.outfit))
	super()


func _run() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	level.get_node("Mission").set_process(false)
	for id: StringName in [&"hydro_shot", &"tidal_blade", &"hydro_shield", &"vortex", &"water_grasp", &"leviathan_surge"]:
		Game.unlock(id)
	player.character = Game.profile(StringName(options.hero))
	level.get_node("GameUi").hide()
	await _ticks(30)
	if options.cam != "game":
		eye = Camera3D.new()
		eye.fov = 50.0
		eye.far = 3000.0
		eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(eye)
		eye.make_current()
	for move in (options.do as String).split(","):
		frames.clear()
		await call("_do_" + move)
		_release_all()
		_save(move)
	get_tree().quit()


func _process(_delta: float) -> void:
	if eye == null or player == null:
		return
	var focus := player.get_global_transform_interpolated().origin + Vector3.UP * 1.1
	var turn: float = {"side": PI * 0.42, "back": 0.25, "front": PI * 0.85}.get(options.cam, 0.0)
	var away := float(options.away)
	for wave in level.get_children() if options.has("chase") else []:
		if wave is SurgeWave:
			focus = (wave as Node3D).global_position + Vector3.BACK * 4.0
	eye.global_position = focus + Basis.from_euler(Vector3(deg_to_rad(-6), rig.yaw + turn, 0)) * Vector3(0, 0, away)
	eye.look_at(focus)
	eye.environment = rig.underwater_environment if WaterRegion.depth_at(eye.global_position) > 0.0 else null


func _film(count: int = int(options.count), every: int = int(options.every)) -> void:
	if options.has("cost"):
		await _time(float(options.cost))
		return
	for i in count:
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var tall := picture.get_height()
		if options.cam != "game":
			picture = picture.get_region(Rect2i((picture.get_width() - tall) / 2, 0, tall, tall))
			picture.resize(400, 400, Image.INTERPOLATE_LANCZOS)
		else:
			picture.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		picture.convert(Image.FORMAT_RGB8)
		frames.append(picture)
		await _ticks(every)


func _time(seconds: float) -> void:
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var drawn: Array[float] = []
	var graphics: Array[float] = []
	var long: PackedStringArray = []
	var began := Time.get_ticks_usec()
	var last := began
	while Time.get_ticks_usec() - began < seconds * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		drawn.append((now - last) / 1000.0)
		if drawn[-1] > 28.0:
			long.append("%.2f s: %.0f ms" % [(now - began) / 1e6, drawn[-1]])
		last = now
		graphics.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	drawn.sort()
	graphics.sort()
	print("filmed  %d fps  frame %.1f ms, slowest hundredth %.1f, worst %.1f  graphics %.1f ms, worst %.1f" % [drawn.size() / seconds, drawn[drawn.size() / 2], drawn[int(drawn.size() * 0.99)], drawn[-1], graphics[graphics.size() / 2], graphics[-1]], "  long frames at ", long)


func _save(title: String) -> void:
	if options.has("cost"):
		print("filmed ", title)
		return
	var cell := frames[0].get_size()
	var columns := 6 if options.cam != "game" else 3
	var sheet := Image.create(cell.x * columns, cell.y * ceili(float(frames.size()) / columns), false, Image.FORMAT_RGB8)
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % columns, i / columns) * cell)
	sheet.save_jpg("%s/%s_%s%s.jpg" % [options.out, title, options.cam, "_m" if options.hero == "protagonist_male" else ""], 0.88)
	print("filmed ", title)


func _on_land() -> void:
	var from := Vector3(LAND.x, 40, LAND.z)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 80.0, 1))
	await _place(hit["position"] + Vector3.UP * 0.05, -8.0, 50)
	player.stamina.refill()


func _at_sea(down: float) -> void:
	player.abilities.cancel_all()
	player.abilities.get_ability(&"vortex").cooldown_left = 0.0
	var top := WaterRegion.depth_at(SEA)
	await _place(SEA + Vector3.UP * (top - down), -8.0, 50)
	player.stamina.refill()


func _do_jump() -> void:
	await _on_land()
	_tap(KEY_SPACE)
	await _film()


func _do_leap() -> void:
	await _on_land()
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(35)
	_tap(KEY_SPACE)
	await _film()


func _dodge(key: Key) -> void:
	_press(key)
	_tap(KEY_F)
	await _film()
	_release(key)


func _do_dodge_forward() -> void:
	await _on_land()
	await _dodge(KEY_W)


func _do_dodge_back() -> void:
	await _on_land()
	await _dodge(KEY_S)


func _do_dodge_left() -> void:
	await _on_land()
	await _dodge(KEY_A)


func _do_dodge_right() -> void:
	await _on_land()
	await _dodge(KEY_D)


func _do_swim_left() -> void:
	await _at_sea(5.0)
	await _dodge(KEY_A)


func _do_surface_back() -> void:
	await _at_sea(1.4)
	await _dodge(KEY_S)


func _strike() -> void:
	for i in 60:
		if i % 4 == 0:
			_mouse(true)
		elif i % 4 == 2:
			_mouse(false)
		await _ticks(3)


func _do_combo() -> void:
	await _on_land()
	_strike()
	await _film()


func _do_combo_swim() -> void:
	await _at_sea(5.0)
	_strike()
	await _film()


func _do_shots() -> void:
	await _on_land()
	_button(MOUSE_BUTTON_RIGHT, true)
	await _ticks(20)
	_mouse(true)
	await _film()
	_mouse(false)
	_button(MOUSE_BUTTON_RIGHT, false)


func _do_shield() -> void:
	await _on_land()
	_press(KEY_Q)
	_later(10, func() -> void: player.receive_hit(HitInfo.create(10.0, &"bullet", player.get_aim_point() + Vector3(0, 0, -1), Vector3.ZERO, null)))
	await _film()


func _do_vortex() -> void:
	await _at_sea(1.4)
	_tap(KEY_1)
	await _film()


func _do_vortex_deep() -> void:
	await _at_sea(9.0)
	_tap(KEY_1)
	await _film()


func _do_vortex_end() -> void:
	await _at_sea(1.4)
	_tap(KEY_1)
	await _ticks(150)
	_tap(KEY_1)
	await _film()


func _do_surf() -> void:
	await _at_sea(1.4)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(100)
	await _film()


func _do_carve() -> void:
	await _at_sea(1.4)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(100)
	_press(KEY_D)
	await _film()


func _do_launch() -> void:
	await _at_sea(1.4)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(100)
	_tap(KEY_SPACE)
	await _film()


func _do_plunge() -> void:
	await _at_sea(1.4)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(100)
	_tap(KEY_SPACE)
	await _ticks(34)
	_press(KEY_CTRL)
	await _film()


func _do_cut() -> void:
	await _at_sea(1.4)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(100)
	await _dodge(KEY_D)


func _do_super_jump() -> void:
	await _at_sea(9.0)
	_press(KEY_SHIFT)
	await _ticks(10)
	await _film()


func _do_super_run() -> void:
	await _at_sea(9.0)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(45)
	_tap(KEY_SPACE)
	await _film()


func _do_surge() -> void:
	if options.level == "abyss":
		await _place(Vector3(3, -112, 22), 0.0, 40)
	else:
		await _on_land()
	player.stamina.refill()
	_tap(KEY_3)
	await _ticks(int(options.get("skip", "0")))
	await _film()


func _do_grasp() -> void:
	await _on_land()
	var crate: Node3D = load("res://scenes/gadgets/loose_crate.tscn").instantiate()
	level.add_child(crate)
	crate.global_position = player.get_aim_point() + player.input.view_basis() * Vector3(0, 0.6, -7)
	await _ticks(20)
	_press(KEY_2)
	_later(70, func() -> void: _release(KEY_2))
	await _film()


func _later(ticks: int, what: Callable) -> void:
	await _ticks(ticks)
	what.call()


func _mouse(pressed: bool) -> void:
	_button(MOUSE_BUTTON_LEFT, pressed)


func _button(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = TEST_DEVICE
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _do_run() -> void:
	await _on_land()
	_press(KEY_W)
	await _ticks(60)
	await _film()
