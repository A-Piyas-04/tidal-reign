extends Node
## Builds a level scene. Needs a window: without one, scattered plants cannot be saved.
## python tools/gd.py window res://editor/levels/build.tscn -- --level=island

func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--level="):
			var level := argument.trim_prefix("--level=")
			(load("res://editor/levels/build_%s.gd" % level) as GDScript).new().build()
	get_tree().quit()
