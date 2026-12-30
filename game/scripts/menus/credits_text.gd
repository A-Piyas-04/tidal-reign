class_name CreditsText
extends RefCounted
## Credits shown in the menu and after the ending.


static func build() -> String:
	return "\n".join([
		"[font_size=40]Tidal Reign[/font_size]".replace("Tidal Reign", str(ProjectSettings.get_setting("application/config/name"))),
		"",
		"[color=#7fe3ff]Cast[/color]",
		"%s, %s" % [Game.display_name(&"protagonist_female"), Game.display_name(&"protagonist_male")],
		"%s, %s, %s" % [Game.display_name(&"mentor"), Game.display_name(&"director"), Game.display_name(&"sovereign")],
		"",
		"[color=#7fe3ff]Built with[/color]",
		"Godot Engine, Blender",
		"",
		"[color=#7fe3ff]Human base meshes[/color]",
		"MakeHuman Community (CC0)",
		"",
		"[color=#7fe3ff]Animation[/color]",
		"Quaternius, Universal Animation Library 1 and 2 (CC0)",
		"",
		"[color=#7fe3ff]Scanned rocks, props and materials[/color]",
		"Poly Haven and its artists (CC0)",
		"",
		"[color=#7fe3ff]Instruments in the music[/color]",
		"VSCO 2 Community Edition by Versilian Studios (CC0)",
		"",
		"[color=#7fe3ff]Voices and sound effects[/color]",
		"Generated with ElevenLabs",
		"",
		"[color=#7fe3ff]Typefaces[/color]",
		"Cinzel and Barlow (SIL Open Font License)",
	])
