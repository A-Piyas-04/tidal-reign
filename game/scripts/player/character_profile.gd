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

## Outfits to choose from. The first is worn unless the player picks another.
## Leave empty for a character with only one look.
@export var costumes: Array[CharacterCostume] = []


## The outfit with this key, or the first one, or null if there are none.
func costume(key: StringName) -> CharacterCostume:
	for outfit in costumes:
		if outfit.id == key:
			return outfit
	return costumes[0] if not costumes.is_empty() else null


## The body to show when this outfit is worn.
func look(key: StringName) -> PackedScene:
	var outfit := costume(key)
	if outfit and ResourceLoader.exists(outfit.scene_path):
		return load(outfit.scene_path)
	return visual_scene
