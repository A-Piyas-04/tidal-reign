class_name PlayerInputController
extends Node
## Turns Input Map actions into intent. Gameplay code reads this node and never
## touches Input, so cutscenes and tests can take over cleanly.

## A press this many seconds early still counts.
@export var buffer_time: float = 0.18

const _BUFFERED: Array[StringName] = [
	&"jump", &"dash", &"attack", &"interact", &"ability_vortex", &"ability_grasp", &"ability_surge",
]

## Turn off to take control away, for example in a cutscene.
var enabled: bool = true:
	set(value):
		enabled = value
		_buffers.clear()

var move: Vector2 = Vector2.ZERO
var sprint_held: bool = false
var ascend_held: bool = false
var descend_held: bool = false
var attack_held: bool = false
var aim_held: bool = false
var shield_held: bool = false
var grasp_held: bool = false

## Written by the camera, in radians. Negative pitch looks down.
var view_yaw: float = 0.0
var view_pitch: float = 0.0

var _buffers: Dictionary[StringName, float] = {}


func sample(delta: float) -> void:
	for action in _BUFFERED:
		_buffers[action] = maxf(_buffers.get(action, 0.0) - delta, 0.0)
		if enabled and Input.is_action_just_pressed(action):
			_buffers[action] = buffer_time
	move = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") if enabled else Vector2.ZERO
	sprint_held = _held(&"sprint")
	ascend_held = _held(&"jump")
	descend_held = _held(&"descend")
	attack_held = _held(&"attack")
	aim_held = _held(&"aim")
	shield_held = _held(&"shield")
	grasp_held = _held(&"ability_grasp")


## True once per press of a buffered action.
func consume(action: StringName) -> bool:
	if _buffers.get(action, 0.0) <= 0.0:
		return false
	_buffers[action] = 0.0
	return true


func consume_jump() -> bool:
	return consume(&"jump")


func clear_jump() -> void:
	_buffers[&"jump"] = 0.0


## Move intent on the horizontal plane, relative to the camera. Length 0 to 1.
func planar_direction() -> Vector3:
	return Basis(Vector3.UP, view_yaw) * Vector3(move.x, 0.0, move.y)


## Move intent in full 3D: forward follows the camera pitch, and the
## ascend/descend buttons add straight up/down. Length 0 to 1.
func swim_direction() -> Vector3:
	var direction := view_basis() * Vector3(move.x, 0.0, move.y)
	direction.y += float(ascend_held) - float(descend_held)
	return direction.limit_length(1.0)


func view_basis() -> Basis:
	return Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0))


func _held(action: StringName) -> bool:
	return enabled and Input.is_action_pressed(action)
