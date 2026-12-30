class_name AudioBed
extends Node
## One continuous layer, music or ambience, that crossfades from track to track.

## Each layer that is audible: the newest is last and fades in, the others fade out.
var _layers: Array[AudioStreamPlayer] = []
var _level: Dictionary[AudioStreamPlayer, float] = {}
var _speed: Dictionary[AudioStreamPlayer, float] = {}
var _events: Dictionary[AudioStreamPlayer, AudioEvent] = {}
var _position: Dictionary[AudioEvent, float] = {}
var _current: AudioEvent


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func current() -> AudioEvent:
	return _current


## Null fades to silence.
func switch(event: AudioEvent, seconds: float) -> void:
	if event == _current:
		return
	_current = event
	var speed := 1.0 / maxf(seconds, 0.02)
	for layer in _layers:
		_speed[layer] = -speed
		# Returning to a track that is still fading out just brings it back.
		if event and _events[layer] == event:
			_speed[layer] = speed
			event = null
	if event == null or event.streams.is_empty():
		return
	var player := AudioStreamPlayer.new()
	player.stream = event.pick()
	player.bus = event.bus
	player.volume_db = -80.0
	add_child(player)
	player.play(_position.get(event, 0.0) if event.resumes else 0.0)
	_layers.append(player)
	_level[player] = 0.0
	_speed[player] = speed
	_events[player] = event


func advance(seconds: float) -> void:
	for i in range(_layers.size() - 1, -1, -1):
		var player := _layers[i]
		_level[player] = clampf(_level[player] + _speed[player] * seconds, 0.0, 1.0)
		# Equal power, so the loudness holds steady through the crossfade.
		player.volume_db = _events[player].volume_db + linear_to_db(maxf(sin(_level[player] * PI / 2.0), 0.0001))
		if _level[player] <= 0.0 and _speed[player] < 0.0:
			_position[_events[player]] = player.get_playback_position()
			_layers.remove_at(i)
			_level.erase(player)
			_speed.erase(player)
			_events.erase(player)
			player.stop()
			player.queue_free()
