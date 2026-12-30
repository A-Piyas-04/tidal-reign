class_name SovereignHurtbox
extends AnimatableBody3D
## One part of the Sovereign that can be hit. Passes hits on, scaled.

@export var sovereign: Sovereign
@export var multiplier: float = 1.0
@export var is_crown: bool = false


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 0b100
	collision_mask = 0
	if is_crown:
		add_to_group(&"targets")
		add_to_group(&"armored")


func get_aim_point() -> Vector3:
	return global_position


func receive_hit(hit: HitInfo) -> bool:
	return sovereign.take_hit(hit, multiplier, is_crown)
