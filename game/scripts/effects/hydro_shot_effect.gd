class_name HydroShotEffect
extends Node3D
## The flying bolt of pressurised water. Put it on a node whose front (-Z) is the
## direction of travel. It needs no calls: it grows out of the hand by itself.
##
## set_charge(0-1) makes a bigger, brighter bolt. Free it when it lands.

@export var grow_time: float = 0.05
@export var body: Node3D
@export var light: OmniLight3D

var _age: float = 0.0
var _charge: float = 0.0
var _energy: float = 0.0


func _ready() -> void:
	_energy = light.light_energy
	_apply()


func set_charge(value: float) -> void:
	_charge = clampf(value, 0.0, 1.0)
	_apply()


func _process(delta: float) -> void:
	_age += delta
	body.rotate_object_local(Vector3.BACK, delta * 14.0)
	if _age <= grow_time + delta:
		_apply()


func _apply() -> void:
	var grown := clampf(_age / grow_time, 0.15, 1.0)
	body.scale = Vector3.ONE * grown * (1.0 + _charge * 0.7)
	light.light_energy = _energy * grown * (1.0 + _charge)
