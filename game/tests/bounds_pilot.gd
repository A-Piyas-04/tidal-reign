extends MissionPilot
## Tries to swim out of the Abyss: from the trench and from the arena, in every
## direction and upwards, then checks that the hero can still swim back.
##
## python tools/gd.py window --fixed-fps 60 --disable-vsync res://tests/bounds_run.tscn -- --level=abyss [--from=boss] [--part=collectibles] [--place=4]

const TRENCH: Array[Vector3] = [Vector3(0, -34, 186), Vector3(4, -48, 154), Vector3(-3, -62, 128), Vector3(-7, -74, 105), Vector3(-4, -84, 85), Vector3(0, -96, 52)]


func _play_level() -> void:
	var boss := level.get_node("Boss") as Sovereign
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	if options.get("part", "") != "collectibles":
		await _push_everywhere(boss)
	print("  collectibles")
	for id: StringName in [&"abyss_1", &"abyss_2"]:
		var goal := (level.get_node("Pickups/" + String(id).to_pascal_case()) as Node3D).global_position
		var start := TRENCH[1] if id == &"abyss_1" else TRENCH[3]
		player.global_position = start
		if id == &"abyss_2":
			# Over the skull that lies before the pocket.
			await _go(Vector3(-14, -66, 111), _Guide.new(), {"swim": true, "near": 1.0, "limit": 8.0})
		await _go(goal, _Guide.new(), {"swim": true, "near": 0.3, "limit": 12.0})
		print("  %s  %s at %.1v from %.1v, hero at %s" % ["ok   " if Game.has_collected(id) else "MISSED", id, goal, start, _place_text()])
	mission.set_physics_process(false)
	mission.current = null


## From the boss checkpoint it tests the arena, otherwise the trench.
func _push_everywhere(boss: Sovereign) -> void:
	if options.from == "boss":
		for tilt: float in [0.0, 0.5, 1.1]:
			for i in 12:
				var angle := TAU * i / 12.0
				await _push(boss.arena.global_position + Vector3(sin(angle) * 6.0, 14.0, cos(angle) * 6.0), Vector3(sin(angle), tilt, cos(angle)).normalized())
		return
	var only: String = options.get("place", "")
	for place in TRENCH if only == "" else [TRENCH[int(only)]]:
		for tilt: float in [-0.5, 0.4, 1.5]:
			for i in 8:
				var angle := TAU * i / 8.0
				await _push(place, Vector3(sin(angle), tilt, cos(angle)).normalized())


## Swims one way at full speed for seven seconds, then back for three.
func _push(from: Vector3, direction: Vector3) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	_face(direction)
	_hold(&"move_forward", true)
	_hold(&"sprint", true)
	await _ticks(420)
	var reached := player.global_position
	var back := 0.0
	# Straight back first; if something is in the way, any way out will do.
	for way: Vector3 in [from - reached, Vector3(-reached.x, 6, 0), Vector3.UP, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		if back > 5.0:
			break
		_face(way.normalized())
		await _ticks(180)
		back = player.global_position.distance_to(reached)
	_release_all()
	_heal()
	var free := back > 5.0 or reached.distance_to(from) < 5.0
	failures += int(not free)
	print("  %s  %.1v towards %.1v reached %.1v, came back %.1f m" % ["ok   " if free else "STUCK", from, direction, reached, back])
