extends Node
## Starts the boss pilot, which fights the Sovereign.


func _ready() -> void:
	var pilot := BossPilot.new()
	pilot.name = "BossPilot"
	get_tree().root.add_child.call_deferred(pilot)
