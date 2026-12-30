class_name Interactable
extends Node3D
## Anything the player can use by pressing the interact button nearby.

signal interacted(player: Player)

@export var prompt: String = "Use"
@export var reach: float = 2.6
@export var single_use: bool = true
@export var enabled: bool = true
@export var sound: StringName = &""
## Disappears when used: something picked up.
@export var taken: Node3D


func _ready() -> void:
	add_to_group(&"interactable")


func use(player: Player) -> void:
	if not enabled:
		return
	if single_use:
		enabled = false
	if sound != &"":
		Audio.play(sound, global_position)
	if player.presentation.visual:
		player.presentation.visual.play_action(&"interact")
	if taken:
		taken.hide()
	interacted.emit(player)


func restore_completed() -> void:
	if taken:
		taken.hide()
