class_name CurrentZone
extends Area3D
## Moving water that carries the player. Flows along this node's -Z.

@export var strength: float = 9.0
@export var enabled: bool = true


func _ready() -> void:
	collision_layer = 0b100000
	collision_mask = 0b10


func enable() -> void:
	enabled = true


func disable() -> void:
	enabled = false


func _physics_process(delta: float) -> void:
	if enabled and is_instance_valid(Game.player) and overlaps_body(Game.player) and Game.player.is_in_water():
		Game.player.velocity += -global_basis.z * strength * delta
