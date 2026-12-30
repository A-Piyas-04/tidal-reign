extends SceneTree
## Writes the licence texts that must travel with the exported game.
## python tools/gd.py headless --script res://editor/write_licenses.gd -- <file>

func _init() -> void:
	var text := PackedStringArray(["TIDAL REIGN: LICENCES OF THE SOFTWARE AND FONTS IT CONTAINS", "", "=== Godot Engine ===", "", Engine.get_license_text(), ""])
	text.append("=== Third-party parts of Godot Engine ===")
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part["parts"]:
			text.append("")
			text.append(part["name"])
			for owner: String in piece["copyright"]:
				text.append("  (c) " + owner)
			text.append("  Licence: " + piece["license"])
	text.append("")
	text.append("=== Texts of those licences ===")
	var licenses := Engine.get_license_info()
	for id: String in licenses:
		text.append_array(["", "--- %s ---" % id, "", licenses[id]])
	for font in ["Cinzel", "Barlow"]:
		var path := "res://assets/ui/fonts/%s_OFL.txt" % font
		if FileAccess.file_exists(path):
			text.append_array(["", "=== Typeface %s ===" % font, "", FileAccess.get_file_as_string(path)])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string("\n".join(text))
	file.close()
	quit()
