class_name TestLevel
extends Node3D
## Movement test arena: respawns the player on request or after falling out.

@export var player: Player
@export var spawn_point: Marker3D
@export var fall_limit: float = -40.0


func _ready() -> void:
	respawn()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"respawn") or player.global_position.y < fall_limit:
		respawn()


func respawn() -> void:
	player.teleport(spawn_point.global_position)
