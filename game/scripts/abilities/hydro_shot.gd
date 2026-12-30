class_name HydroShot
extends Ability
## Fast pressurised projectile. Aimed with the camera; when fired from the hip
## it leans towards the target the player is facing.

const PROJECTILE: PackedScene = preload("res://scenes/abilities/hydro_projectile.tscn")

@export var assist_cone: float = 16.0
@export var hip_fire_cone: float = 38.0


func _on_start() -> void:
	controller.animate(&"hydro_shot")


func _on_release() -> void:
	var origin := controller.hand_position()
	var goal := controller.aim_point(definition.range)
	var direction := controller.aim_direction()
	var cone := 3.0 if controller.is_aiming else hip_fire_cone
	var target := Targeting.find(player, player.get_aim_point(), direction, definition.range, cone)
	if target:
		goal = Targeting.aim_point(target)
	Audio.play(&"hydro_shot_fire", origin)
	var projectile: HydroProjectile = PROJECTILE.instantiate()
	player.get_parent().add_child(projectile)
	projectile.launch(origin, (goal - origin).normalized(), definition, player)
