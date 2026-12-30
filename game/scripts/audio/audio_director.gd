extends Node
## The only way the game makes sound. Autoload: Audio.
## The interface is fixed in Project_Docs/11_IMPLEMENTATION_CONTRACTS.md.

signal line_started(speaker_id: StringName, text: String, seconds: float)
signal line_finished(line_id: StringName)

## Heard under water in places whose own ambience belongs above it.
const DEEP_BED := &"amb_underwater_reef"

var _library: AudioLibrary
var _mixer := AudioMixer.new()
var _pool := AudioVoicePool.new()
var _music := AudioBed.new()
var _ambience := AudioBed.new()
var _deep := AudioBed.new()
var _dialogue := DialogueQueue.new()
var _last_ticks: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_library = AudioLibrary.new()
	for part: Node in [_pool, _music, _ambience, _deep, _dialogue]:
		add_child(part)
	_dialogue.line_started.connect(line_started.emit)
	_dialogue.line_finished.connect(line_finished.emit)
	Settings.changed.connect(_mixer.read_settings)
	_mixer.read_settings()
	_last_ticks = Time.get_ticks_usec()


func _exit_tree() -> void:
	_library.finish()
	# Playing streams that outlive their players are reported as leaks, so silence them and let the mixer notice.
	for player in find_children("*", "", true, false):
		if player.has_method(&"stop"):
			player.call(&"stop")
	OS.delay_msec(60)


func _process(_delta: float) -> void:
	# Real time, because sound does not slow down with the game during a hit-stop.
	var now := Time.get_ticks_usec()
	var seconds := minf((now - _last_ticks) / 1000000.0, 0.1)
	_last_ticks = now
	_library.collect()
	_pool.advance(seconds)
	for bed: AudioBed in [_music, _ambience, _deep]:
		bed.advance(seconds)
	_dialogue.advance(seconds)
	_mixer.set_speaking(_dialogue.is_speaking())
	_mixer.advance(seconds, get_tree().paused)


## `at` is null for a sound without a place, a Vector3, or a Node3D to follow.
func play(id: StringName, at: Variant = null) -> void:
	_pool.start(_find(id), at)


## Returns a handle for stop_loop and set_loop. 0 means nothing was started.
func start_loop(id: StringName, owner_node: Node3D = null) -> int:
	return _pool.start_loop(_find(id), owner_node)


func stop_loop(handle: int, fade: float = 0.3) -> void:
	var voice := _pool.find_loop(handle)
	if voice:
		voice.fade_to(0.0, fade)


func set_loop(handle: int, volume_linear: float, pitch: float) -> void:
	var voice := _pool.find_loop(handle)
	if voice:
		voice.wanted_volume = maxf(volume_linear, 0.0)
		voice.wanted_pitch = pitch


## An empty id fades the music out.
func music(id: StringName, fade: float = 2.0) -> void:
	_switch(_music, id, fade)


## An empty id fades the ambience out.
func ambience(id: StringName, fade: float = 2.0) -> void:
	_switch(_ambience, id, fade)
	var event := _ambience.current()
	_mixer.set_room(event.room_echo if event else 0.0, event.room_size if event else 0.5)
	_update_deep_bed()


func set_underwater(on: bool) -> void:
	if on == _mixer.is_underwater():
		return
	_mixer.set_underwater(on)
	_update_deep_bed()


## Music and surroundings step back for a moment, so that a blow stands alone.
func hush(seconds: float, depth: float = 1.0) -> void:
	_mixer.hush(seconds, depth)


func say(line_id: StringName) -> void:
	_dialogue.say(line_id)


## Stops speech and forgets queued lines, for leaving a level.
func clear_dialogue() -> void:
	_dialogue.clear()


func _find(id: StringName) -> AudioEvent:
	return _library.find(id, Game.protagonist_id)


func _switch(bed: AudioBed, id: StringName, fade: float) -> void:
	if id == &"":
		bed.switch(null, fade)
		return
	var event := _library.find(id)
	if event:
		bed.switch(event, fade)


func _update_deep_bed() -> void:
	var event := _ambience.current()
	var needed := _mixer.is_underwater() and (event == null or event.bus != &"Underwater")
	_deep.switch(_library.find(DEEP_BED) if needed else null, 0.4)
