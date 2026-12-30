class_name SurgeEffect
extends Node3D
## The serpent of the Leviathan Surge. Its body follows its head along one winding
## path, as a real snake does, and pours itself out where the head ends.
##
## launch(from, direction), set_travel(metres) every tick, then finish().

signal finished

## Must match serpent.gdshader.
const WINDING := 0.46
const SWING := Vector2(2.1, 1.3)
const LENGTH := 17.0

@export var body: Array[MeshInstance3D] = []
@export var head: Node3D
@export var jaw: Node3D
@export var streams: Array[GPUParticles3D] = []
@export var light: OmniLight3D

var _goal: float = 0.0
var _travel: float = 0.0
var _speed: float = 0.0
var _stop: float = -1.0
var _age: float = 0.0


func _ready() -> void:
	top_level = true


func launch(from: Vector3, direction: Vector3) -> void:
	global_transform = Transform3D(Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.97 else Vector3.RIGHT), from)
	reset_physics_interpolation()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for part in body:
		part.custom_aabb = AABB(Vector3(-4, -4, -90), Vector3(8, 8, 94))
	_show()


func set_travel(metres: float) -> void:
	_speed = (metres - _goal) * Engine.physics_ticks_per_second
	_goal = metres


func finish() -> void:
	_stop = _goal
	head.visible = false
	for stream in streams:
		stream.emitting = false


## Where the middle of the body is after so many metres of the way.
static func path(distance: float) -> Vector3:
	var wide := smoothstep(0.0, 13.0, distance)
	# Over the head of whoever sent it, so that they see it go.
	var arch := 2.3 * smoothstep(0.0, 7.0, distance) * (1.0 - smoothstep(9.0, 30.0, distance))
	return Vector3(sin(distance * WINDING) * SWING.x * wide, cos(distance * WINDING * 0.8) * SWING.y * wide + arch, -distance)


func _process(delta: float) -> void:
	_age += delta
	if _stop < 0.0:
		_travel = minf(_travel + _speed * delta, _goal)
		_travel = lerpf(_travel, _goal, 1.0 - exp(-delta * 12.0))
	else:
		_travel += maxf(_speed, 20.0) * delta
		if _travel > _stop + LENGTH:
			finished.emit()
			set_process(false)
			return
	_show()


func _show() -> void:
	for part in body:
		part.set_instance_shader_parameter(&"travel", _travel)
		part.set_instance_shader_parameter(&"stop_at", _stop if _stop >= 0.0 else 1000.0)
	var here := path(_travel)
	var ahead := path(_travel + 0.6)
	head.transform = Transform3D(Basis.looking_at(ahead - here), here)
	head.scale = Vector3.ONE * smoothstep(-0.05, 0.22, _age)
	jaw.rotation.x = -(0.42 + 0.16 * sin(_age * 9.0)) * smoothstep(0.0, 0.3, _age)
	light.light_energy = 2.5 * (smoothstep(0.0, 0.2, _age) if _stop < 0.0 else 1.0 - smoothstep(_stop, _stop + LENGTH * 0.6, _travel))
