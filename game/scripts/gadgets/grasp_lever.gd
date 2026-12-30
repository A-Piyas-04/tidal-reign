class_name GraspLever
extends Node3D
## A lever out of reach that only Water Grasp can pull. SIGNAL mission target.

signal completed

@export var arm: Node3D
@export var pulled_angle: float = 80.0
@export var lamp: MeshInstance3D
@export var enabled: bool = true

var _is_pulled: bool = false


func _ready() -> void:
	if enabled:
		enable()


func enable() -> void:
	enabled = true
	if not _is_pulled:
		add_to_group(&"graspable")


func get_aim_point() -> Vector3:
	return arm.global_position if arm else global_position


## Reacts once, so the grasp does not hold on.
func begin_grasp() -> bool:
	if _is_pulled:
		return false
	_set_pulled()
	Audio.play(&"lever_pull", global_position)
	create_tween().tween_property(arm, "rotation:x", deg_to_rad(pulled_angle), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	completed.emit()
	return false


func restore_completed() -> void:
	_set_pulled()
	arm.rotation.x = deg_to_rad(pulled_angle)


func _set_pulled() -> void:
	_is_pulled = true
	remove_from_group(&"graspable")
	if lamp and lamp.material_override is StandardMaterial3D:
		var lit := lamp.material_override.duplicate() as StandardMaterial3D
		lit.albedo_color = Color(0.3, 1.0, 0.75)
		lit.emission = lit.albedo_color
		lamp.material_override = lit
