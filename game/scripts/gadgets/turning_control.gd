class_name TurningControl
extends Interactable
## A valve wheel or switch that visibly turns when used.

@export var wheel: Node3D
## The wheel lies on its side in its own space, so it spins about its Y axis.
@export var turn_degrees: Vector3 = Vector3(0.0, 720.0, 0.0)
@export var seconds: float = 1.6


func _ready() -> void:
	super()
	interacted.connect(func(_player: Player) -> void:
		if wheel:
			create_tween().tween_property(wheel, "rotation_degrees", wheel.rotation_degrees + turn_degrees, seconds).set_trans(Tween.TRANS_SINE))


func restore_completed() -> void:
	if wheel:
		wheel.rotation_degrees += turn_degrees
