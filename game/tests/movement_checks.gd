extends PlayTest
## Movement, water, stamina and camera checks in the movement test arena.


func sections() -> Dictionary[String, Callable]:
	return {
		"ground": _ground,
		"jumping": _jumping,
		"slopes": _slopes,
		"shoreline": _shoreline,
		"flicker": _flicker,
		"surface": _surface,
		"underwater": _underwater,
		"stamina": _stamina,
		"leaving": _leaving_water,
		"crossing": _crossing,
		"surfing": _surfing,
		"dashing": _dashing,
		"camera": _camera,
		"smooth": _smooth,
		"controls": _controls,
		"names": _names,
		"blur": _no_motion_blur,
	}


func _ground() -> void:
	_section("Ground movement")
	await _place(Vector3(0, 2.1, 50), 0.0)
	_check("stands on the ground after spawning", player.get_state_id() == GROUND)
	_press(KEY_W)
	await _ticks(3)
	var early := _planar_speed()
	await _ticks(57)
	_check("accelerates rather than snapping to speed", early > 0.5 and early < 4.0, "%.2f after 3 ticks" % early)
	_check("reaches run speed", absf(_planar_speed() - 5.5) < 0.1, "%.2f m/s" % _planar_speed())
	_press(KEY_SHIFT)
	await _ticks(40)
	_check("sprints on Shift", absf(_planar_speed() - 9.0) < 0.1, "%.2f m/s" % _planar_speed())
	_check("ground sprint is free", player.stamina.current == 100.0)
	await _shot("01_ground_sprint")
	_release_all()
	await _ticks(30)
	_check("brakes to a stop", _planar_speed() < 0.01)
	_press(KEY_D)
	await _ticks(4)
	var part_turn := absf(player.facing_yaw)
	await _ticks(30)
	_check("turns smoothly to face movement", part_turn > 0.1 and part_turn < 1.4 and absf(player.facing_yaw + PI / 2.0) < 0.05, "%.2f then %.2f rad" % [part_turn, player.facing_yaw])
	_release_all()


func _jumping() -> void:
	_section("Jumping")
	await _place(Vector3(0, 2.1, 45), 0.0)
	var floor_height := player.global_position.y
	_track()
	await _tap(KEY_SPACE)
	await _ticks(90)
	var apex := _highest - floor_height
	_check("jump reaches its designed height", absf(apex - 1.64) < 0.15, "%.2f m" % apex)
	_check("one jump, one landing", transitions == [AIR, GROUND], str(transitions))
	_check("jump and landing events fire once", events == ["jumped", "landed"], str(events))
	_track()
	_press(KEY_SPACE)
	await _ticks(150)
	_check("holding jump does not repeat it", transitions == [AIR, GROUND], str(transitions))
	_release_all()
	await _place(Vector3(0, 2.1, 50), 0.0)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(40)
	await _tap(KEY_SPACE)
	await _ticks(20)
	_check("a running jump keeps its speed", _planar_speed() > 8.8, "%.2f m/s" % _planar_speed())
	_release_all()


func _slopes() -> void:
	_section("Slopes and obstacles")
	await _place(Vector3(14, 2.1, 53), 0.0)
	_track()
	_press(KEY_W)
	await _ticks(150)
	_check("runs up a 30 degree slope without leaving the ground", _highest > 5.9 and not transitions.has(AIR), "top %.2f m, %s" % [_highest, transitions])
	_release_all()
	await _ticks(20)
	_track()
	_press(KEY_S)
	await _ticks(100)
	_check("runs down it without bouncing", player.global_position.y < 2.2 and not transitions.has(AIR), "%.2f m, %s" % [player.global_position.y, transitions])
	_release_all()
	await _place(Vector3(20, 2.1, 53), 0.0)
	_track()
	_press(KEY_W)
	await _ticks(150)
	_check("cannot run up a 55 degree slope", _highest < 3.0, "highest %.2f m" % _highest)
	_release_all()
	await _place(Vector3(-11.5, 2.1, 38), 0.0)
	_press(KEY_W)
	await _ticks(60)
	_check("is stopped by a wall", player.global_position.z > 35.5, "z %.2f" % player.global_position.z)
	await _tap(KEY_SPACE)
	await _ticks(45)
	_check("jumps onto a 1 m box", player.global_position.y > 2.9 or player.global_position.z < 33.0, str(player.global_position))
	_release_all()


func _shoreline() -> void:
	_section("Shoreline")
	await _place(Vector3(0, 2.1, 24), 0.0)
	_track()
	_press(KEY_W)
	await _ticks(300)
	_check("wading out becomes swimming, once", transitions == [SURFACE], str(transitions))
	await _shot("02_surface_swim")
	_release_all()
	_track()
	_press(KEY_S)
	await _ticks(480)
	_check("swimming in becomes walking, once", transitions == [GROUND], "%s at z %.1f, input %s, focus %s" % [transitions, player.global_position.z, player.input.move, get_window().has_focus()])
	_release_all()


func _flicker() -> void:
	_section("Standing at the waterline")
	# Stand at many depths through whole wave cycles, looking for flicker.
	var worst := 0
	var seen: Dictionary[MovementState.Id, bool] = {}
	for step in 16:
		var z := 11.0 - step * 0.4
		await _place(Vector3(0, 2.5 - (20.0 - z) * 0.268, z), 0.0, 90)
		_track()
		await _ticks(600)
		worst = maxi(worst, transitions.size())
		seen[player.get_state_id()] = true
	_check("no flicker standing at the waterline for 10 s at 16 depths", worst <= 1 and seen.has(GROUND) and seen.has(SURFACE), "most changes %d" % worst)


func _surface() -> void:
	_section("Water surface")
	await _place(OPEN_WATER, 0.0, 120)
	_track()
	var worst_error := 0.0
	for i in 300:
		await _ticks(1)
		worst_error = maxf(worst_error, absf(player.water_depth - 1.4))
	_check("floats steadily on the waves", transitions.is_empty() and worst_error < 0.12, "largest drift %.3f m" % worst_error)
	_press(KEY_W)
	await _ticks(90)
	_check("swims at surface speed", absf(_planar_speed() - 4.0) < 0.2, "%.2f m/s" % _planar_speed())
	_release_all()
	await _place(OPEN_WATER, 0.0, 120)
	_track()
	await _tap(KEY_SPACE)
	await _ticks(180)
	_check("hops out and settles back at the surface", transitions == [AIR, SURFACE] and _highest > 0.4, "%s, feet reached %.2f m" % [transitions, _highest])


func _underwater() -> void:
	_section("Underwater")
	await _place(OPEN_WATER, 0.0, 120)
	_track()
	await _tap(KEY_CTRL, 6)
	await _ticks(90)
	_check("one tap of Ctrl dives and stays under", transitions == [UNDERWATER], str(transitions))
	var rest_depth := player.water_depth
	await _ticks(120)
	_check("holds depth with no input", absf(player.water_depth - rest_depth) < 0.4, "%.2f then %.2f m" % [rest_depth, player.water_depth])
	_press(KEY_CTRL)
	await _ticks(60)
	_release_all()
	_press(KEY_W)
	await _ticks(90)
	var cruise := player.velocity.length()
	_check("swims at normal speed for free", absf(cruise - 5.0) < 0.15 and player.stamina.current == 100.0, "%.2f m/s" % cruise)
	_press(KEY_SHIFT)
	await _ticks(75)
	_check("high-speed swimming is much faster", player.velocity.length() > 11.0, "%.2f m/s" % player.velocity.length())
	_check("and spends stamina", absf(player.stamina.current - 75.0) < 2.0, "%.1f left after 1.25 s" % player.stamina.current)
	await _shot("03_underwater_sprint")
	_release_all()
	await _ticks(90)
	_check("glides to rest", player.velocity.length() < 0.6, "%.2f m/s" % player.velocity.length())
	await _place(Vector3(0, -9, -10), -45.0)
	var start := player.global_position
	_press(KEY_W)
	await _ticks(45)
	var travelled := player.global_position - start
	_check("forward follows the camera pitch", travelled.y < -1.5 and travelled.z < -1.5, str(travelled))
	_release_all()
	_press(KEY_CTRL)
	await _ticks(240)
	_check("the seabed is solid", player.global_position.y > -16.1 and player.get_state_id() == UNDERWATER, "%.2f m" % player.global_position.y)
	_release_all()
	# Ctrl plus W and Shift together: the modifiers must not block each other.
	await _place(Vector3(0, -6, -10), 0.0)
	_press(KEY_CTRL)
	_press(KEY_SHIFT)
	_press(KEY_W)
	await _ticks(40)
	_check("Ctrl, Shift and W work together", player.velocity.y < -5.0 and player.velocity.z < -5.0, str(player.velocity))
	_release_all()


func _stamina() -> void:
	_section("Stamina")
	await _place(Vector3(0, -8, 5 - 25), 0.0)
	rig.yaw = 0.0
	_press(KEY_W)
	_press(KEY_SHIFT)
	var ticks := 0
	while not player.stamina.is_exhausted and ticks < 600:
		await _ticks(1)
		ticks += 1
		if player.global_position.z < -60.0:
			rig.yaw = PI
		elif player.global_position.z > -15.0:
			rig.yaw = 0.0
	_check("full stamina lasts five seconds", absi(ticks - 300) <= 5, "%.2f s" % (ticks / 60.0))
	_check("the HUD says so", (hud.get_node("%StaminaLabel") as Label).visible)
	await _shot("04_exhausted")
	await _ticks(90)
	_check("exhaustion returns to normal speed, not a stop", absf(player.velocity.length() - 5.0) < 0.5, "%.2f m/s" % player.velocity.length())
	await _ticks(120)
	_check("still holding Shift does not stutter back into sprint", not player.is_sprinting and player.stamina.current > 30.0, "stamina %.0f" % player.stamina.current)
	_release(KEY_SHIFT)
	await _ticks(2)
	_press(KEY_SHIFT)
	await _ticks(5)
	_check("pressing Shift again sprints", player.is_sprinting)
	_release_all()
	await _ticks(2)
	var before := player.stamina.current
	await _ticks(40)
	_check("regeneration waits for its delay", absf(player.stamina.current - before) < 0.01)
	await _ticks(300)
	_check("then refills completely", player.stamina.current == 100.0, "%.0f" % player.stamina.current)


func _leaving_water() -> void:
	_section("Leaving and entering water")
	await _place(Vector3(0, -6, -20), 0.0)
	_track()
	_press(KEY_SPACE)
	await _ticks(180)
	_check("swimming up arrives at the surface, once", transitions == [SURFACE], str(transitions))
	_release_all()
	await _place(Vector3(0, -8, -20), 55.0)
	_track()
	_press(KEY_W)
	_press(KEY_SHIFT)
	while player.get_state_id() == UNDERWATER:
		await _ticks(1)
	await _ticks(16)
	await _shot("05_breach")
	_release_all()
	await _ticks(200)
	_check("a fast ascent leaps clear of the water", transitions[0] == AIR and _highest > 1.0, "feet reached %.2f m" % _highest)
	_check("and falls back in with one water entry", events == ["water_exited", "water_entered"], "%s %s" % [events, transitions])
	await _place(Vector3(-24, 9.1, 8), 0.0)
	_track()
	_press(KEY_W)
	await _ticks(150)
	_release_all()
	_check("a high dive plunges underwater", transitions == [AIR, UNDERWATER], str(transitions))
	_check("and slows smoothly, short of the seabed", _deepest < -3.0 and _deepest > -13.0, "deepest %.2f m" % _deepest)
	await _place(Vector3(27, -1.4, 0), 0.0, 120)
	rig.yaw = PI / 2.0
	_press(KEY_W)
	await _ticks(40)
	await _tap(KEY_SPACE)
	await _ticks(50)
	_check("climbs from the water onto the dock", player.get_state_id() == GROUND and player.global_position.y > 0.3, str(player.global_position))
	_release_all()


func _crossing() -> void:
	_section("Crossing the waterline repeatedly")
	# Porpoise through the surface and look for broken states or speeds.
	await _place(Vector3(0, -5, -20), 30.0)
	_track()
	_press(KEY_W)
	var fastest := 0.0
	for i in 900:
		var rising := (i / 50) % 2 == 0
		rig.pitch = deg_to_rad(40.0 if rising else -35.0)
		if i % 100 == 0:
			_release(KEY_CTRL)
			_press(KEY_SPACE)
		elif i % 100 == 50:
			_release(KEY_SPACE)
			_press(KEY_CTRL)
		rig.yaw = PI if player.global_position.z < -60.0 else (0.0 if player.global_position.z > -15.0 else rig.yaw)
		if i % 120 == 0:
			_press(KEY_SHIFT)
		elif i % 120 == 100:
			_release(KEY_SHIFT)
		await _ticks(1)
		fastest = maxf(fastest, player.velocity.length())
	_release_all()
	var changes := transitions.size()
	_check("15 s of crossing the waterline stays controlled", changes >= 8 and changes < 40 and fastest < 22.0, "%d changes, top speed %.1f m/s" % [changes, fastest])


func _surfing() -> void:
	_section("Surfing")
	await _place(Vector3(0, 2.1, 30), 0.0)
	_track()
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(260)
	_check("sprinting off the beach runs onto the water", transitions == [SURF], str(transitions))
	_check("surfing reaches its top speed", absf(_planar_speed() - 15.0) < 3.0, "%.1f m/s" % _planar_speed())
	_check("rides on the surface", absf(player.water_depth) < 0.2, "%.2f m deep" % player.water_depth)
	await _shot("06_surf")
	var before := _planar_speed()
	_press(KEY_D)
	await _ticks(30)
	_check("carves without losing its speed", _planar_speed() > before - 1.5, "%.1f to %.1f m/s" % [before, _planar_speed()])
	_release(KEY_D)
	_track()
	var start := player.global_position
	await _tap(KEY_SPACE)
	await _ticks(20)
	await _shot("07_launch")
	await _ticks(70)
	var leap := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check("launches high and lands surfing again", _highest > 3.0 and transitions == [AIR, SURF], "%.1f m high, %.0f m travelled, %s %s" % [_highest, leap, transitions, events])
	_release(KEY_SHIFT)
	_release(KEY_W)
	await _ticks(180)
	_check("sinks to swimming once the speed is gone", player.get_state_id() == SURFACE, str(transitions))
	_release_all()
	await _place(OPEN_WATER, 0.0, 60)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(90)
	_check("sprinting at the surface rises into a surf", player.get_state_id() == SURF)
	await _tap(KEY_CTRL, 6)
	await _ticks(20)
	_check("dives straight from surfing", player.get_state_id() == UNDERWATER and _planar_speed() > 6.0, "%.1f m/s" % _planar_speed())
	_release_all()


func _dashing() -> void:
	_section("Dashing")
	await _place(Vector3(0, 2.1, 50), 0.0)
	var start := player.global_position
	_press(KEY_W)
	await _tap(KEY_F)
	await _ticks(20)
	_check("dashes on the ground", start.z - player.global_position.z > 2.8 and player.stamina.current < 90.0, "%.1f m" % (start.z - player.global_position.z))
	_release_all()
	await _place(Vector3(0, -8, -10), 0.0)
	await _tap(KEY_F)
	await _ticks(8)
	_check("dashes underwater", player.velocity.length() > 18.0, "%.1f m/s" % player.velocity.length())
	await _ticks(20)
	_check("returns to swimming", player.get_state_id() == UNDERWATER)
	await _place(Vector3(0, -6, -20), 65.0)
	_track()
	_press(KEY_W)
	await _ticks(10)
	await _tap(KEY_F)
	await _ticks(60)
	_release_all()
	_check("an upward dash leaps out of the sea", _highest > 2.0 and _highest < 6.0, "feet reached %.1f m" % _highest)
	await _place(Vector3(0, 2.1, 50), 0.0)
	await _tap(KEY_F, 2)
	var evaded := not player.receive_hit(HitInfo.create(10.0, &"bullet", player.global_position, Vector3.ZERO, null))
	await _ticks(60)
	var landed := player.receive_hit(HitInfo.create(10.0, &"bullet", player.global_position, Vector3.ZERO, null))
	_check("hits miss during a dash and land after it", evaded and landed and player.health.current == 90.0)
	player.health.reset()


func _camera() -> void:
	_section("Camera")
	await _place(Vector3(0, 2.1, 58), -10.0)
	rig.yaw = 0.0
	await _ticks(30)
	var follow_error := (rig.camera.global_position - player.global_position).length()
	_check("sits at its follow distance", follow_error > 4.0 and follow_error < 6.5, "%.2f m" % follow_error)
	await _place(Vector3(-24, 2.1, 23.2), -5.0)
	rig.yaw = PI
	await _ticks(30)
	var near := (rig.camera.global_position - player.global_position).length()
	_check("pulls in rather than entering a wall", near < 4.0, "%.2f m" % near)
	rig.pitch = 0.0
	rig.look(Vector2(0, 500))
	_check("pitch stops at its lower limit", absf(rad_to_deg(rig.pitch) + 70.0) < 0.1)
	rig.look(Vector2(0, -500))
	_check("pitch stops at its upper limit", absf(rad_to_deg(rig.pitch) - 60.0) < 0.1)
	rig.pitch = 0.0
	rig.yaw = 0.0
	rig.look(Vector2(30, 10))
	_check("mouse right turns right, mouse down looks down", rig.yaw < 0.0 and rig.pitch < 0.0)


## Run with --fixed-fps 144 to test frames that fall between physics ticks.
func _smooth() -> void:
	_section("Camera smoothness")
	await _place(Vector3(0, -8, -10), 0.0)
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(120)
	await get_tree().process_frame
	await get_tree().process_frame
	var steps: Array[float] = []
	var last := rig.camera.global_position.z
	for i in 150:
		await get_tree().process_frame
		steps.append(last - rig.camera.global_position.z)
		last = rig.camera.global_position.z
	_release_all()
	var slowest: float = steps.min()
	var fastest: float = steps.max()
	_check("moves evenly on every drawn frame", slowest > 0.0 and fastest / slowest < 1.05, "%.4f to %.4f m per frame" % [slowest, fastest])


func _controls() -> void:
	_section("Other controls")
	await _place(Vector3(10, 2.1, 50), 0.0)
	await _tap(KEY_R)
	await _ticks(5)
	_check("R returns to the start", Vector2(player.global_position.x, player.global_position.z - 30.0).length() < 0.1, str(player.global_position))
	var readout: Label = hud.get_node("%DebugLabel")
	await _tap(KEY_F3)
	_check("F3 shows the readout", readout.visible)
	await _tap(KEY_F3)
	_check("F3 hides it again", not readout.visible)
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _ticks(5)
	rig.yaw = 0.0
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(400, 0)
	motion.screen_relative = motion.relative
	Input.parse_input_event(motion)
	await _ticks(2)
	_check("mouse movement turns the camera", rig.yaw < -0.5, "%.2f rad" % rig.yaw)
	_press(KEY_ESCAPE)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("Esc pauses and frees the mouse", get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	_release(KEY_ESCAPE)
	await get_tree().process_frame
	_press(KEY_ESCAPE)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("Esc resumes", not get_tree().paused)
	_release(KEY_ESCAPE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _names() -> void:
	_section("Character names")
	var original := player.character.display_name
	player.character.display_name = "Test Name"
	_check("renaming a profile updates the HUD at once", (hud.get_node("%CharacterName") as Label).text == "Test Name")
	player.character.display_name = original
	var other: CharacterProfile = load("res://resources/characters/protagonist_male.tres")
	player.character = other
	_check("swapping the protagonist keeps the same controller", (hud.get_node("%CharacterName") as Label).text == other.display_name and player.tuning != null)


func _no_motion_blur() -> void:
	_section("Motion blur")
	_check("temporal filtering is off", not get_viewport().use_taa and get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR)
	_check("no compositor or camera blur effects", rig.camera.compositor == null and rig.camera.attributes == null)
