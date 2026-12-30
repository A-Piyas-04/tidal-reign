class_name AbilityShrine
extends Interactable
## Gives the player an ability when touched.

@export var ability: StringName
@export var glow: Node3D


func _ready() -> void:
	super()
	interacted.connect(func(player: Player) -> void:
		Fx.spawn(&"unlock_burst", player.get_aim_point(), Vector3.UP, 1.5)
		Audio.play(&"ability_unlock")
		Game.unlock(ability)
		_spend())


func restore_completed() -> void:
	Game.unlock(ability)
	_spend()


func _spend() -> void:
	if glow:
		create_tween().tween_property(glow, "scale", Vector3.ONE * 0.01, 1.2).set_trans(Tween.TRANS_SINE)
