class_name ShieldEffect
extends Node3D
## The hydro shield bubble. Its origin is the middle of the body it protects.
##
## set_strength(0-1): full is calm and clear, low tears open and turns warm.
## flash(from): a hit ripples over the shell. from is an optional point in the
## world where it was struck; without it the ripple starts in front.

@export var rise_time: float = 0.16
@export var hit_time: float = 0.45
@export var shell: MeshInstance3D
## Water that races round the shell.
@export var bands: Array[MeshInstance3D] = []
@export var light: OmniLight3D

var _strength: float = 1.0
var _rise: float = 0.0
var _hit: float = 0.0


func _ready() -> void:
	_apply()


func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)


func flash(from: Vector3 = Vector3.INF) -> void:
	_hit = 1.0
	var towards := Vector3.FORWARD
	if from.is_finite():
		towards = shell.to_local(from).normalized()
	elif get_parent().has_method(&"facing_direction"):
		var facing: Vector3 = get_parent().call(&"facing_direction")
		towards = facing.normalized()
	shell.set_instance_shader_parameter(&"hit_point", towards)


func _process(delta: float) -> void:
	_rise = minf(_rise + delta / rise_time, 1.0)
	_hit = maxf(_hit - delta / hit_time, 0.0)
	for i in bands.size():
		# A hit drives them faster; every other one runs against the rest.
		bands[i].rotate_object_local(Vector3.UP, delta * (3.4 + 0.7 * i + _hit * 9.0) * (-1.0 if i % 2 else 1.0))
	_apply()


func _apply() -> void:
	shell.set_instance_shader_parameter(&"rise", _rise)
	shell.set_instance_shader_parameter(&"hit", _hit)
	shell.set_instance_shader_parameter(&"strength", _strength)
	for band in bands:
		band.set_instance_shader_parameter(&"amount", _rise * (0.55 + 0.45 * _strength))
	light.light_energy = 0.5 * _rise + _hit * 3.0
