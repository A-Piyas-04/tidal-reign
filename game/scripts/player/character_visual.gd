class_name CharacterVisual
extends Node3D
## Base for every body the player can wear. The origin is the body centre,
## 0.9 m above the feet, and the body faces -Z. This base version shows the
## model without animating it; subclasses add animation.

signal event(name: StringName)

## A whole-body pose to hold instead of the usual movement: vortex, dive or none.
var stance: StringName = &""


## Called every physics tick with what the body is doing.
func set_motion(_state: MovementState.Id, _velocity: Vector3, _sprinting: bool, _delta: float) -> void:
	pass


## Plays a one-shot action over the current movement.
func play_action(_id: StringName) -> void:
	pass


## A node that follows part of the body: hand_l, hand_r, chest or head.
func get_socket(_name: StringName) -> Node3D:
	return self
