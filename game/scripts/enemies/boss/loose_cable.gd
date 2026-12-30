class_name LooseCable
extends Node3D
## A torn Crown cable in phase two. Pulling it with Water Grasp, or catching it
## in a Vortex, shorts out the Crown.

signal pulled

@export var glow: Node3D

var is_loose: bool = false


func _ready() -> void:
	set_loose(false)


func set_loose(on: bool) -> void:
	is_loose = on
	if glow:
		glow.visible = on
	if on:
		add_to_group(&"graspable")
	elif is_in_group(&"graspable"):
		remove_from_group(&"graspable")


func get_aim_point() -> Vector3:
	return global_position


## Reacts once, so the grasp does not hold on.
func begin_grasp() -> bool:
	pull()
	return false


func pull() -> void:
	if is_loose:
		set_loose(false)
		pulled.emit()
