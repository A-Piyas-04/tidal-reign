class_name SettingsPanel
extends PanelContainer
## Settings shared by the main menu and the pause menu. Changes apply at once
## and are saved when the panel closes.

signal closed

const ACTION_NAMES: Dictionary[StringName, String] = {
	&"move_forward": "Move forward", &"move_back": "Move back", &"move_left": "Move left", &"move_right": "Move right",
	&"jump": "Jump / swim up / launch", &"descend": "Dive / swim down", &"sprint": "Sprint / surf", &"dash": "Dash",
	&"attack": "Attack", &"aim": "Aim", &"shield": "Hydro Shield", &"ability_vortex": "Vortex",
	&"ability_grasp": "Water Grasp", &"interact": "Interact",
}

var _tabs: TabContainer
var _waiting_action: StringName = &""
var _waiting_button: Button


func _ready() -> void:
	custom_minimum_size = Vector2(980, 720)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 20)
	add_child(column)
	var heading := Label.new()
	heading.text = "Settings"
	heading.theme_type_variation = &"HeadingLabel"
	column.add_child(heading)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tabs)
	_build_pages()
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 16)
	column.add_child(footer)
	MenuButtons.add(footer, "Back", _close).custom_minimum_size.x = 200
	MenuButtons.add(footer, "Restore defaults", _restore).custom_minimum_size.x = 260


func open() -> void:
	show()
	_tabs.get_tab_bar().grab_focus()


func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if not event.is_action(&"pause") and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		event.device = -1
		Settings.rebind(_waiting_action, event)
	_waiting_button.text = _binding_text(_waiting_action)
	_waiting_action = &""


func _build_pages() -> void:
	var audio := _page("Audio")
	_slider(audio, "Master volume", &"volume_master", 0.0, 1.0)
	_slider(audio, "Music", &"volume_music", 0.0, 1.0)
	_slider(audio, "Effects", &"volume_sfx", 0.0, 1.0)
	_slider(audio, "Ambience", &"volume_ambience", 0.0, 1.0)
	_slider(audio, "Voice", &"volume_voice", 0.0, 1.0)
	var play := _page("Camera and comfort")
	_slider(play, "Look sensitivity", &"look_sensitivity", 0.2, 3.0)
	_toggle(play, "Invert vertical look", &"invert_y")
	_slider(play, "Camera shake", &"camera_shake", 0.0, 1.0)
	_toggle(play, "Impact freeze", &"hit_stop")
	_toggle(play, "Large subtitles", &"subtitles_large")
	var display := _page("Display")
	_toggle(display, "Fullscreen", &"fullscreen")
	_toggle(display, "Vertical sync", &"vsync")
	_choice(display, "Quality", &"quality", ["Low", "Medium", "High"])
	var controls := _page("Controls")
	for action in ACTION_NAMES:
		_binding(controls, action)


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	scroll.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 14)
	margin.add_child(rows)
	return rows


func _row(page: VBoxContainer, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.custom_minimum_size = Vector2(400, 40)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	page.add_child(row)


func _slider(page: VBoxContainer, text: String, key: StringName, low: float, high: float) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = Settings.get_value(key)
	slider.value_changed.connect(func(value: float) -> void: Settings.set_value(key, value))
	_row(page, text, slider)


func _toggle(page: VBoxContainer, text: String, key: StringName) -> void:
	var toggle := CheckButton.new()
	toggle.button_pressed = Settings.get_value(key)
	toggle.text = "On" if toggle.button_pressed else "Off"
	toggle.toggled.connect(func(on: bool) -> void:
		toggle.text = "On" if on else "Off"
		Audio.play(&"ui_confirm")
		Settings.set_value(key, on))
	_row(page, text, toggle)


func _choice(page: VBoxContainer, text: String, key: StringName, options: Array[String]) -> void:
	var menu := OptionButton.new()
	for option in options:
		menu.add_item(option)
	menu.selected = Settings.get_value(key)
	menu.item_selected.connect(func(index: int) -> void: Settings.set_value(key, index))
	_row(page, text, menu)


func _binding(page: VBoxContainer, action: StringName) -> void:
	var button := Button.new()
	button.text = _binding_text(action)
	MenuButtons.wire(button)
	button.pressed.connect(func() -> void:
		_waiting_action = action
		_waiting_button = button
		button.text = "Press a button")
	_row(page, ACTION_NAMES[action], button)


func _binding_text(action: StringName) -> String:
	return "%s   /   %s" % [InputPrompt.label(action, false), InputPrompt.label(action, true)]


func _restore() -> void:
	Settings.reset()
	for page in _tabs.get_children():
		_tabs.remove_child(page)
		page.queue_free()
	_build_pages()


func _close() -> void:
	Settings.save()
	hide()
	closed.emit()
