extends Node
## Pooled one-shot effects, hit-stop and camera shake. Autoload: Fx.
##
## An effect is a scene at res://scenes/effects/<id>.tscn whose root has a
## restart() method and a "finished" signal.

signal shake_requested(strength: float)

const FOLDER := "res://scenes/effects/"
const LIMIT_PER_ID := 12
const STOP_SPEED := 0.05

var _pools: Dictionary[StringName, Array] = {}
var _scenes: Dictionary[StringName, PackedScene] = {}
var _missing: Dictionary[StringName, bool] = {}
var _stop_left: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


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


func shake(strength: float) -> void:
	shake_requested.emit(strength * float(Settings.get_value(&"camera_shake")))


func _process(delta: float) -> void:
	if _stop_left <= 0.0:
		return
	# The frame time is slowed too, so undo that to measure real seconds.
	_stop_left -= delta / Engine.time_scale
	if _stop_left <= 0.0:
		Engine.time_scale = 1.0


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
