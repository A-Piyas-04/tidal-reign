extends Node
## Audition of all sound: every id in the contract, every dialogue line, and how the Audio autoload behaves.
## Quits with 1 if anything fails. Run: python tools/gd.py headless res://tests/audio_checks.tscn

const CONTRACT := "res://../Project_Docs/11_IMPLEMENTATION_CONTRACTS.md"
const HEROES: Array[StringName] = [&"protagonist_female", &"protagonist_male"]
const RATE := 44100.0
## Events heard so often that a listener would notice too few takes.
const FREQUENT: Array[String] = ["footstep_sand", "footstep_rock", "footstep_metal", "footstep_wood", "footstep_wade", "blade_swing",
	"blade_hit_flesh", "blade_hit_armor", "hydro_shot_impact", "bullet_impact", "rifle_fire", "swim_stroke"]

var _failures: int = 0
var _checks: int = 0
var _started: Array[StringName] = []
var _finished: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var ids := _contract_ids()
	_check("the contract lists the sounds", ids.size() > 100, str(ids.size()))
	for id in ids:
		_audition(id)
	_lines()
	await _limits()
	await _loops()
	await _beds()
	await _underwater()
	await _speech()
	await _pausing()
	_volumes()
	Audio.play(&"no_such_sound")
	Audio.play(&"no_such_sound")
	_check("an unknown id is harmless", Audio.start_loop(&"no_such_sound") == 0)
	print("AUDIO CHECKS: %d checks, %d failed" % [_checks, _failures])
	get_tree().quit(1 if _failures else 0)


func _check(what: String, passed: bool, detail: String = "") -> void:
	_checks += 1
	if not passed:
		_failures += 1
		print("FAIL %s %s" % [what, detail])


func _section(title: String) -> void:
	print("-- " + title)


func _contract_ids() -> Array[StringName]:
	var text := FileAccess.get_file_as_string(ProjectSettings.globalize_path(CONTRACT))
	var section := text.get_slice("## Audio event ids", 1).get_slice("\n## ", 0)
	var ids: Array[StringName] = []
	var quoted := section.split("`")
	for i in range(1, quoted.size(), 2):
		for word in quoted[i].replace("\n", " ").split(" ", false):
			ids.append(StringName(word))
	return ids


# --- Every sound ---

func _audition(id: StringName) -> void:
	var path := "res://resources/audio_events/%s.tres" % id
	if not ResourceLoader.exists(path):
		_check("%s exists" % id, false)
		return
	var event := load(path) as AudioEvent
	_check("%s has streams" % id, event != null and not event.streams.is_empty() and not event.streams.has(null))
	if event == null:
		return
	_check("%s has a real bus" % id, AudioServer.get_bus_index(event.bus) >= 0, event.bus)
	var endless := String(id).ends_with("_loop") or String(id).begins_with("amb_") or String(id).begins_with("mus_")
	_check("%s loops only if it should" % id, event.looping == endless)
	if String(id) in FREQUENT:
		_check("%s has enough variants" % id, event.streams.size() >= 3, str(event.streams.size()))
	for i in event.streams.size():
		var stream := event.streams[i]
		if stream:
			_listen("%s %d" % [id, i + 1], stream, endless)
	if String(id).begins_with("mus_"):
		var seconds := event.streams[0].get_length()
		_check("%s is 60 to 150 seconds" % id, seconds >= 60.0 and seconds <= 150.0, "%.1f" % seconds)


func _listen(title: String, stream: AudioStream, endless: bool) -> void:
	var length := stream.get_length()
	var heard := 0.0
	var loudest := 0.0
	var clipped := 0
	var starts: Array[float] = [0.0]
	if length > 3.0:
		starts = [0.0, length * 0.3, length * 0.6]
	for start in starts:
		var frames := _render(stream, start, minf(1.2, length))
		for frame in frames:
			var level := maxf(absf(frame.x), absf(frame.y))
			heard += level * level
			loudest = maxf(loudest, level)
			if level >= 0.999:
				clipped += 1
	_check("%s is not silent" % title, loudest > 0.03 and heard > 0.5, "peak %.3f" % loudest)
	_check("%s is not clipped" % title, clipped < 4, "%d samples" % clipped)
	if endless:
		_seam(title, stream, length)


## Plays across the loop point and compares the step there with the steps around it.
func _seam(title: String, stream: AudioStream, length: float) -> void:
	var vorbis := stream as AudioStreamOggVorbis
	_check("%s can loop" % title, vorbis != null)
	if vorbis == null:
		return
	vorbis.loop = true
	var frames := _render(stream, length - 0.15, 0.3)
	_check("%s continues past its end" % title, frames.size() > int(0.28 * RATE), str(frames.size()))
	var seam := int(0.15 * RATE)
	var usual := 0.0
	var at_seam := 0.0
	var quietest := 1.0
	for i in range(1, frames.size()):
		var step := maxf(absf(frames[i].x - frames[i - 1].x), absf(frames[i].y - frames[i - 1].y))
		if absi(i - seam) < 130:
			at_seam = maxf(at_seam, step)
		else:
			usual = maxf(usual, step)
	for block in range(0, frames.size() - 441, 441):
		var peak := 0.0
		for i in range(block, block + 441):
			peak = maxf(peak, absf(frames[i].x) + absf(frames[i].y))
		quietest = minf(quietest, peak)
	_check("%s has no click at the loop" % title, at_seam <= usual * 1.6 + 0.002, "%.4f against %.4f" % [at_seam, usual])
	_check("%s has no gap at the loop" % title, quietest > 0.0004, "%.5f" % quietest)


func _render(stream: AudioStream, from: float, seconds: float) -> PackedVector2Array:
	var playback := stream.instantiate_playback()
	playback.start(from)
	var frames := playback.mix_audio(1.0, int(seconds * AudioServer.get_mix_rate()))
	playback.stop()
	return frames


# --- Dialogue files ---

func _lines() -> void:
	_section("dialogue files")
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://resources/dialogue/lines.json"))
	_check("there are lines", lines.size() >= 50, str(lines.size()))
	for id: String in lines:
		var text: String = lines[id]["text"]
		var paths: Array[String] = []
		if lines[id]["speaker"] == "protagonist":
			for hero in HEROES:
				paths.append("res://assets/audio/voice/%s__%s.ogg" % [id, hero])
		else:
			paths.append("res://assets/audio/voice/%s.ogg" % id)
		for path in paths:
			if not ResourceLoader.exists(path):
				_check("%s is recorded" % path.get_file(), false)
				continue
			var stream := load(path) as AudioStream
			var pace := text.split(" ").size() / stream.get_length()
			_check("%s has a natural length" % path.get_file(), pace > 0.7 and pace < 6.0, "%.1f words a second" % pace)
			_listen(path.get_file(), stream, false)


# --- Behaviour ---

func _pool() -> AudioVoicePool:
	return Audio.get(&"_pool")


func _event(id: StringName) -> AudioEvent:
	return (Audio.get(&"_library") as AudioLibrary).find(id)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _limits() -> void:
	_section("voice limits")
	var shot := _event(&"rifle_fire")
	for i in 14:
		Audio.play(&"rifle_fire", Vector3(i, 0, 0))
		await _wait(0.045)
	_check("voices are limited", _pool().count(shot) <= shot.maximum_voices and _pool().count(shot) >= 3, str(_pool().count(shot)))
	await _wait(2.5)
	_check("voices are given back", _pool().count(shot) == 0, str(_pool().count(shot)))
	var pain := _event(&"player_death")
	Audio.play(&"player_death")
	Audio.play(&"player_death")
	_check("cooldown stops doubled sounds", _pool().count(pain) == 1)
	var step := _event(&"footstep_rock")
	var previous: AudioStream = null
	var repeated := false
	for i in 40:
		var next := step.pick()
		repeated = repeated or next == previous
		previous = next
	_check("no variant plays twice in a row", not repeated)
	Game.protagonist_id = HEROES[1]
	var his := (Audio.get(&"_library") as AudioLibrary).find(&"player_hurt", HEROES[1])
	Game.protagonist_id = HEROES[0]
	_check("each hero has a voice of their own", his != _event(&"player_hurt"))


func _loops() -> void:
	_section("loops")
	var maker := Node3D.new()
	add_child(maker)
	maker.position = Vector3(3, 0, 0)
	var handle := Audio.start_loop(&"beacon_loop", maker)
	_check("a loop has a handle", handle > 0)
	await _wait(0.4)
	maker.position = Vector3(9, 0, 0)
	Audio.set_loop(handle, 0.25, 1.1)
	await _wait(0.6)
	var voice := _pool().find_loop(handle)
	_check("a loop follows its owner", voice != null and (voice.player as Node3D).global_position.is_equal_approx(maker.global_position))
	_check("a loop takes volume and pitch", voice != null and absf(float(voice.player.get(&"pitch_scale")) - 1.1) < 0.02)
	maker.free()
	await _wait(0.6)
	_check("a loop ends when its owner is freed", _pool().find_loop(handle) == null)
	var other := Audio.start_loop(&"shield_loop")
	Audio.stop_loop(other, 0.1)
	await _wait(0.4)
	_check("stop_loop ends a loop", _pool().find_loop(other) == null)
	Audio.stop_loop(0)
	Audio.stop_loop(99999)
	Audio.set_loop(99999, 1.0, 1.0)
	var brief := Node3D.new()
	add_child(brief)
	Audio.play(&"boss_roar", brief)
	brief.free()
	await _wait(0.1)
	_check("a sound outlives its freed owner", _pool().count(_event(&"boss_roar")) == 1)


func _beds() -> void:
	_section("music and ambience")
	var bed: AudioBed = Audio.get(&"_music")
	Audio.music(&"mus_explore", 0.3)
	await _wait(0.5)
	_check("music plays", bed.get_child_count() == 1 and (bed.get_child(0) as AudioStreamPlayer).playing)
	Audio.music(&"mus_combat", 0.4)
	await _wait(0.2)
	_check("music crossfades", bed.get_child_count() == 2)
	Audio.music(&"mus_combat", 0.4)
	await _wait(0.5)
	_check("the old track is let go", bed.get_child_count() == 1)
	Audio.music(&"mus_explore", 0.2)
	await _wait(0.4)
	_check("calm music carries on where it stopped", (bed.get_child(bed.get_child_count() - 1) as AudioStreamPlayer).get_playback_position() > 0.6)
	Audio.music(&"", 0.2)
	await _wait(0.5)
	_check("an empty id fades to silence", bed.get_child_count() == 0)


## The share of fast movement in what comes out of the speakers, and its level.
func _measure(seconds: float) -> Vector2:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = seconds + 0.5
	AudioServer.add_bus_effect(0, capture)
	await _wait(seconds)
	var frames := capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var level := 0.0
	var change := 0.0
	for i in range(1, frames.size()):
		level += frames[i].x * frames[i].x
		change += (frames[i].x - frames[i - 1].x) ** 2
	return Vector2(change / maxf(level, 0.0000001), sqrt(level / maxi(frames.size(), 1)))


func _underwater() -> void:
	_section("under water")
	Audio.ambience(&"amb_beach", 0.1)
	await _wait(0.6)
	var above := await _measure(0.8)
	Audio.set_underwater(true)
	await _wait(0.9)
	var below := await _measure(0.8)
	Audio.set_underwater(false)
	await _wait(0.6)
	_check("sound reaches the speakers", above.y > 0.0005, "%.5f" % above.y)
	_check("under water sounds different", below.x < above.x * 0.7 and below.y > 0.0005, "%s then %s" % [above, below])
	_check("the filter is off above water", not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"World"), 0))
	_check("interface sound skips the water", AudioServer.get_bus_send(AudioServer.get_bus_index(&"UI")) == &"SFX")


func _speech() -> void:
	_section("speech")
	Audio.line_started.connect(func(speaker: StringName, _text: String, _seconds: float) -> void: _started.append(speaker))
	Audio.line_finished.connect(func(id: StringName) -> void: _finished.append(id))
	Audio.music(&"mus_menu", 0.1)
	await _wait(0.4)
	var music_bus := AudioServer.get_bus_index(&"Music")
	var before := AudioServer.get_bus_volume_db(music_bus)
	Audio.say(&"ending_4")
	Audio.say(&"guard_search_1")
	Audio.say(&"ending_3")
	Audio.say(&"ending_3")
	await _wait(0.7)
	_check("music makes room for speech", AudioServer.get_bus_volume_db(music_bus) < before - 5.0)
	_check("a line starts", _started == [&"protagonist"], str(_started))
	_check("a late shout is dropped but reported", _finished == [&"guard_search_1"], str(_finished))
	await _wait(6.0)
	_check("lines play in order, once each", _finished == [&"guard_search_1", &"ending_4", &"ending_3"], str(_finished))
	await _wait(1.0)
	_check("music comes back", absf(AudioServer.get_bus_volume_db(music_bus) - before) < 0.5)
	var queue: DialogueQueue = Audio.get(&"_dialogue")
	(queue.get(&"_lines") as Dictionary)["test_line"] = {"speaker": "mentor", "text": "No recording of this."}
	Audio.say(&"test_line")
	await _wait(0.4)
	_check("a line without a file still shows", _started.size() == 3)
	await _wait(2.6)
	_check("and still ends", _finished.back() == &"test_line")
	(queue.get(&"_lines") as Dictionary).erase("test_line")
	Audio.say(&"no_such_line")


func _pausing() -> void:
	_section("pausing")
	Audio.play(&"boss_freed", Vector3.ZERO)
	var roar := _event(&"boss_freed")
	await _wait(0.3)
	get_tree().paused = true
	await _wait(0.2)
	var playing: AudioVoice = null
	for voice: AudioVoice in _pool().get(&"_voices"):
		if voice.event == roar:
			playing = voice
	var held := float(playing.player.call(&"get_playback_position")) if playing else -1.0
	Audio.play(&"ui_confirm")
	await _wait(0.3)
	_check("world sounds wait while paused", playing != null and absf(float(playing.player.call(&"get_playback_position")) - held) < 0.06)
	_check("interface sounds play while paused", _pool().count(_event(&"ui_confirm")) == 1)
	get_tree().paused = false
	await _wait(0.4)
	_check("world sounds carry on", playing != null and float(playing.player.call(&"get_playback_position")) > held + 0.1)


func _volumes() -> void:
	_section("volumes")
	var saved := {}
	for key: StringName in [&"volume_master", &"volume_music", &"volume_sfx", &"volume_ambience", &"volume_voice"]:
		saved[key] = Settings.get_value(key)
	for pair: Array in [[&"volume_master", &"Master"], [&"volume_music", &"Music"], [&"volume_sfx", &"SFX"], [&"volume_ambience", &"Environment"], [&"volume_voice", &"Voice"]]:
		var bus := AudioServer.get_bus_index(pair[1])
		Settings.set_value(pair[0], 1.0)
		var full := AudioServer.get_bus_volume_db(bus)
		Settings.set_value(pair[0], 0.5)
		_check("%s follows its setting" % pair[1], absf(full - AudioServer.get_bus_volume_db(bus) - 6.02) < 0.1)
	for key: StringName in saved:
		Settings.set_value(key, saved[key])
