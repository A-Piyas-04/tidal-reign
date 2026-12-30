extends Node
## Plays missions from start to finish through the same actions a player has:
##
## python tools/gd.py headless --fixed-fps 60 res://tests/mission_run.tscn -- --level=island
##   --from=<checkpoint>  start there      --until=<step id>  stop after this step
##   --levels=3           play on through this many levels
##   --mortal             do not heal the hero (shows how hard fights are)
##   --shots=<folder>     save a picture at every step (windowed runs only)

func _ready() -> void:
	var pilot := MissionPilot.new()
	pilot.name = "MissionPilot"
	get_tree().root.add_child.call_deferred(pilot)
