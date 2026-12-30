extends Node
## Starts the bounds pilot, which tries to leave the Abyss.


func _ready() -> void:
	var pilot: MissionPilot = preload("res://tests/bounds_pilot.gd").new()
	pilot.name = "BoundsPilot"
	get_tree().root.add_child.call_deferred(pilot)
