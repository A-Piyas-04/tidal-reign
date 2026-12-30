class_name Ending
extends Node3D
## Closing scene: dawn, the freed Sovereign surfaces, then the credits.

const LINES: Array[StringName] = [&"ending_1", &"ending_2", &"ending_3", &"ending_4", &"ending_5"]
const LINE_GAP := 0.9
const ROLL_SPEED := 62.0

@export var hero_stand: Node3D
@export var sovereign: SovereignVisual
@export var camera: Camera3D
@export var shots: Array[Marker3D] = []
## Seconds each camera shot lasts. The last one holds.
@export var shot_times: Array[float] = [9.0, 11.0, 14.0]

@onready var _fade: ColorRect = %Fade
@onready var _speaker: Label = %Speaker
@onready var _line: Label = %Line
@onready var _credits: Control = %Credits
@onready var _roll: RichTextLabel = %Roll
@onready var _skip: Label = %Skip

var _hero: CharacterVisual
var _time: float = 0.0
var _is_rolling: bool = false
var _is_leaving: bool = false
var _rise: float = 0.0
var _whale_origin: Vector3


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_hero = Game.look(Game.profile(Game.protagonist_id)).instantiate() as CharacterVisual
	hero_stand.add_child(_hero)
	_hero.position = Vector3.UP * 0.9
	# Free of the Crown.
	sovereign.set_pylons(0)
	_whale_origin = sovereign.position
	_show_line("", "")
	_credits.hide()
	_roll.text = CreditsText.build()
	Audio.music(&"mus_ending", 3.0)
	Audio.ambience(&"amb_open_sea")
	Audio.line_started.connect(_on_line_started)
	Audio.line_finished.connect(func(_id: StringName) -> void: _show_line("", ""))
	create_tween().tween_property(_fade, "color:a", 0.0, 3.0)
	_play()


func _play() -> void:
	await get_tree().create_timer(3.5).timeout
	create_tween().tween_property(self, "_rise", 1.0, 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for id in LINES:
		if _is_leaving:
			return
		Audio.say(id)
		var finished := false
		while not finished:
			finished = await Audio.line_finished == id
		await get_tree().create_timer(LINE_GAP).timeout
	await get_tree().create_timer(3.0).timeout
	_start_credits()


func _start_credits() -> void:
	if _is_rolling or _is_leaving:
		return
	_credits.modulate.a = 0.0
	_credits.show()
	create_tween().tween_property(_credits, "modulate:a", 1.0, 2.5)
	_roll.position.y = _credits.size.y
	_is_rolling = true


func _process(delta: float) -> void:
	_time += delta
	_move_camera(delta)
	_hero.set_motion(MovementState.Id.GROUND, Vector3.ZERO, false, delta)
	# The creature breaks the surface, breathes, and stays with the swell.
	sovereign.position = _whale_origin + Vector3.UP * (lerpf(-9.0, 0.0, _rise) + sin(_time * 0.5) * 0.35)
	sovereign.rotation.x = lerpf(0.28, 0.02, _rise) + sin(_time * 0.4) * 0.02
	sovereign.set_motion(Vector3(0.0, 0.0, -1.5), delta)
	if _is_rolling:
		_roll.position.y -= ROLL_SPEED * delta
		if _roll.position.y < -_roll.size.y - 40.0:
			_leave()


func _move_camera(delta: float) -> void:
	var index := 0
	var left := _time
	while index < shots.size() - 1 and left > shot_times[index]:
		left -= shot_times[index]
		index += 1
	var goal := shots[index].global_transform
	# Each shot drifts forward a little. A cut, not a swoop, joins them.
	goal.origin += -goal.basis.z * left * 0.12
	if left <= delta:
		camera.global_transform = goal
	camera.global_transform = camera.global_transform.interpolate_with(goal, 1.0 - exp(-4.0 * delta))


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or event is InputEventMouseMotion:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		_leave()
	elif not _skip.visible:
		_skip.show()
		create_tween().tween_callback(_skip.hide).set_delay(3.0)


func _leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 1.8)
	tween.tween_callback(Game.quit_to_menu)


func _on_line_started(speaker_id: StringName, text: String, _seconds: float) -> void:
	_show_line(Game.display_name(speaker_id), text)


func _show_line(speaker: String, text: String) -> void:
	_speaker.text = speaker
	_line.text = text
	_speaker.visible = speaker != ""
	_line.visible = text != ""
