class_name DialogueQueue
extends Node
## Speaks lines one after another. A line without a recording still shows for as long as it takes to read.

signal line_started(speaker_id: StringName, text: String, seconds: float)
signal line_finished(line_id: StringName)

const LINES := "res://resources/dialogue/lines.json"
const VOICES := "res://assets/audio/voice/"
## Short shouts in a fight. They are only worth hearing at once, never later.
const BARKERS: Array[StringName] = [&"operative"]
const GAP := 0.35

var _lines: Dictionary = {}
var _queue: Array[StringName] = []
var _speaking: StringName = &""
var _time_left: float = 0.0
var _player := AudioStreamPlayer.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_player.bus = &"Voice"
	add_child(_player)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	if parsed is Dictionary:
		_lines = parsed
	else:
		push_error("Audio: %s cannot be read" % LINES)


func is_speaking() -> bool:
	return _speaking != &"" or not _queue.is_empty()


func line_ids() -> Array:
	return _lines.keys()


func say(id: StringName) -> void:
	if not _lines.has(id):
		push_warning("Audio: there is no line called '%s'" % id)
		return
	if id == _speaking or id in _queue:
		return
	if StringName(_lines[id]["speaker"]) in BARKERS and is_speaking():
		# Report it as done, so nothing waits for a shout nobody heard.
		line_finished.emit.call_deferred(id)
		return
	_queue.append(id)


func clear() -> void:
	var dropped := _queue.duplicate()
	if _speaking != &"":
		dropped.push_front(_speaking)
	_queue.clear()
	_speaking = &""
	_time_left = 0.0
	_player.stop()
	for id: StringName in dropped:
		line_finished.emit(id)


func advance(seconds: float) -> void:
	if get_tree().paused:
		return
	_time_left -= seconds
	if _speaking != &"" and _time_left <= 0.0:
		var finished := _speaking
		_speaking = &""
		_time_left = GAP
		line_finished.emit(finished)
	if _speaking == &"" and _time_left <= 0.0 and not _queue.is_empty():
		_start(_queue.pop_front())


## Where the recording of a line is, for the hero being played. Empty if there is none.
func recording_path(id: StringName, protagonist: StringName) -> String:
	var suffix := "__" + protagonist if _lines[id]["speaker"] == "protagonist" else ""
	var path := "%s%s%s.ogg" % [VOICES, id, suffix]
	return path if ResourceLoader.exists(path) else ""


func _start(id: StringName) -> void:
	_speaking = id
	var line: Dictionary = _lines[id]
	var text: String = line["text"]
	var path := recording_path(id, Game.protagonist_id)
	_time_left = maxf(1.6, text.split(" ").size() * 0.36 + 0.6)
	if path != "":
		_player.stream = load(path)
		_time_left = _player.stream.get_length() + 0.05
		_player.play()
	line_started.emit(StringName(line["speaker"]), text, _time_left)
