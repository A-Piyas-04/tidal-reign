class_name MissionZone
extends Area3D
## A place the player has to reach. Give it a CollisionShape3D child.

signal entered


func _ready() -> void:
	collision_layer = 0b100000
	collision_mask = 0b10
	body_entered.connect(func(body: Node3D) -> void:
		if body is Player:
			entered.emit())


func is_occupied() -> bool:
	return overlaps_body(Game.player) if is_instance_valid(Game.player) else false
