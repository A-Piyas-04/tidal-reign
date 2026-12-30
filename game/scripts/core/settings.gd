extends Node
## Player preferences, saved apart from game progress. Autoload: Settings.

signal changed

const SaveFiles := preload("res://scripts/save/save_system.gd")

const DEFAULTS: Dictionary[StringName, Variant] = {
	&"volume_master": 0.9,
	&"volume_music": 0.7,
	&"volume_sfx": 0.9,
	&"volume_ambience": 0.8,
	&"volume_voice": 1.0,
	&"difficulty": 1,
	&"look_sensitivity": 1.0,
	&"invert_y": false,
	&"camera_shake": 1.0,
	&"hit_stop": true,
	&"vibration": true,
	&"subtitles_large": false,
	&"fullscreen": true,
	&"vsync": true,
	&"quality": 1,
	&"adaptive": true,
}

## Damage the player takes on Easy, Normal and Hard.
const DAMAGE_TAKEN: Array[float] = [0.5, 1.0, 1.4]

## Test runs use a file of their own, so they never touch the player's choices.
var path: String = "user://%s.cfg" % SaveFiles.test_name("settings") if SaveFiles.is_test_run() else "user://settings.cfg"

var _values: Dictionary[StringName, Variant] = {}


func _ready() -> void:
	_values = DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for key in DEFAULTS:
			var stored: Variant = file.get_value("settings", key, DEFAULTS[key])
			if typeof(stored) == typeof(DEFAULTS[key]):
				_values[key] = stored
		_load_bindings(file)


func get_value(key: StringName) -> Variant:
	return _values[key]


func damage_taken() -> float:
	return DAMAGE_TAKEN[clampi(get_value(&"difficulty"), 0, 2)]


func set_value(key: StringName, value: Variant) -> void:
	if _values.get(key) == value:
		return
	_values[key] = value
	changed.emit()


## Restores everything except the controls.
func reset() -> void:
	_values = DEFAULTS.duplicate()
	changed.emit()


func reset_controls() -> void:
	InputMap.load_from_project_settings()
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	for key in _values:
		file.set_value("settings", key, _values[key])
	for action in rebindable_actions():
		file.set_value("bindings", action, InputMap.action_get_events(action))
	file.save(path)


func rebindable_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	for action in InputMap.get_actions():
		if ProjectSettings.has_setting("input/" + action) and not action.begins_with("ui_"):
			actions.append(action)
	return actions


## Replaces the keyboard or mouse binding of an action, or its controller one.
## If another action already uses that button, the two trade places, so no button
## ever does two things. Returns that other action, or an empty name.
func rebind(action: StringName, event: InputEvent) -> StringName:
	var pad := is_pad_event(event)
	var replaced: Array[InputEvent] = []
	for existing in InputMap.action_get_events(action):
		if is_pad_event(existing) == pad:
			replaced.append(existing)
	for existing in replaced:
		if existing.is_match(event):
			return &""
	var swapped := &""
	for other in rebindable_actions():
		if other == action:
			continue
		for existing in InputMap.action_get_events(other):
			if is_pad_event(existing) != pad or not existing.is_match(event):
				continue
			InputMap.action_erase_event(other, existing)
			if not replaced.is_empty():
				InputMap.action_add_event(other, replaced[0])
			swapped = other
	for existing in replaced:
		InputMap.action_erase_event(action, existing)
	InputMap.action_add_event(action, event)
	changed.emit()
	return swapped


static func is_pad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


func _load_bindings(file: ConfigFile) -> void:
	if not file.has_section("bindings"):
		return
	for action in rebindable_actions():
		# An action that is newer than the file keeps its default.
		if not file.has_section_key("bindings", action):
			continue
		var events: Variant = file.get_value("bindings", action)
		if events is Array and not (events as Array).is_empty():
			InputMap.action_erase_events(action)
			for event: Variant in events:
				if event is InputEvent:
					InputMap.action_add_event(action, event)
