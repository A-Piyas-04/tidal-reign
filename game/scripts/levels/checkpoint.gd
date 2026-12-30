class_name Checkpoint
extends Marker3D
## A place to restart from. Mission steps activate it; its -Z is the view direction.

@export var id: StringName
@export var order: int = 0


func _enter_tree() -> void:
	add_to_group(&"checkpoint")
