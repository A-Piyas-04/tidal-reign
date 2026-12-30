class_name RisingWater
extends Node
## Raises or lowers a flooded room's water. SIGNAL mission target.

signal completed

@export var water: WaterRegion
@export var target_height: float = 0.0
@export var seconds: float = 20.0
@export var sound: StringName = &"alarm_loop"

var _loop: int = 0


func begin() -> void:
	if sound != &"":
		_loop = Audio.start_loop(sound)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(_set_height, water.global_position.y, target_height, seconds)
	tween.tween_callback(_finish)


func restore_completed() -> void:
	_set_height(target_height)


func _set_height(height: float) -> void:
	# The bottom stays where it is; only the surface moves.
	water.depth += height - water.global_position.y
	water.global_position.y = height


func _finish() -> void:
	Audio.stop_loop(_loop, 2.0)
	completed.emit()


func _exit_tree() -> void:
	Audio.stop_loop(_loop)
