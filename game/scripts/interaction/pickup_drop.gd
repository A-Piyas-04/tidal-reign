class_name PickupDrop
extends RefCounted
## Decides what a defeated enemy leaves behind. The more hurt the player is, the
## more likely it is to be health.

const HEALTH: String = "res://scenes/pickups/health_pickup.tscn"
const STAMINA: String = "res://scenes/pickups/stamina_pickup.tscn"


static func maybe(enemy: Enemy) -> void:
	if not is_instance_valid(Game.player):
		return
	var need := 1.0 - Game.player.health.fraction()
	var path := ""
	if randf() < 0.12 + need * 0.75:
		path = HEALTH
	elif randf() < 0.2:
		path = STAMINA
	if path == "" or not ResourceLoader.exists(path):
		return
	var pickup: Node3D = (load(path) as PackedScene).instantiate()
	pickup.position = enemy.get_aim_point()
	enemy.get_tree().current_scene.add_child.call_deferred(pickup)
