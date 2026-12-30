extends PlayTest
## Checks the Sovereign fight: fairness, openings, phases and the ending.

var boss: Sovereign


func level_scene() -> PackedScene:
	return load("res://tests/boss_arena.tscn")


func sections() -> Dictionary[String, Callable]:
	return {
		"spawn": _spawn_deep,
		"phase1": _fight.bind(1),
		"phase2": _fight.bind(2),
		"phase3": _fight.bind(3),
		"pillar": _pillar,
		"cable": _cable,
		"finish": _finish,
	}


func _spawn_deep() -> void:
	_section("Starting deep under water")
	await _ticks(120)
	_check("the player stays at that depth", absf(player.global_position.y + 42.0) < 0.5, "%.1f m" % player.global_position.y)


func _start(phase: int) -> void:
	boss = level.get_node("Boss")
	Game.player = player
	for id: StringName in [&"hydro_shot", &"tidal_blade", &"hydro_shield", &"vortex", &"water_grasp"]:
		Game.unlock(id)
	await _place(Vector3(0, -42, 10), 0.0, 10)
	boss.begin(phase)


## Watches a passive player for 70 seconds of game time.
func _fight(phase: int) -> void:
	_section("Phase %d against a player who stands still" % phase)
	await _start(phase)
	var warned := {}
	var shortest := INF
	var warning := 0.0
	var damage := 0.0
	var last := boss.state
	var furthest := 0.0
	player.health.damaged.connect(func(_hit: HitInfo) -> void: player.health.current = 100.0)
	var counts := {}
	var tally := [0.0]
	player.hurt.connect(func(hit: HitInfo) -> void: tally[0] += hit.damage)
	for i in 4200:
		await _ticks(1)
		if boss.state != last:
			var from: String = Sovereign.State.keys()[last]
			if from.ends_with("_WARN"):
				shortest = minf(shortest, warning)
				warned[from] = true
			counts[Sovereign.State.keys()[boss.state]] = counts.get(Sovereign.State.keys()[boss.state], 0) + 1
			last = boss.state
			warning = 0.0
		warning += 1.0 / 60.0
		var offset := boss.global_position - boss.arena.global_position
		furthest = maxf(furthest, Vector2(offset.x, offset.z).length())
	damage = tally[0]
	print("  note  states entered: ", counts)
	_check("uses several attacks", warned.size() >= [2, 3, 3][phase - 1], ", ".join(warned.keys()))
	_check("every warning lasts at least 0.7 s", shortest >= 0.7, "shortest %.2f s" % shortest)
	_check("threatens a passive player", damage > 60.0, "%.0f damage in 70 s" % damage)
	_check("stays in the arena", furthest <= boss.arena_radius + 0.1, "%.1f m" % furthest)


func _pillar() -> void:
	_section("Lunge into a pillar")
	await _start(1)
	boss._start_circling(999.0)
	boss.global_position = Vector3(0, -42, -20)
	boss.look_at(Vector3(0, -42, 17))
	player.teleport(Vector3(0, -42, 20))
	boss._aim = Vector3(0, 0, 1)
	boss._start_lunge()
	var stunned := false
	for i in 90:
		await _ticks(1)
		stunned = stunned or boss.state == Sovereign.State.STUNNED
	_check("stuns the boss", stunned)
	var before := boss.health.current
	(boss.crown as SovereignHurtbox).receive_hit(HitInfo.create(10.0, &"projectile", Vector3.ZERO, Vector3.ZERO, player))
	_check("which then takes extra damage", is_equal_approx(before - boss.health.current, 10.0 * 1.4 * 1.6), "%.1f" % (before - boss.health.current))
	await _ticks(320)
	_check("and it recovers", boss.state != Sovereign.State.STUNNED)


func _cable() -> void:
	_section("Loose cable")
	await _start(2)
	boss._start_circling(999.0)
	boss.global_position = Vector3(0, -44, -6)
	boss.look_at(Vector3(0, -44, 20))
	boss.set_physics_process(false)
	await _place(Vector3(0, -40.5, 8), 0.0, 10)
	boss._loosen_cable()
	await _tap(KEY_2)
	await _ticks(25)
	boss.set_physics_process(true)
	_check("Water Grasp pulls it and stuns the boss", boss.state == Sovereign.State.STUNNED, Sovereign.State.keys()[boss.state])


func _finish() -> void:
	_section("Breaking all three pylons")
	await _start(1)
	var log: Array[int] = []
	var ended := [false]
	boss.phase_changed.connect(func(number: int) -> void: log.append(number))
	boss.freed.connect(func() -> void: ended[0] = true)
	await _ticks(200)
	for phase in 3:
		var crown := boss.crown as SovereignHurtbox
		crown.receive_hit(HitInfo.create(99999.0, &"projectile", Vector3.ZERO, Vector3.ZERO, player))
		_check("pylon %d breaks and shields it for a moment" % (phase + 1), boss.state == Sovereign.State.PYLON_BREAK and not crown.receive_hit(HitInfo.create(5.0, &"projectile", Vector3.ZERO, Vector3.ZERO, player)))
		await _ticks(260)
	_check("one hit never skips a phase", str(log) == "[2, 3]", str(log))
	_check("the Sovereign is freed", ended[0] and boss.state == Sovereign.State.FREED)
