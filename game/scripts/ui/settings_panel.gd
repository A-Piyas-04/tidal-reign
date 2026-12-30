class_name SettingsPanel
extends PanelContainer
## Settings shared by the main menu and the pause menu. Changes apply at once
## and are saved when the panel closes.

signal closed

const ACTION_GROUPS: Dictionary[String, Dictionary] = {
	"Moving": {
		&"move_forward": "Move forward", &"move_back": "Move back", &"move_left": "Move left", &"move_right": "Move right",
		&"jump": "Jump / swim up / launch", &"descend": "Dive / swim down", &"sprint": "Sprint / surf",
		&"dash": "Dodge (with a direction)",
	},
	"Fighting": {
		&"attack": "Attack / fire", &"aim": "Aim", &"shield": "Hydro Shield", &"ability_vortex": "Vortex",
		&"ability_grasp": "Water Grasp", &"ability_surge": "Leviathan Surge",
	},
	"Other": {&"interact": "Interact"},
}
## Actions that work with a single press. The others are held down, which a
## mouse wheel cannot do.
const PRESSED_ONCE: Array[StringName] = [&"dash", &"attack", &"interact", &"ability_vortex", &"ability_surge"]
const CONTROLS_TAB := 3

var _tabs: TabContainer
var _waiting_action: StringName = &""
var _waiting_pad: bool = false
var _bindings: Array[Array] = []
var _note: Label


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


func open_controls() -> void:
	_tabs.current_tab = CONTROLS_TAB
	open()


func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or event.is_echo():
		return
	if event is InputEventMouseMotion or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) < 0.6):
		return
	# Swallow releases too, so the click that opened this does nothing more.
	get_viewport().set_input_as_handled()
	if not event.is_pressed() and not event is InputEventJoypadMotion:
		return
	if event.is_action(&"pause") or not is_visible_in_tree():
		_finish_waiting("Nothing changed.")
		return
	var chosen := _as_binding(event)
	if chosen == null:
		return
	if chosen is InputEventMouseButton and (chosen as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not _waiting_action in PRESSED_ONCE:
		_note.text = "This one is held down, so the wheel cannot do it. Press another button."
		return
	var action := _waiting_action
	var swapped := Settings.rebind(action, chosen)
	Settings.save()
	Audio.play(&"ui_confirm")
	var button_name := InputPrompt.describe(chosen)
	if swapped == &"":
		_finish_waiting("%s is now on %s." % [_action_name(action), button_name])
	else:
		_finish_waiting("%s is now on %s. %s moved to %s." % [
			_action_name(action), button_name, _action_name(swapped), InputPrompt.label(swapped, _waiting_pad),
		])


## What an event binds to, or null if it is for the other device or a stick.
func _as_binding(event: InputEvent) -> InputEvent:
	if Settings.is_pad_event(event) != _waiting_pad:
		return null
	if event is InputEventJoypadMotion:
		var axis := (event as InputEventJoypadMotion).axis
		if axis != JOY_AXIS_TRIGGER_LEFT and axis != JOY_AXIS_TRIGGER_RIGHT:
			return null
		var pull := InputEventJoypadMotion.new()
		pull.axis = axis
		pull.axis_value = 1.0
		pull.device = -1
		return pull
	var plain: InputEvent
	if event is InputEventKey:
		var key := InputEventKey.new()
		key.physical_keycode = (event as InputEventKey).physical_keycode
		if key.physical_keycode == KEY_NONE:
			key.physical_keycode = (event as InputEventKey).keycode
		plain = key
	elif event is InputEventMouseButton:
		var click := InputEventMouseButton.new()
		click.button_index = (event as InputEventMouseButton).button_index
		plain = click
	elif event is InputEventJoypadButton:
		var press := InputEventJoypadButton.new()
		press.button_index = (event as InputEventJoypadButton).button_index
		plain = press
	if plain:
		plain.device = -1
	return plain


func _finish_waiting(note: String) -> void:
	_waiting_action = &""
	_note.text = note
	_refresh_bindings()


func _build_pages() -> void:
	var audio := _page("Audio")
	_slider(audio, "Master volume", &"volume_master", 0.0, 1.0)
	_slider(audio, "Music", &"volume_music", 0.0, 1.0)
	_slider(audio, "Effects", &"volume_sfx", 0.0, 1.0)
	_slider(audio, "Ambience", &"volume_ambience", 0.0, 1.0)
	_slider(audio, "Voice", &"volume_voice", 0.0, 1.0)
	var play := _page("Gameplay")
	_choice(play, "Difficulty", &"difficulty", ["Easy", "Normal", "Hard"])
	_slider(play, "Look sensitivity", &"look_sensitivity", 0.2, 3.0)
	_toggle(play, "Invert vertical look", &"invert_y")
	_slider(play, "Camera shake", &"camera_shake", 0.0, 1.0)
	_toggle(play, "Impact freeze", &"hit_stop")
	_toggle(play, "Controller vibration", &"vibration")
	_toggle(play, "Large subtitles", &"subtitles_large")
	var display := _page("Display")
	_toggle(display, "Fullscreen", &"fullscreen")
	_toggle(display, "Vertical sync", &"vsync")
	_choice(display, "Quality", &"quality", ["Low", "Medium", "High"])
	_toggle(display, "Adaptive resolution", &"adaptive")
	_build_controls(_page("Controls"))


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
	control.custom_minimum_size = control.custom_minimum_size.max(Vector2(400, 40))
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


func _build_controls(page: VBoxContainer) -> void:
	_bindings.clear()
	_note = Label.new()
	_note.text = "Choose an entry, then press the button you want. Esc cancels."
	_note.theme_type_variation = &"SmallLabel"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_note)
	for group in ACTION_GROUPS:
		var heading := Label.new()
		heading.text = group
		heading.theme_type_variation = &"SubheadingLabel"
		page.add_child(heading)
		if group == "Moving":
			var titles := HBoxContainer.new()
			titles.add_child(_cell("Keyboard and mouse"))
			titles.add_child(_cell("Controller"))
			_row(page, "", titles)
		for action: StringName in ACTION_GROUPS[group]:
			var pair := HBoxContainer.new()
			pair.add_child(_binding(action, false))
			pair.add_child(_binding(action, true))
			_row(page, ACTION_GROUPS[group][action], pair)
	var reset := MenuButtons.add(page, "Reset controls", func() -> void:
		Settings.reset_controls()
		Settings.save()
		_finish_waiting("The controls are back to how they were at first."))
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_refresh_bindings()


func _cell(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 196
	return label


func _binding(action: StringName, pad: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(196, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	MenuButtons.wire(button)
	button.pressed.connect(func() -> void:
		_refresh_bindings()
		_waiting_action = action
		_waiting_pad = pad
		button.text = "Press…"
		_note.text = "%s: press %s. Esc cancels." % [
			_action_name(action), "a controller button" if pad else "a key or a mouse button",
		])
	_bindings.append([button, action, pad])
	return button


func _refresh_bindings() -> void:
	for entry in _bindings:
		(entry[0] as Button).text = InputPrompt.label(entry[1], entry[2])


func _action_name(action: StringName) -> String:
	for group in ACTION_GROUPS:
		if ACTION_GROUPS[group].has(action):
			return ACTION_GROUPS[group][action]
	return String(action).capitalize()


func _restore() -> void:
	Settings.reset()
	var tab := _tabs.current_tab
	for page in _tabs.get_children():
		_tabs.remove_child(page)
		page.queue_free()
	_build_pages()
	_tabs.current_tab = tab


func _close() -> void:
	_waiting_action = &""
	Settings.save()
	hide()
	closed.emit()
