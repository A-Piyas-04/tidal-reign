extends PlayTest
## Ability, damage and enemy checks in the movement test arena.

const RAZORFIN := "res://scenes/enemies/razorfin.tscn"
const OPERATIVE := "res://scenes/enemies/operative.tscn"
const DRONE := "res://scenes/enemies/sentinel_drone.tscn"
const YARD := Vector3(0.0, 2.1, 50.0)


func sections() -> Dictionary[String, Callable]:
	return {
		"shot": _shot_ability,
		"blade": _blade,
		"shield": _shield,
		"vortex": _vortex,
		"grasp": _grasp,
		"razorfin": _razorfin,
		"operative": _operative,
		"drone": _drone,
		"player": _player_damage,
		"saves": _saves,
	}


func _shot_ability() -> void:
	_section("Hydro Shot")
	await _reset(YARD)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(10)
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _ticks(3)
	_check("locked abilities do nothing", _projectiles() == 0)
	Game.unlock(&"hydro_shot")
	for distance: float in [2.0, 12.0, 28.0]:
		var dummy := _dummy(YARD + Vector3(0, 1.1, -distance))
		await _aim_at(dummy)
		_mouse(MOUSE_BUTTON_LEFT, true)
		await _ticks(5)
		_mouse(MOUSE_BUTTON_LEFT, false)
		await _ticks(45)
		_check("hits a target at %d m" % int(distance), dummy.hits.size() == 1, "%d hits" % dummy.hits.size())
		dummy.queue_free()
		_mouse(MOUSE_BUTTON_RIGHT, false)
		await _ticks(5)
	var thin := _dummy(YARD + Vector3(0, 1.1, -20), 0.12)
	var fired: Array[int] = [0]
	player.abilities.get_ability(&"hydro_shot").released.connect(func() -> void: fired[0] += 1)
	await _aim_at(thin)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(100)
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _ticks(30)
	_check("never passes through a thin target", fired[0] >= 4 and thin.hits.size() == fired[0], "%d fired, %d hit" % [fired[0], thin.hits.size()])
	_mouse(MOUSE_BUTTON_RIGHT, false)
	thin.queue_free()
	await _ticks(90)
	_check("projectiles clean themselves up", _projectiles() == 0)


func _blade() -> void:
	_section("Tidal Blade")
	Game.unlock(&"hydro_shot")
	Game.unlock(&"tidal_blade")
	await _reset(YARD)
	var front := _dummy(YARD + Vector3(0, 1.1, -1.8))
	var behind := _dummy(YARD + Vector3(0, 1.1, 2.0))
	await _ticks(3)
	for i in 3:
		await _click()
		await _ticks(16)
	await _ticks(60)
	_check("three presses chain three hits, once each", front.hits.size() == 3, "%d hits" % front.hits.size())
	_check("the last hit is the strongest", front.hits.size() == 3 and front.hits[2].damage > front.hits[0].damage)
	_check("does not hit behind", behind.hits.is_empty())
	_check("control returns afterwards", player.speed_factor == 1.0 and player.facing_override == Vector3.ZERO)
	front.queue_free()
	behind.queue_free()


func _shield() -> void:
	_section("Hydro Shield")
	Game.unlock(&"hydro_shield")
	await _reset(YARD)
	_press(KEY_Q)
	await _ticks(4)
	player.receive_hit(_hit(20.0))
	_check("a perfect block costs nothing", player.health.current == 100.0 and player.stamina.current > 98.0, "stamina %.0f" % player.stamina.current)
	await _ticks(40)
	var before := player.stamina.current
	player.receive_hit(_hit(20.0))
	_check("a late block costs stamina, not health", player.health.current == 100.0 and player.stamina.current < before - 15.0, "%.0f to %.0f" % [before, player.stamina.current])
	for i in 6:
		player.receive_hit(_hit(30.0))
	await _ticks(3)
	_check("the shield breaks when stamina runs out", not player.abilities.get_ability(&"hydro_shield").is_active and player.stamina.is_exhausted)
	_release_all()
	await _ticks(60)
	player.receive_hit(_hit(10.0))
	_check("hits land without it", player.health.current < 100.0)


func _vortex() -> void:
	_section("Vortex")
	Game.unlock(&"vortex")
	await _reset(YARD)
	var body := _spawn(DRONE, YARD + Vector3(3, 1.5, -14))
	body.tuning = body.tuning.duplicate()
	body.tuning.attack_range = 0.0
	await _ticks(5)
	rig.yaw = 0.0
	rig.pitch = deg_to_rad(-6)
	var full := body.health.current
	await _tap(KEY_1)
	await _ticks(260)
	_check("damages what it catches", not is_instance_valid(body) or body.health.current < full - 15.0)
	_check("goes on cooldown", player.abilities.get_ability(&"vortex").cooldown_left > 0.0)
	if is_instance_valid(body):
		body.queue_free()


func _grasp() -> void:
	_section("Water Grasp")
	Game.unlock(&"water_grasp")
	await _reset(YARD)
	var crate := GrabbableBody.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	crate.add_child(shape)
	level.add_child(crate)
	crate.global_position = YARD + Vector3(0, 0.5, -6)
	var victim := _dummy(YARD + Vector3(0, 1.1, -16), 1.0)
	await _ticks(20)
	_press(KEY_2)
	await _ticks(50)
	_check("lifts an object", crate.global_position.y > 3.0, "%.1f m" % crate.global_position.y)
	rig.pitch = 0.0
	await _ticks(20)
	_release(KEY_2)
	await _ticks(50)
	_check("throws it at the target", victim.hits.size() >= 1 and victim.hits[0].category == &"grasp", "%d hits" % victim.hits.size())
	crate.queue_free()
	victim.queue_free()


func _razorfin() -> void:
	_section("Razorfin")
	await _reset(Vector3(0, -8, -20))
	var fish := _spawn(RAZORFIN, Vector3(0, -7, -34))
	var states: Dictionary[int, bool] = {}
	var telegraphs := 0
	var was_warning := false
	var highest := -INF
	for i in 900:
		await _ticks(1)
		if not is_instance_valid(fish):
			break
		states[fish.state] = true
		var warning := fish.state == Enemy.State.TELEGRAPH
		telegraphs += int(warning and not was_warning)
		was_warning = warning
		highest = maxf(highest, fish.global_position.y)
	_check("notices, warns and attacks", states.has(Enemy.State.TELEGRAPH) and states.has(Enemy.State.ATTACK), "%d attacks in 15 s" % telegraphs)
	_check("can hurt the player", player.health.current < 100.0, "health %.0f" % player.health.current)
	_check("stays in the water", highest < -0.5, "highest %.1f m" % highest)
	fish.receive_hit(_hit(999.0))
	_check("can be defeated", not fish.is_alive())
	fish.queue_free()


func _operative() -> void:
	_section("Operative")
	await _reset(YARD)
	var guard := _spawn(OPERATIVE, YARD + Vector3(0, 0, -14))
	var fired := false
	for i in 720:
		await _ticks(1)
		fired = fired or guard.state == Enemy.State.ATTACK
	_check("aims and fires", fired)
	_check("hits a player who stands still", player.health.current < 100.0, "health %.0f" % player.health.current)
	_check("stays on its feet", guard.global_position.y > 1.8, "%.1f m" % guard.global_position.y)
	guard.global_position = Vector3(0, -3, -25)
	await _ticks(150)
	_check("drowns in deep water", not is_instance_valid(guard) or not guard.is_alive())
	if is_instance_valid(guard):
		guard.queue_free()


func _drone() -> void:
	_section("Sentinel drone")
	await _reset(YARD)
	var drone := _spawn(DRONE, YARD + Vector3(0, 3, -12))
	for i in 720:
		await _ticks(1)
	_check("charges and hits with shock bolts", player.health.current < 100.0, "health %.0f" % player.health.current)
	_check("keeps its distance", drone.global_position.distance_to(player.global_position) > 4.0)
	drone.receive_hit(_hit(999.0))
	await _ticks(70)
	_check("explodes and is removed", not is_instance_valid(drone))


func _player_damage() -> void:
	_section("Player damage and defeat")
	await _reset(YARD)
	player.receive_hit(HitInfo.create(10.0, &"bullet", player.global_position, Vector3.RIGHT * 500.0, null, 0.4))
	await _ticks(2)
	_check("knockback is limited", player.velocity.length() < 15.0, "%.1f m/s" % player.velocity.length())
	_check("a heavy hit staggers briefly", player.get_state_id() == MovementState.Id.DISABLED)
	await _ticks(50)
	_check("and control returns", player.get_state_id() == GROUND, MovementState.Id.keys()[player.get_state_id()])
	await _place(Vector3(0, -11, -20), 0.0, 60)
	var before := rig.camera.global_position.y
	player.receive_hit(HitInfo.create(5.0, &"boss", player.global_position, Vector3.ZERO, null, 0.5))
	await _ticks(25)
	var moved := absf(rig.camera.global_position.y - before)
	_check("a hit deep under water leaves the camera there", moved < 1.0, "moved %.2f m" % moved)


func _saves() -> void:
	_section("Saves")
	var kept := SaveSystem.load_progress()
	var sample := {"protagonist": "protagonist_male", "level": "facility", "checkpoint": "pump", "abilities": ["vortex"], "collectibles": []}
	SaveSystem.store(sample)
	SaveSystem.store(sample)
	_check("progress survives a round trip", SaveSystem.load_progress().get("checkpoint") == "pump")
	var file := FileAccess.open(SaveSystem.PATH, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	_check("a damaged save falls back to the backup", SaveSystem.load_progress().get("level") == "facility")
	if kept.is_empty():
		DirAccess.remove_absolute(SaveSystem.PATH)
		DirAccess.remove_absolute(SaveSystem.BACKUP)
	else:
		SaveSystem.store(kept)
		SaveSystem.store(kept)


# --- Helpers ---

func _reset(point: Vector3) -> void:
	player.abilities.cancel_all()
	player.health.reset()
	_mouse(MOUSE_BUTTON_LEFT, false)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _place(point, 0.0, 30)


func _aim_at(target: Node3D) -> void:
	_mouse(MOUSE_BUTTON_RIGHT, true)
	for i in 25:
		var camera := rig.camera
		var offset := Targeting.aim_point(target) - camera.global_position
		rig.yaw = atan2(-offset.x, -offset.z)
		rig.pitch = asin(offset.normalized().y)
		await _ticks(1)


func _click() -> void:
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(2)
	_mouse(MOUSE_BUTTON_LEFT, false)


func _mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = TEST_DEVICE
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _hit(damage: float) -> HitInfo:
	return HitInfo.create(damage, &"bullet", player.get_aim_point(), Vector3.ZERO, null)


func _projectiles() -> int:
	return level.find_children("*", "HydroProjectile", true, false).size()


func _dummy(point: Vector3, radius: float = 0.45) -> TargetDummy:
	var dummy := TargetDummy.new()
	level.add_child(dummy)
	dummy.setup(radius)
	dummy.global_position = point
	return dummy


func _spawn(path: String, point: Vector3) -> Enemy:
	var enemy := (load(path) as PackedScene).instantiate() as Enemy
	enemy.starts_alerted = true
	level.add_child(enemy)
	enemy.global_position = point
	return enemy
