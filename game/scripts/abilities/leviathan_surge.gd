class_name LeviathanSurge
extends Ability
## The strongest strike: a serpent of water that runs along the aim and through
## everything on its way. Works in the air as well as under water.

## It bends towards an enemy this close to the aim, in degrees.
@export var assist_cone: float = 7.0

var _aim: Vector3 = Vector3.FORWARD


func _on_start() -> void:
	controller.animate(&"surge_cast")
	Audio.play(&"surge_cast", player)
	Fx.spawn(&"surge_gather", _mouth())
	Fx.vibrate(0.5, 0.15, definition.startup)


func _on_release() -> void:
	var from := _mouth()
	_aim = (controller.aim_point(definition.range) - from).normalized()
	var target := Targeting.find(player, from, _aim, definition.range, assist_cone)
	if target:
		_aim = (Targeting.aim_point(target) - from).normalized()
	var wave := SurgeWave.new()
	player.get_parent().add_child(wave)
	wave.launch(from, _aim, player, definition)
	Audio.play(&"surge_roar", wave)
	Fx.shake(0.55)
	Fx.vibrate(1.0, 1.0, 0.35)
	# The push that sends it off also moves the caster.
	if player.is_submerged():
		player.velocity -= _aim * 5.0


func _mouth() -> Vector3:
	return player.get_aim_point() + controller.aim_direction() * 1.8
