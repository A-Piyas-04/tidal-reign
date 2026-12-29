@tool
class_name CharacterProfile
extends Resource
## Who a character is, kept apart from how they play.
##
## To rename a character, change [member display_name] in its .tres file under
## res://resources/characters/. Nothing else stores the name.

## Permanent key for code and save files. Do not change it once saves exist.
@export var id: StringName

## The name shown to the player. Safe to change at any time.
@export var display_name: String:
	set(value):
		display_name = value
		emit_changed()

## The body shown in game. It never affects collision, movement or stats.
@export var visual_scene: PackedScene
