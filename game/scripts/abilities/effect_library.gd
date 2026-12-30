class_name EffectLibrary
extends RefCounted
## Creates the long-lived effects that abilities own and remove themselves.

const FOLDER := "res://scenes/effects/persistent/"


## A new effect, or null if its scene does not exist.
static func create(id: StringName) -> Node3D:
	var path := FOLDER + id + ".tscn"
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as PackedScene).instantiate() as Node3D
