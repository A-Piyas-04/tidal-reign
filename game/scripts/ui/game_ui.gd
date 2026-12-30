class_name GameUi
extends CanvasLayer
## Everything drawn over a level: HUD, subtitles, hints, unlock cards, pause,
## defeat and fades. Runs while the game is paused.

@export var player: Player

@onready var hud: Hud = %Hud
@onready var _subtitle_box: Control = %Subtitles
@onready var _speaker: Label = %Speaker
@onready var _line: Label = %Line
@onready var _hint: Control = %Hint
@onready var _hint_label: Label = %HintLabel
@onready var _card: Control = %Card
@onready var _card_icon: TextureRect = %CardIcon
@onready var _card_kicker: Label = %CardKicker
@onready var _card_title: Label = %CardTitle
@onready var _card_text: Label = %CardText
@onready var _pause: Control = %Pause
@onready var _pause_buttons: VBoxContainer = %PauseButtons
@onready var _settings: SettingsPanel = %Settings
@onready var _defeat: Control = %Defeat
@onready var _fade: ColorRect = %Fade

var _hint_text: String = ""
var _hint_tween: Tween
var _card_tween: Tween
var _subtitle_tween: Tween
var _costume: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for hidden: Control in [_subtitle_box, _hint, _card, _defeat]:
		hidden.modulate.a = 0.0
	_pause.hide()
	_settings.hide()
	_defeat.hide()
	_fade.color.a = 1.0
	Audio.line_started.connect(_show_line)
	Game.hint_requested.connect(_show_hint)
	Game.ability_unlocked.connect(_show_unlock)
	Game.collectible_found.connect(_show_collectible)
	Game.player_died.connect(_show_defeat)
	_settings.closed.connect(_close_settings)
	get_window().focus_exited.connect(func() -> void:
		if not OS.has_feature("editor") and not get_tree().paused:
			_set_paused(true))
	_add_button("Resume", _set_paused.bind(false))
	_add_button("Restart from checkpoint", Game.reload_checkpoint)
	_add_button("Controls", _open_settings.bind(true))
	_add_button("Settings", _open_settings.bind(false))
	_costume = _add_button("Costume", _change_costume)
	_add_button("Quit to menu", Game.quit_to_menu)
	hud.attach.call_deferred(player)
	_open()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	InputPrompt.note_device(event)
	if event.is_action_pressed(&"pause") and not _defeat.visible:
		if _settings.visible:
			_close_settings()
		else:
			_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


## Stays black until the effects are ready.
func _open() -> void:
	await Fx.warm_up()
	fade_in(1.2)


func fade_in(seconds: float) -> void:
	create_tween().tween_property(_fade, "color:a", 0.0, seconds)


## Fades to black. Await the returned tween's finished signal.
func fade_out(seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, seconds)
	return tween


## Hides gameplay display during cutscenes; subtitles stay.
func set_cinematic(on: bool) -> void:
	create_tween().tween_property(hud, "modulate:a", 0.0 if on else 1.0, 0.4)


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	_pause.visible = on
	_settings.hide()
	_pause_buttons.show()
	Audio.play(&"ui_pause")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on:
		_name_costume()
		(_pause_buttons.get_child(0) as Button).grab_focus()


func _open_settings(at_controls: bool) -> void:
	_pause_buttons.hide()
	if at_controls:
		_settings.open_controls()
	else:
		_settings.open()


func _close_settings() -> void:
	_settings.hide()
	_pause_buttons.show()
	(_pause_buttons.get_child(2) as Button).grab_focus()


func _add_button(text: String, action: Callable) -> Button:
	return MenuButtons.add(_pause_buttons, text, action)


func _change_costume() -> void:
	Game.wear_next(Game.protagonist_id)
	_name_costume()


func _name_costume() -> void:
	var worn := Game.costume(Game.protagonist_id)
	_costume.visible = worn != null and Game.profile(Game.protagonist_id).costumes.size() > 1
	if worn:
		_costume.text = "Costume: %s" % worn.display_name


func _show_line(speaker_id: StringName, text: String, seconds: float) -> void:
	var speaker := Game.profile(Game.protagonist_id if speaker_id == &"protagonist" else speaker_id)
	_speaker.text = speaker.display_name if speaker else ""
	_line.text = text
	_line.add_theme_font_size_override(&"font_size", 38 if Settings.get_value(&"subtitles_large") else 28)
	if _subtitle_tween:
		_subtitle_tween.kill()
	_subtitle_tween = create_tween()
	_subtitle_tween.tween_property(_subtitle_box, "modulate:a", 1.0, 0.15)
	_subtitle_tween.tween_interval(seconds)
	_subtitle_tween.tween_property(_subtitle_box, "modulate:a", 0.0, 0.3)


func _show_hint(text: String, seconds: float) -> void:
	_hint_text = text
	_hint_label.text = InputPrompt.fill(text)
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.3)
	_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.5)


func _show_unlock(id: StringName) -> void:
	var ability := player.abilities.get_ability(id)
	if ability == null:
		return
	Audio.play(&"ability_unlock")
	var definition := ability.definition
	_show_card(definition.icon, "New power", definition.display_name, "%s  %s" % [
		InputPrompt.fill("{" + definition.input_action + "}"), definition.description,
	], 7.0)


func _show_collectible(_id: StringName, total: int) -> void:
	_show_card(load("res://assets/ui/icons/objective.svg"), "Resonance shard", "%d found" % total, "", 3.0)


func _show_card(icon: Texture2D, kicker: String, title: String, text: String, seconds: float) -> void:
	_card_icon.texture = icon
	_card_kicker.text = kicker
	_card_title.text = title
	_card_text.text = text
	_card_text.visible = text != ""
	if _card_tween:
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card, "modulate:a", 1.0, 0.35)
	_card_tween.tween_interval(seconds)
	_card_tween.tween_property(_card, "modulate:a", 0.0, 0.6)


func _show_defeat() -> void:
	_defeat.show()
	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_property(_defeat, "modulate:a", 1.0, 0.8)
	tween.tween_interval(1.4)
	tween.tween_property(_fade, "color:a", 1.0, 0.6)
	tween.tween_callback(Game.reload_checkpoint)
