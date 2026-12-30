class_name SmokeColumnEffect
extends Node3D
## A tall column of dark smoke leaning with the wind, 40 to 60 m high. The origin
## is at the base. It is already standing when it appears.
##
## set_strength(0-1) thins and thickens it; at 0 the last smoke drifts away.

@export_range(0.0, 1.0) var strength: float = 1.0: set = set_strength
@export var smoke: GPUParticles3D


func _ready() -> void:
	_apply()


func set_strength(value: float) -> void:
	strength = clampf(value, 0.0, 1.0)
	if is_node_ready():
		_apply()


func _apply() -> void:
	smoke.emitting = strength > 0.0
	smoke.amount_ratio = clampf(0.25 + strength * 0.75, 0.0, 1.0)
