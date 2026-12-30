extends Node
## Starts every level at every checkpoint, and saves, quits and continues.
##
## python tools/gd.py window --fixed-fps 60 --resolution 480x270 res://tests/flow_checks.tscn -- [--level=ship]

func _ready() -> void:
	var checks := FlowChecks.new()
	checks.name = "FlowChecks"
	get_tree().root.add_child.call_deferred(checks)


class FlowChecks:
	extends Node

	const LEVELS: Array[StringName] = [&"island", &"facility", &"ship", &"abyss"]
	const DIRECTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]
	const LEARNED: Array[StringName] = [&"hydro_shot", &"tidal_blade", &"hydro_shield", &"vortex", &"water_grasp", &"leviathan_surge"]

	var _failures: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		SaveSystem.path = "user://%s.json" % SaveSystem.test_name("check")
		SaveSystem.backup = "user://%s.backup.json" % SaveSystem.test_name("check")
		_run()

	func _run() -> void:
		await get_tree().process_frame
		var only: Array[StringName] = LEVELS.duplicate()
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--level="):
				only = [StringName(argument.trim_prefix("--level="))]
		for ability in LEARNED:
			Game.unlock(ability)
		for id in only:
			await _check_level(id)
		await _check_saving()
		for file: String in [SaveSystem.path, SaveSystem.backup]:
			DirAccess.remove_absolute(file)
		print("\n%s" % ("FLOW OK" if _failures == 0 else "%d FAILED" % _failures))
		get_tree().quit(mini(_failures, 1))

	func _report(passed: bool, text: String) -> void:
		if not passed:
			_failures += 1
		print("  %s  %s" % ["ok  " if passed else "FAIL", text])

	func _wait_for_level() -> LevelRoot:
		for i in 14400:
			await get_tree().physics_frame
			var level := get_tree().current_scene as LevelRoot
			if level and is_instance_valid(Game.player) and level.mission.current:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				return level
		return null

	func _check_level(id: StringName) -> void:
		print("\n%s" % id)
		Game.go_to_level(id)
		var level := await _wait_for_level()
		if level == null:
			_report(false, "did not load")
			return
		var steps := level.mission.plan.steps
		var marks: Array[StringName] = []
		for step in steps:
			if step.checkpoint != &"" and not marks.has(step.checkpoint):
				marks.append(step.checkpoint)
		for mark in marks:
			# Leave first, so that waiting does not find the old level.
			get_tree().current_scene.queue_free()
			await get_tree().process_frame
			Game.go_to_level(id, mark)
			level = await _wait_for_level()
			if level == null:
				_report(false, "%s did not load" % mark)
				continue
			await _check_start(level, mark)

	func _check_start(level: LevelRoot, mark: StringName) -> void:
		var player := Game.player
		var spot := level.find_checkpoint(mark).global_position
		player.health.invulnerable = true
		await _ticks(90)
		var drift := player.global_position.distance_to(spot)
		var step := level.mission.current
		var began := step != null and (step.checkpoint == mark or _comes_after(level, step, mark))
		var reach := 0.0
		for direction in DIRECTIONS:
			var before := player.global_position
			Input.action_press(direction)
			await _ticks(50)
			Input.action_release(direction)
			reach = maxf(reach, before.distance_to(player.global_position))
		# The closing arena sweeps the hero in, so only the step that owns the checkpoint must hold still.
		var holds := drift < 4.0 or (step != null and step.checkpoint != mark)
		var fine := holds and began and reach > 1.5
		_report(fine, "%-14s step %-12s drift %.1f m, can move %.1f m, %s" % [mark, step.id if step else &"none", drift, reach, MovementState.Id.keys()[player.get_state_id()]])

	func _comes_after(level: LevelRoot, step: MissionStep, mark: StringName) -> bool:
		var seen := false
		for other in level.mission.plan.steps:
			seen = seen or other.checkpoint == mark
			if other == step:
				return seen
		return false

	## Outfits: chosen, shown, remembered, and absent from older saves.
	func _check_costumes() -> void:
		var hero := &"protagonist_female"
		Game.quit_to_menu()
		await _ticks(20)
		Game.wear(hero, &"riptide")
		Game.new_game(hero)
		await _wait_for_level()
		_report(_outfit().ends_with("hero_female_tide_visual.tscn"), "the chosen costume is worn in the level: %s" % _outfit().get_file())
		Game.reach_checkpoint(&"reef")
		Game.wear(hero, &"guardian")
		await _ticks(5)
		_report(_outfit().ends_with("hero_female_visual.tscn") and SaveSystem.load_progress().get("costume") == "guardian", "changing the costume in the level shows it and saves it")
		Game.wear(hero, &"riptide")
		Game.quit_to_menu()
		await _ticks(20)
		Game.wear(hero, &"guardian")
		Game.continue_game()
		await _wait_for_level()
		_report(_outfit().ends_with("hero_female_tide_visual.tscn"), "continuing brings back the saved costume")
		var older := SaveSystem.load_progress()
		older.erase("costume")
		SaveSystem.store(older)
		Game.quit_to_menu()
		await _ticks(20)
		_report(Game.continue_game(), "a save from before there were costumes loads")
		await _wait_for_level()
		_report(_outfit().ends_with("hero_female_visual.tscn"), "and wears the first costume")
		var other := &"protagonist_male"
		Game.quit_to_menu()
		await _ticks(20)
		_report(Game.profile(other).costumes.size() == 2, "the other hero has two costumes too")
		Game.wear(other, &"stormbreaker")
		Game.new_game(other)
		await _wait_for_level()
		Game.reach_checkpoint(&"reef")
		_report(_outfit().ends_with("hero_male_storm_visual.tscn") and SaveSystem.load_progress().get("costume") == "stormbreaker", "his second costume is worn in the level and saved")
		Game.wear(other, &"guardian")
		await _ticks(5)
		_report(_outfit().ends_with("hero_male_visual.tscn"), "and changes back to the first")


	func _outfit() -> String:
		return Game.player.presentation.visual.scene_file_path if Game.player and Game.player.presentation.visual else ""

	func _check_saving() -> void:
		print("\nsaving")
		Game.new_game(&"protagonist_male")
		var level := await _wait_for_level()
		_report(level != null and level.level_id == &"island" and Game.player.character.id == &"protagonist_male", "a new game starts on the island as the chosen hero")
		_report(not Game.is_unlocked(&"vortex"), "a new game starts without powers")
		Game.unlock(&"hydro_shot")
		Game.collect(&"island_1")
		Game.reach_checkpoint(&"reef")
		Game.quit_to_menu()
		await _ticks(30)
		_report(get_tree().current_scene.scene_file_path == Game.MAIN_MENU, "quits to the menu")
		Game.protagonist_id = &"protagonist_female"
		_report(SaveSystem.has_save() and Game.continue_game(), "finds the save")
		level = await _wait_for_level()
		_report(level != null and Game.checkpoint_id != &"" and Game.protagonist_id == &"protagonist_male" and Game.is_unlocked(&"hydro_shot") and Game.has_collected(&"island_1"), "continues with hero, powers and finds at %s" % Game.checkpoint_id)
		await _check_costumes()
		# A damaged file falls back to the backup.
		Game.reach_checkpoint(Game.checkpoint_id)
		var file := FileAccess.open(SaveSystem.path, FileAccess.WRITE)
		file.store_string("{ broken")
		file.close()
		_report(SaveSystem.has_save(), "a damaged save falls back to the backup")
		# Death and restart.
		Game.player.health.invulnerable = false
		Game.player.health.apply(HitInfo.create(9999.0, &"burst", Vector3.ZERO, Vector3.ZERO, null))
		await _ticks(60)
		_report(Game.player.health.is_dead, "the hero can fall")
		Game.reload_checkpoint()
		await _ticks(5)
		level = await _wait_for_level()
		await _ticks(30)
		_report(level != null and not Game.player.health.is_dead, "restarts at the checkpoint")

	func _ticks(count: int) -> void:
		for i in count:
			await get_tree().physics_frame
