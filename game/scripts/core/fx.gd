extends Node
## Pooled one-shot effects, hit-stop and camera shake. Autoload: Fx.
##
## An effect is a scene at res://scenes/effects/<id>.tscn whose root has a
## restart() method and a "finished" signal.

signal shake_requested(strength: float)
## A deep, slow swaying of the view, for blows of enormous weight.
signal quake_requested(strength: float)

const FOLDER := "res://scenes/effects/"
const PERSISTENT := FOLDER + "persistent/"
const LIMIT_PER_ID := 12
const STOP_SPEED := 0.05
## How far time slows after a well-timed dodge.
const SLOW_SPEED := 0.35

var _pools: Dictionary[StringName, Array] = {}
var _scenes: Dictionary[StringName, PackedScene] = {}
var _missing: Dictionary[StringName, bool] = {}
var _stop_left: float = 0.0
var _slow_left: float = 0.0
var _is_warm: bool = false
## Kept so that they never have to be read from disk in the middle of a fight.
var _lasting: Array[PackedScene] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Draws every effect once while the screen is still black. The first use of a shader
## stops the game for a moment, which must not happen in the middle of a fight.
func warm_up() -> void:
	if _is_warm or DisplayServer.get_name() == "headless":
		return
	_is_warm = true
	await get_tree().process_frame
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_transform * Vector3(0.0, 0.0, -7.0)
	var shown: Array[Node3D] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tscn"):
			var effect := spawn(StringName(file.get_basename()), at)
			if effect:
				shown.append(effect)
	var lasting: Array[Node3D] = []
	for file in ResourceLoader.list_directory(PERSISTENT):
		if file.ends_with(".tscn"):
			_lasting.append(load(PERSISTENT + file))
			var effect := _lasting[-1].instantiate() as Node3D
			add_child(effect)
			effect.global_position = at
			lasting.append(effect)
	# Whatever plays only in air or only in water, and whatever waits for its moment.
	for i in 3:
		for effect: Node3D in shown + lasting:
			for part in effect.find_children("*", "GeometryInstance3D", true, false):
				(part as GeometryInstance3D).visible = true
				if part is GPUParticles3D:
					(part as GPUParticles3D).emitting = true
		await RenderingServer.frame_post_draw
	for effect in shown:
		effect.set_process(false)
		effect.visible = false
	for effect in lasting:
		effect.queue_free()


func spawn(id: StringName, at: Vector3, normal: Vector3 = Vector3.UP, scale: float = 1.0) -> Node3D:
	var effect := _take(id)
	if effect == null:
		return null
	var up := normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	effect.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * scale), at)
	effect.reset_physics_interpolation()
	effect.call(&"restart")
	return effect


## A very short freeze for major impacts.
func hit_stop(seconds: float) -> void:
	if not Settings.get_value(&"hit_stop"):
		return
	_stop_left = maxf(_stop_left, minf(seconds, 0.12))
	Engine.time_scale = STOP_SPEED


## Slows the world for a moment, measured in real seconds.
func slow_motion(seconds: float) -> void:
	if not Settings.get_value(&"hit_stop"):
		return
	_slow_left = maxf(_slow_left, minf(seconds, 0.6))
	if _stop_left <= 0.0:
		Engine.time_scale = SLOW_SPEED


## Runs the motors of the controller in use, from 0 to 1 each.
func vibrate(weak: float, strong: float, seconds: float) -> void:
	if not Settings.get_value(&"vibration") or not InputPrompt.using_pad:
		return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)


func shake(strength: float) -> void:
	shake_requested.emit(strength * float(Settings.get_value(&"camera_shake")))


func quake(strength: float) -> void:
	quake_requested.emit(strength * float(Settings.get_value(&"camera_shake")))


func _process(delta: float) -> void:
	if _stop_left <= 0.0 and _slow_left <= 0.0:
		return
	# The frame time is slowed too, so undo that to measure real seconds.
	var passed := delta / Engine.time_scale
	if _stop_left > 0.0:
		_stop_left -= passed
	else:
		_slow_left -= passed
	Engine.time_scale = STOP_SPEED if _stop_left > 0.0 else (SLOW_SPEED if _slow_left > 0.0 else 1.0)


func _take(id: StringName) -> Node3D:
	if _missing.has(id):
		return null
	if not _scenes.has(id):
		var path := FOLDER + id + ".tscn"
		if not ResourceLoader.exists(path):
			_missing[id] = true
			push_warning("No effect scene for '%s'" % id)
			return null
		_scenes[id] = load(path)
		_pools[id] = []
	var pool := _pools[id]
	for effect: Node3D in pool:
		if not effect.visible:
			effect.visible = true
			return effect
	if pool.size() >= LIMIT_PER_ID:
		# Reuse the oldest one rather than letting effects pile up.
		var oldest: Node3D = pool.pop_front()
		pool.append(oldest)
		return oldest
	var created: Node3D = _scenes[id].instantiate()
	add_child(created)
	created.connect(&"finished", func() -> void: created.visible = false)
	pool.append(created)
	return created
