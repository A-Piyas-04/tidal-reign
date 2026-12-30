class_name BossHurtbox
extends AnimatableBody3D
## One part of a boss that can be hit. Passes hits on, scaled.

@export var boss: Boss
@export var multiplier: float = 1.0
## Weak points can be aimed at and make the boss cry out.
@export var is_weak_point: bool = false


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 0b100
	collision_mask = 0
	if is_weak_point:
		add_to_group(&"targets")
		add_to_group(&"armored")


func get_aim_point() -> Vector3:
	return global_position


func receive_hit(hit: HitInfo) -> bool:
	return boss.take_hit(hit, multiplier, is_weak_point)
