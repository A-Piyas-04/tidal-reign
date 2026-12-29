class_name PlayerInputController
extends Node
## Turns Input Map actions into movement intent. Movement code reads this node
## and never touches Input, so cutscenes or tests can take over cleanly.

## A jump pressed this many seconds early still counts.
@export var jump_buffer_time: float = 0.12

var move: Vector2 = Vector2.ZERO
var sprint_held: bool = false
var ascend_held: bool = false
var descend_held: bool = false

## Written by the camera, in radians. Negative pitch looks down.
var view_yaw: float = 0.0
var view_pitch: float = 0.0

var _jump_buffer: float = 0.0


func sample(delta: float) -> void:
	move = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	sprint_held = Input.is_action_pressed(&"sprint")
	ascend_held = Input.is_action_pressed(&"jump")
	descend_held = Input.is_action_pressed(&"descend")
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed(&"jump"):
		_jump_buffer = jump_buffer_time


## True once per jump press.
func consume_jump() -> bool:
	if _jump_buffer <= 0.0:
		return false
	_jump_buffer = 0.0
	return true


func clear_jump() -> void:
	_jump_buffer = 0.0


## Move intent on the horizontal plane, relative to the camera. Length 0 to 1.
func planar_direction() -> Vector3:
	return Basis(Vector3.UP, view_yaw) * Vector3(move.x, 0.0, move.y)


## Move intent in full 3D: forward follows the camera pitch, and the
## ascend/descend buttons add straight up/down. Length 0 to 1.
func swim_direction() -> Vector3:
	var view := Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0))
	var direction := view * Vector3(move.x, 0.0, move.y)
	direction.y += float(ascend_held) - float(descend_held)
	return direction.limit_length(1.0)
