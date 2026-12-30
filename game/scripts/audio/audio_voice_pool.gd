class_name AudioVoicePool
extends Node
## Plays one-shots and loops on a fixed set of players, and decides which sounds give way when it is full.
## World sounds stop while the game is paused; interface sounds carry on.

const POSITIONAL := 40
const FLAT := 16
const INTERFACE := 8

var _free: Dictionary[StringName, Array] = {&"world": [], &"flat": [], &"interface": []}
var _voices: Array[AudioVoice] = []
var _last_start: Dictionary[AudioEvent, float] = {}
var _next_handle: int = 1
var _clock: float = 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POSITIONAL:
		var player := AudioStreamPlayer3D.new()
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.attenuation_filter_cutoff_hz = 7000.0
		player.attenuation_filter_db = -14.0
		player.panning_strength = 0.8
		player.max_db = 6.0
		_add(player, &"world", Node.PROCESS_MODE_PAUSABLE)
	for i in FLAT:
		_add(AudioStreamPlayer.new(), &"flat", Node.PROCESS_MODE_PAUSABLE)
	for i in INTERFACE:
		_add(AudioStreamPlayer.new(), &"interface", Node.PROCESS_MODE_ALWAYS)


## `at` is null, a Vector3 or a Node3D. Returns the voice, or null if the sound had to give way.
func start(event: AudioEvent, at: Variant) -> AudioVoice:
	if event == null or event.streams.is_empty() or _clock - _last_start.get(event, -100.0) < event.cooldown:
		return null
	if typeof(at) == TYPE_OBJECT and not is_instance_valid(at):
		at = null
	var placed: bool = event.positional and at != null
	var kind := &"interface" if event.bus == &"UI" else &"world" if placed else &"flat"
	if count(event) >= event.maximum_voices:
		_end(_oldest(event))
	var player := _take_player(kind, event.priority)
	if player == null:
		return null
	_last_start[event] = _clock
	var voice := AudioVoice.new()
	voice.event = event
	voice.player = player
	voice.started = _clock
	voice.pitch = event.pick_pitch()
	player.set(&"stream", event.pick())
	player.set(&"bus", event.bus)
	if placed:
		var spatial := player as AudioStreamPlayer3D
		spatial.unit_size = event.unit_size
		spatial.max_distance = event.maximum_distance
		if at is Vector3:
			spatial.global_position = at
		else:
			voice.follow(at as Node3D)
	voice.settle()
	_voices.append(voice)
	player.call(&"play")
	return voice


func start_loop(event: AudioEvent, owner_node: Node3D) -> int:
	var voice := start(event, owner_node)
	if voice == null:
		return 0
	voice.handle = _next_handle
	_next_handle += 1
	voice.fade_to(1.0, 0.12, 0.0)
	voice.settle()
	return voice.handle


func find_loop(handle: int) -> AudioVoice:
	if handle > 0:
		for voice in _voices:
			if voice.handle == handle:
				return voice
	return null


func count(event: AudioEvent) -> int:
	var total := 0
	for voice in _voices:
		if voice.event == event and not voice.is_ending():
			total += 1
	return total


func advance(seconds: float) -> void:
	_clock += seconds
	var paused := is_inside_tree() and get_tree().paused
	for i in range(_voices.size() - 1, -1, -1):
		var voice := _voices[i]
		if paused and voice.event.bus != &"UI":
			continue
		if not voice.advance(seconds):
			_end(voice)


func _add(player: Node, kind: StringName, mode: Node.ProcessMode) -> void:
	player.process_mode = mode
	player.set_meta(&"kind", kind)
	add_child(player)
	_free[kind].append(player)


func _take_player(kind: StringName, priority: int) -> Node:
	if _free[kind].is_empty():
		var weakest: AudioVoice = null
		for voice in _voices:
			if voice.player.get_meta(&"kind") != kind or voice.event.priority > priority or voice.handle > 0:
				continue
			if weakest == null or voice.event.priority < weakest.event.priority:
				weakest = voice
		if weakest == null:
			return null
		_end(weakest)
	return _free[kind].pop_back()


func _oldest(event: AudioEvent) -> AudioVoice:
	for voice in _voices:
		if voice.event == event and not voice.is_ending():
			return voice
	return null


func _end(voice: AudioVoice) -> void:
	voice.stop()
	_voices.erase(voice)
	_free[voice.player.get_meta(&"kind")].push_front(voice.player)
