class_name TankShadow
extends Node3D
## A huge shape that circles slowly in the dark behind the laboratory glass.

@export var radius: float = 5.5
@export var seconds_per_turn: float = 46.0

var _angle: float = 0.0


func _process(delta: float) -> void:
	_angle = fposmod(_angle + delta * TAU / seconds_per_turn, TAU)
	position = Vector3(cos(_angle) * radius, 1.8 + sin(_angle * 2.0) * 0.9, sin(_angle) * radius)
	rotation = Vector3(0.0, -_angle - PI, sin(_angle * 2.0) * 0.08)
