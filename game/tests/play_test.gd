class_name PlayTest
extends Node
## Plays a real level through real key events and checks what happens.
## Subclasses fill [method sections] and are run as a scene:
##
## python tools/gd.py headless --fixed-fps 60 res://tests/<name>.tscn
## Options go after "--":
##   --only=ground,camera   run just these sections, so several can run at once
##   --shots=<folder>       save pictures at key moments (windowed runs only)

const GROUND := MovementState.Id.GROUND
const AIR := MovementState.Id.AIR
const SURFACE := MovementState.Id.SURFACE
const UNDERWATER := MovementState.Id.UNDERWATER
const SURF := MovementState.Id.SURF
const DASH := MovementState.Id.DASH
const TEST_DEVICE: int = 7
const OPEN_WATER := Vector3(0.0, -1.4, -20.0)

var level: Node3D
var player: Player
var rig: ThirdPersonCamera
var hud: Hud
var transitions: Array[MovementState.Id] = []
var events: Array[String] = []
var held: Dictionary[Key, bool] = {}
var failures: int = 0
var shot_folder: String = ""
var only: PackedStringArray = []

var _highest: float = -INF
var _deepest: float = INF
var _camera_wrong_side: int = 0
var _longest_wrong_side: int = 0
var _camera_in_solid: int = 0


## Section name to method. Runs in order.
func sections() -> Dictionary[String, Callable]:
	return {}


func level_scene() -> PackedScene:
	return load("res://scenes/levels/movement_test.tscn")


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			shot_folder = argument.trim_prefix("--shots=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	level = level_scene().instantiate()
	add_child(level)
	player = level.get_node("Player")
	rig = level.get_node("CameraRig")
	hud = level.get_node("GameUi/Hud")
	player.state_changed.connect(func(_from: MovementState.Id, to: MovementState.Id) -> void: transitions.append(to))
	player.jumped.connect(func() -> void: events.append("jumped"))
	player.launched.connect(func(_crest: bool) -> void: events.append("launched"))
	player.landed.connect(func(_speed: float) -> void: events.append("landed"))
	player.water_entered.connect(func(_speed: float) -> void: events.append("water_entered"))
	player.water_exited.connect(func(_speed: float) -> void: events.append("water_exited"))
	get_window().focus_exited.connect(_on_focus_lost)
	_run()


func _run() -> void:
	# The real mouse must not steer the camera during a windowed run.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var all := sections()
	for section_name: String in all:
		if only.is_empty() or only.has(section_name):
			await all[section_name].call()
	_section("Camera during everything above")
	_check("follows the player across the surface within half a second", _longest_wrong_side < 30, "longest %d ticks" % _longest_wrong_side)
	_check("never inside solid geometry", _camera_in_solid == 0, "%d ticks" % _camera_in_solid)
	print("\n%s" % ("ALL CHECKS PASSED" if failures == 0 else "%d CHECK(S) FAILED" % failures))
	get_tree().quit(mini(failures, 1))


# --- Helpers ---

func _on_focus_lost() -> void:
	# Godot releases every key when the window loses focus. That is right for
	# players, but a check must keep its keys down, so press them again.
	print("  note  window lost focus while holding ", held.keys().map(OS.get_keycode_string))
	await get_tree().process_frame
	for key: Key in held.keys():
		_press(key)



## Real typing reaches a focused window and can release a key the test is holding.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.device != TEST_DEVICE:
		print("  note  real key event during the run: ", event.as_text())


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	_highest = maxf(_highest, player.global_position.y)
	_deepest = minf(_deepest, player.global_position.y)
	var camera_depth := WaterRegion.depth_at(rig.camera.global_position)
	var submerged := player.is_submerged()
	if (submerged and camera_depth < 0.0) or (not submerged and camera_depth > 0.0):
		_camera_wrong_side += 1
		if _camera_wrong_side > _longest_wrong_side:
			_longest_wrong_side = _camera_wrong_side
	else:
		_camera_wrong_side = 0
	var query := PhysicsPointQueryParameters3D.new()
	query.position = rig.camera.global_position
	query.collision_mask = 1
	if not player.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty():
		_camera_in_solid += 1
		if _camera_in_solid == 1:
			var head: Vector3 = rig._head
			var sight := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, query.position, 1))
			print("  note  camera in ", player.get_world_3d().direct_space_state.intersect_point(query, 1)[0]["collider"])
			print("  note  camera in solid at %.2v, focus %.2v, head %.2v, reach %.2f, %s in sight of the head, %s" % [
				query.position, rig._focus, head, rig._reach, "not" if sight else "still", player.get_state_name() if player.has_method(&"get_state_name") else ""])


func _place(point: Vector3, pitch_degrees: float, settle: int = 20) -> void:
	_release_all()
	rig.yaw = 0.0
	rig.pitch = deg_to_rad(pitch_degrees)
	player.teleport(point)
	await _ticks(settle)


func _track() -> void:
	transitions.clear()
	events.clear()
	_highest = player.global_position.y
	_deepest = player.global_position.y


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _press(key: Key) -> void:
	_send(key, true)


func _release(key: Key) -> void:
	_send(key, false)


func _tap(key: Key, ticks: int = 3) -> void:
	_press(key)
	await _ticks(ticks)
	_release(key)


func _release_all() -> void:
	for key: Key in held.keys():
		_release(key)


func _send(key: Key, pressed: bool) -> void:
	if pressed:
		held[key] = true
	else:
		held.erase(key)
	var event := InputEventKey.new()
	event.device = TEST_DEVICE
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.shift_pressed = held.has(KEY_SHIFT)
	event.ctrl_pressed = held.has(KEY_CTRL)
	Input.parse_input_event(event)


func _planar_speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _section(title: String) -> void:
	print("\n%s" % title)


func _check(what: String, passed: bool, detail: String = "") -> void:
	if not passed:
		failures += 1
	print("  %s  %s%s" % ["ok  " if passed else "FAIL", what, "  [%s]" % detail if detail else ""])


func _shot(shot_name: String) -> void:
	if shot_folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_folder, shot_name])
