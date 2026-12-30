class_name Gate
extends AnimatableBody3D
## Door, sea gate or barrier that slides between closed and open.
## Mission steps call [method open] and [method close].

signal opened

@export var open_offset: Vector3 = Vector3(0.0, 4.0, 0.0)
@export var seconds: float = 2.5
@export var starts_open: bool = false
@export var shake: float = 0.0

var _closed_position: Vector3
var _is_open: bool = false
var _tween: Tween


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_closed_position = position
	if starts_open:
		_is_open = true
		position = _closed_position + basis * open_offset


func open() -> void:
	_move(true)


func close() -> void:
	_move(false)


func _move(to_open: bool) -> void:
	if _is_open == to_open:
		return
	_is_open = to_open
	Audio.play(&"door_open" if to_open else &"door_close", global_position)
	if shake > 0.0:
		Fx.shake(shake)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var goal := _closed_position + (basis * open_offset if to_open else Vector3.ZERO)
	_tween.tween_property(self, "position", goal, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if to_open:
		_tween.tween_callback(opened.emit)
