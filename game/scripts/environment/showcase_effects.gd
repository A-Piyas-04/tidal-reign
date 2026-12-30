class_name ShowcaseEffects
extends Node3D
## Plays effects in rows for screenshots. Call play(ids) and look at the result.

@export var spacing: float = 5.0


func play(ids: Array, height: float = 0.0) -> void:
	for child in get_children():
		child.queue_free()
	for i in ids.size():
		var scene: PackedScene = load("res://scenes/effects/%s.tscn" % ids[i])
		var effect := scene.instantiate() as Node3D
		add_child(effect)
		effect.position = Vector3((i - (ids.size() - 1) * 0.5) * spacing, height, 0)
		effect.call(&"restart")
