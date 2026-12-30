class_name Vortex
extends Ability
## Places a whirlpool where the player aims. The field does the work.

const FIELD: PackedScene = preload("res://scenes/abilities/vortex_field.tscn")


func _on_start() -> void:
	controller.animate(&"vortex")
	Audio.play(&"vortex_cast", player)


func _on_release() -> void:
	var goal := controller.aim_point(definition.range)
	var offset := goal - player.get_aim_point()
	goal = player.get_aim_point() + offset.limit_length(definition.range)
	var target := Targeting.find(player, player.get_aim_point(), controller.aim_direction(), definition.range, 14.0)
	if target:
		goal = Targeting.aim_point(target)
	var field: VortexField = FIELD.instantiate()
	player.get_parent().add_child(field)
	field.begin(goal, definition, player)
