class_name EffectSlot
extends Node3D
## Fills itself with one effect from the library when it enters the scene.

@export var effect: StringName


func _ready() -> void:
	var created := EffectLibrary.create(effect)
	if created:
		add_child(created)
