extends Node
## Player preferences, saved apart from game progress. Autoload: Settings.

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS: Dictionary[StringName, Variant] = {
	&"volume_master": 0.9,
	&"volume_music": 0.7,
	&"volume_sfx": 0.9,
	&"volume_ambience": 0.8,
	&"volume_voice": 1.0,
	&"look_sensitivity": 1.0,
	&"invert_y": false,
	&"camera_shake": 1.0,
	&"hit_stop": true,
	&"subtitles_large": false,
	&"fullscreen": true,
	&"vsync": true,
	&"quality": 1,
}

var _values: Dictionary[StringName, Variant] = {}


func _ready() -> void:
	_values = DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for key in DEFAULTS:
			var stored: Variant = file.get_value("settings", key, DEFAULTS[key])
			if typeof(stored) == typeof(DEFAULTS[key]):
				_values[key] = stored
		_load_bindings(file)


func get_value(key: StringName) -> Variant:
	return _values[key]


func set_value(key: StringName, value: Variant) -> void:
	if _values.get(key) == value:
		return
	_values[key] = value
	changed.emit()


func reset() -> void:
	_values = DEFAULTS.duplicate()
	InputMap.load_from_project_settings()
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	for key in _values:
		file.set_value("settings", key, _values[key])
	for action in rebindable_actions():
		file.set_value("bindings", action, InputMap.action_get_events(action))
	file.save(PATH)


func rebindable_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	for action in InputMap.get_actions():
		if ProjectSettings.has_setting("input/" + action) and not action.begins_with("ui_"):
			actions.append(action)
	return actions


## Replaces the keyboard or mouse binding of an action, or its controller one.
func rebind(action: StringName, event: InputEvent) -> void:
	var is_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	for existing in InputMap.action_get_events(action):
		if (existing is InputEventJoypadButton or existing is InputEventJoypadMotion) == is_pad:
			InputMap.action_erase_event(action, existing)
	InputMap.action_add_event(action, event)
	changed.emit()


func _load_bindings(file: ConfigFile) -> void:
	if not file.has_section("bindings"):
		return
	for action in rebindable_actions():
		var events: Variant = file.get_value("bindings", action, null)
		if events is Array and not (events as Array).is_empty():
			InputMap.action_erase_events(action)
			for event: Variant in events:
				if event is InputEvent:
					InputMap.action_add_event(action, event)
