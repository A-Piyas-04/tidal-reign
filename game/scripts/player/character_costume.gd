@tool
class_name CharacterCostume
extends Resource
## One outfit of a character. All outfits of a character share the skeleton,
## the animations and the way they play; only the body on screen differs.

## Permanent key for save files. Do not change it once saves exist.
@export var id: StringName

## The name shown to the player. Safe to change at any time.
@export var display_name: String

## The body wearing this outfit. Kept as a path, so only the outfit in use is loaded.
@export_file("*.tscn") var scene_path: String
