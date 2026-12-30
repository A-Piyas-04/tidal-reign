class_name MainMenu
extends Node3D
## Title screen over a live ocean, with protagonist selection.

@onready var _title: Control = %Title
@onready var _buttons: VBoxContainer = %Buttons
@onready var _selection: Control = %Selection
@onready var _names: HBoxContainer = %Names
@onready var _settings: SettingsPanel = %Settings
@onready var _credits: Control = %Credits
@onready var _credits_text: RichTextLabel = %CreditsText
@onready var _fade: ColorRect = %Fade
@onready var _camera: Camera3D = $Camera
@onready var _title_view: Marker3D = $TitleView
@onready var _selection_view: Marker3D = $SelectionView
@onready var _stands: Dictionary[StringName, Node3D] = {
	&"protagonist_female": $Heroes/Female,
	&"protagonist_male": $Heroes/Male,
}

var _camera_goal: Marker3D
var _sway: float = 0.0
var _chosen: StringName = &""


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera_goal = _title_view
	_camera.global_transform = _title_view.global_transform
	for id in _stands:
		var profile := Game.profile(id)
		var visual := profile.visual_scene.instantiate() as Node3D
		_stands[id].add_child(visual)
		visual.position = Vector3.UP * 0.9
		_add_choice(id, profile)
	var resume := MenuButtons.add(_buttons, "Continue", Game.continue_game)
	resume.visible = SaveSystem.has_save()
	var fresh := MenuButtons.add(_buttons, "New game", _show_selection)
	MenuButtons.add(_buttons, "Settings", func() -> void: _swap(_title, _settings); _settings.open())
	MenuButtons.add(_buttons, "Credits", func() -> void: _swap(_title, _credits))
	MenuButtons.add(_buttons, "Quit", get_tree().quit)
	_credits_text.text = CreditsText.build()
	_settings.closed.connect(func() -> void: _swap(_settings, _title))
	(resume if resume.visible else fresh).grab_focus()
	for panel: Control in [_selection, _settings, _credits]:
		panel.hide()
	Audio.music(&"mus_menu")
	Audio.ambience(&"amb_open_sea")
	create_tween().tween_property(_fade, "color:a", 0.0, 1.5)


func _process(delta: float) -> void:
	_sway += delta
	var goal := _camera_goal.global_transform
	goal.origin += Vector3(sin(_sway * 0.23) * 0.08, sin(_sway * 0.37) * 0.05, 0.0)
	_camera.global_transform = _camera.global_transform.interpolate_with(goal, 1.0 - exp(-2.6 * delta))
	for id in _stands:
		for child in _stands[id].get_children():
			if child is CharacterVisual:
				(child as CharacterVisual).set_motion(MovementState.Id.GROUND, Vector3.ZERO, false, delta)


func _input(event: InputEvent) -> void:
	InputPrompt.note_device(event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		for panel: Control in [_selection, _credits]:
			if panel.visible:
				Audio.play(&"ui_back")
				_camera_goal = _title_view
				_swap(panel, _title)


func _add_choice(id: StringName, profile: CharacterProfile) -> void:
	var button := MenuButtons.add(_names, profile.display_name, _begin.bind(id))
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_entered.connect(_highlight.bind(id))


func _highlight(id: StringName) -> void:
	_chosen = id
	for other in _stands:
		var light := _stands[other].get_node_or_null("Light") as Light3D
		if light:
			create_tween().tween_property(light, "light_energy", 5.0 if other == id else 0.8, 0.35)


func _show_selection() -> void:
	_camera_goal = _selection_view
	_swap(_title, _selection)
	(_names.get_child(0) as Button).grab_focus()


func _begin(id: StringName) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.9)
	tween.tween_callback(Game.new_game.bind(id))


func _swap(from: Control, to: Control) -> void:
	from.hide()
	to.show()
	%TitleShade.visible = to == _title
	if to == _title:
		for child in _buttons.get_children():
			if (child as Button).visible:
				(child as Button).grab_focus()
				return
