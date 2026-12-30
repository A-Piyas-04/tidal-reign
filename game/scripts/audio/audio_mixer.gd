class_name AudioMixer
extends RefCounted
## Bus volumes and effects: player settings, the underwater sound, room echo and ducking under speech.

const DUCK_DB: Dictionary[StringName, float] = {&"Music": -9.0, &"Environment": -5.0, &"Underwater": -5.0, &"World": -2.5}
const OPEN_CUTOFF := 20500.0
## How far each bus closes when the camera is under water.
const UNDERWATER_CUTOFF: Dictionary[StringName, float] = {&"World": 1700.0, &"Environment": 480.0, &"Music": 4200.0}
const PAUSE_DB := -7.0
## How far music and surroundings step back for an enormous blow.
const HUSH_DB: Dictionary[StringName, float] = {&"Music": -13.0, &"Environment": -9.0, &"Underwater": -9.0}

var _underwater: float = 0.0
var _underwater_target: float = 0.0
var _duck: float = 0.0
var _duck_target: float = 0.0
var _pause: float = 0.0
var _hush: float = 0.0
var _hush_depth: float = 0.0
var _hush_left: float = 0.0
var _echo: float = 0.0
var _echo_target: float = 0.0
var _room: float = 0.5
var _user: Dictionary[StringName, float] = {}


func read_settings() -> void:
	_user = {
		&"Master": _setting(&"volume_master"),
		&"Music": _setting(&"volume_music"),
		&"SFX": _setting(&"volume_sfx"),
		&"Environment": _setting(&"volume_ambience"),
		&"Underwater": _setting(&"volume_ambience"),
		&"Voice": _setting(&"volume_voice"),
	}
	_apply()


func set_underwater(on: bool) -> void:
	_underwater_target = 1.0 if on else 0.0


func is_underwater() -> bool:
	return _underwater_target > 0.5


func set_speaking(on: bool) -> void:
	_duck_target = 1.0 if on else 0.0


## Lets a blow stand alone for a moment. [param depth] is 0 to 1.
func hush(seconds: float, depth: float) -> void:
	_hush_left = maxf(_hush_left, seconds)
	_hush_depth = maxf(_hush_depth, clampf(depth, 0.0, 1.0))


func set_room(echo: float, size: float) -> void:
	_echo_target = echo
	if echo > 0.0:
		_room = size


func advance(seconds: float, paused: bool) -> void:
	_underwater = move_toward(_underwater, _underwater_target, seconds / 0.3)
	_duck = move_toward(_duck, _duck_target, seconds / (0.25 if _duck_target > _duck else 0.9))
	_pause = move_toward(_pause, 1.0 if paused else 0.0, seconds / 0.3)
	_hush_left -= seconds
	if _hush_left <= 0.0:
		_hush_depth = 0.0
	_hush = move_toward(_hush, _hush_depth, seconds / (0.05 if _hush_depth > _hush else 1.1))
	_echo = move_toward(_echo, _echo_target, seconds / 1.5)
	_apply()


func _apply() -> void:
	var smooth := smoothstep(0.0, 1.0, _underwater)
	var ducking := smoothstep(0.0, 1.0, _duck)
	for bus in _user:
		var volume: float = linear_to_db(maxf(_user[bus], 0.00001)) + DUCK_DB.get(bus, 0.0) * ducking + HUSH_DB.get(bus, 0.0) * _hush
		match bus:
			&"Music":
				volume += PAUSE_DB * _pause
			&"Environment":
				volume += PAUSE_DB * _pause - 7.0 * smooth
			&"Underwater":
				# Only a hint of the deep is heard from above the surface.
				volume += PAUSE_DB * _pause - 16.0 * (1.0 - smooth)
		_set_volume(bus, volume)
	_set_volume(&"World", DUCK_DB[&"World"] * ducking)
	for bus in UNDERWATER_CUTOFF:
		var index := AudioServer.get_bus_index(bus)
		var filter := _effect(index, "AudioEffectLowPassFilter")
		if filter >= 0:
			var low_pass: AudioEffectLowPassFilter = AudioServer.get_bus_effect(index, filter)
			low_pass.cutoff_hz = OPEN_CUTOFF * pow(UNDERWATER_CUTOFF[bus] / OPEN_CUTOFF, smooth)
			AudioServer.set_bus_effect_enabled(index, filter, smooth > 0.001)
	_apply_reverb(smooth)


func _apply_reverb(smooth: float) -> void:
	var index := AudioServer.get_bus_index(&"World")
	var slot := _effect(index, "AudioEffectReverb")
	if slot < 0:
		return
	var reverb: AudioEffectReverb = AudioServer.get_bus_effect(index, slot)
	var wet := maxf(_echo * 0.4, 0.2 * smooth)
	reverb.wet = wet
	reverb.dry = 1.0 - wet * 0.35
	reverb.room_size = lerpf(_room, 0.75, smooth)
	reverb.damping = lerpf(0.45, 0.85, smooth)
	AudioServer.set_bus_effect_enabled(index, slot, wet > 0.004)


func _set_volume(bus: StringName, volume_db: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, volume_db)


func _effect(bus_index: int, type: String) -> int:
	if bus_index >= 0:
		for i in AudioServer.get_bus_effect_count(bus_index):
			if AudioServer.get_bus_effect(bus_index, i).is_class(type):
				return i
	return -1


func _setting(key: StringName) -> float:
	return clampf(float(Settings.get_value(key)), 0.0, 1.0)
