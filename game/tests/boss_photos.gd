extends Node
## Stages each attack of the Sovereign in the abyss and photographs it:
## python tools/gd.py window --fixed-fps 60 res://tests/boss_photos.tscn -- --out=F:/.../name [--only=beam,orbs]

var level: LevelRoot
var boss: Sovereign
var player: Player
var camera := Camera3D.new()
var out: String = ""
var number: int = 0
var floor_y: float


func _ready() -> void:
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SaveSystem.is_writing = false
	level = (load("res://scenes/levels/abyss/abyss.tscn") as PackedScene).instantiate()
	level.get_node("Mission").free()
	level.set("mission", null)
	add_child(level)
	for child in level.get_node("GameUi").find_children("*", "Control", true, false):
		(child as Control).hide()
	boss = level.get_node("Boss")
	player = level.player
	player.input.enabled = false
	player.hurt.connect(func(_hit: HitInfo) -> void: player.health.heal.call_deferred(200.0))
	floor_y = boss.arena.global_position.y
	camera.fov = 68.0
	camera.far = 4000.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	var stages: Dictionary[String, Callable] = {
		"chains": _chains, "orbs": _orbs, "whirl": _whirl, "beam": _beam, "cable": _cable, "pylon": _pylon, "crown": _crown,
	}
	for id in stages:
		if only.is_empty() or only.has(id):
			await stages[id].call()
	get_tree().quit()


func _place(x: float, up: float, z: float) -> void:
	player.teleport(Vector3(x, floor_y + up, z))


func _view(from: Vector3, to: Vector3) -> void:
	camera.global_position = from + Vector3.UP * floor_y
	camera.look_at(to + Vector3.UP * floor_y)
	camera.make_current()


## As the player sees it: behind the hero, looking at the boss.
func _over_shoulder() -> void:
	var goal := boss.global_position
	var eye := player.global_position + Vector3.UP
	var away := (eye - goal).normalized()
	camera.global_position = eye + away * 5.0 + Vector3.UP * 0.8
	camera.look_at(goal.lerp(eye, 0.4))
	camera.make_current()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _snap(title: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, number])
	print("picture %d %s" % [number, title])
	number += 1


func _phase(phase: int) -> void:
	boss.begin(phase)
	boss._start_circling(999.0)
	boss.set_physics_process(true)


func _chains() -> void:
	_place(0, 9, 36)
	_view(Vector3(3, 6, 21), Vector3(0, 8, 0))
	await _ticks(40)
	(level.get_node("Fight") as BossEncounter).begin()
	await _ticks(75)
	await _snap("chains snap")
	await _ticks(240)
	_view(Vector3(2, 6, 24), Vector3(0, 5, 0))
	await _snap("chains down")
	_view(Vector3(4, 9, 14), Vector3(0, 30, 60))
	await _ticks(20)
	await _snap("veil")


func _orbs() -> void:
	_phase(1)
	_place(0, 9, 24)
	boss.global_position = Vector3(0, floor_y + 9, -4)
	boss.look_at(player.global_position)
	boss._start_warning(Sovereign.State.ORBS_WARN, 0.8, &"boss_lunge_warn", &"orbs")
	await _ticks(100)
	_over_shoulder()
	await _snap("orbs")
	await _ticks(14)
	for orb in get_tree().get_nodes_in_group(&"targets"):
		if orb is ResonanceOrb:
			camera.global_position = (orb as Node3D).global_position + Vector3(2.6, 0.8, 2.6)
			camera.look_at((orb as Node3D).global_position)
			break
	await _snap("orb close")
	for orb in get_tree().get_nodes_in_group(&"targets"):
		if orb is ResonanceOrb:
			camera.global_position = (orb as Node3D).global_position + Vector3(4, 1, 4)
			camera.look_at((orb as Node3D).global_position)
			(orb as ResonanceOrb).receive_hit(null)
			break
	await _ticks(5)
	await _snap("orb burst")


func _whirl() -> void:
	_phase(2)
	_place(12, 5, 30)
	boss.global_position = Vector3(0, floor_y + 9, 0)
	boss._start_warning(Sovereign.State.WHIRL_WARN, 2.0, &"boss_roar", &"whirl")
	for i in 5:
		await _ticks(62 if i == 0 else 48)
		_place(12, 5, 30)
		if i == 1:
			_view(Vector3(18, 7, 42), Vector3(0, 11, 0))
			await _snap("whirl start")
		if i > 1:
			_view(Vector3(18, 7, 42), Vector3(4, 7, 10))
			await _snap("whirl %d" % i)
	for debris: FallingDebris in level.find_children("*", "FallingDebris", true, false):
		if debris.body.global_position.y < floor_y + 24.0:
			var at := debris.global_position
			camera.global_position = Vector3(at.x, floor_y + 4.0, at.z) + Vector3(5, 0, 7)
			camera.look_at(Vector3(at.x, floor_y + 4.5, at.z))
			await _snap("debris close")
			break
	await _ticks(40)
	await _snap("debris later")


func _beam() -> void:
	_phase(3)
	_place(0, 5, 28)
	boss.global_position = Vector3(0, floor_y + 9, 0)
	boss.look_at(Vector3(16, floor_y + 5, 26))
	boss._orbit_side = 1.0
	boss._aim = boss._to_player().rotated(Vector3.UP, -0.55)
	boss._start_warning(Sovereign.State.BEAM_WARN, 1.4, &"boss_beam_warn", &"beam_warn")
	boss.beam.start_warning()
	await _ticks(60)
	_over_shoulder()
	await _snap("beam warning")
	await _ticks(50)
	_over_shoulder()
	await _snap("beam")
	_view(Vector3(-16, 6, 14), Vector3(8, 7, 10))
	await _ticks(8)
	await _snap("beam side")
	camera.global_position = boss.beam.end_glow.global_position + Vector3(-5, 3, -7)
	camera.look_at(boss.beam.end_glow.global_position)
	await _snap("beam end")
	boss._stop_beam()


func _cable() -> void:
	_phase(2)
	_place(0, 9, 24)
	boss.global_position = Vector3(0, floor_y + 9, 0)
	boss.look_at(player.global_position)
	boss.set_physics_process(false)
	boss.cable.set_loose(true)
	await _ticks(40)
	var tip := boss.cable.global_position
	camera.global_position = tip + Vector3(5, 2, 6)
	camera.look_at(tip)
	await _snap("cable")
	_over_shoulder()
	await _snap("cable from the player")
	boss.cable.set_loose(false)
	boss.set_physics_process(true)


func _pylon() -> void:
	_phase(1)
	_place(0, 9, 24)
	boss.global_position = Vector3(0, floor_y + 9, 0)
	boss.look_at(player.global_position)
	await _ticks(30)
	boss._break_pylon()
	_view(Vector3(3, 13, 20), Vector3(0, 11, 4))
	await _ticks(6)
	await _snap("pylon break")
	await _ticks(50)
	await _snap("pylon falls")


func _crown() -> void:
	_phase(3)
	_place(0, 9, 24)
	boss.global_position = Vector3(0, floor_y + 9, 0)
	boss.look_at(player.global_position)
	await _ticks(20)
	boss._break_pylon()
	_view(Vector3(4, 9, 22), Vector3(0, 8, 4))
	await _ticks(55)
	await _snap("crown off")
	await _ticks(260)
	await _snap("free")
