class_name AudioVoice
extends RefCounted
## One sound that is playing: its player, its event and what it follows.

var event: AudioEvent
var player: Node
var handle: int = 0
var started: float = 0.0
var pitch: float = 1.0
## Set by the game through set_loop; the voice glides towards it.
var wanted_volume: float = 1.0
var wanted_pitch: float = 1.0

var _volume: float = 0.0
var _loop_pitch: float = 1.0
var _fade: float = 1.0
var _fade_target: float = 1.0
var _fade_seconds: float = 0.0
var _follows: bool = false
var _target: Node3D


func follow(target: Node3D) -> void:
	_follows = true
	_target = target
	_move()


func fade_to(target: float, seconds: float, from: float = -1.0) -> void:
	if from >= 0.0:
		_fade = from
	_fade_target = target
	_fade_seconds = maxf(seconds, 0.001)


## Starts at the wanted volume and pitch instead of gliding from silence.
func settle() -> void:
	_volume = wanted_volume
	_loop_pitch = wanted_pitch
	_apply()


func is_ending() -> bool:
	return _fade_target <= 0.0


## Returns false once the voice has nothing more to play.
func advance(seconds: float) -> bool:
	if _follows:
		_move()
	if event.looping:
		_volume = lerpf(_volume, wanted_volume, 1.0 - exp(-14.0 * seconds))
		_loop_pitch = lerpf(_loop_pitch, wanted_pitch, 1.0 - exp(-10.0 * seconds))
	_fade = move_toward(_fade, _fade_target, seconds / maxf(_fade_seconds, 0.001))
	_apply()
	return is_playing() and (_fade > 0.0 or _fade_target > 0.0)


func is_playing() -> bool:
	return player.get(&"playing") or player.get(&"stream_paused")


func stop() -> void:
	player.call(&"stop")


func _move() -> void:
	if is_instance_valid(_target) and _target.is_inside_tree():
		(player as Node3D).global_position = _target.global_position
	elif event.looping and not is_ending():
		# What made the sound is gone, so the loop goes too.
		fade_to(0.0, 0.25)


func _apply() -> void:
	var volume := linear_to_db(maxf(_volume * sin(_fade * PI / 2.0), 0.00001))
	player.set(&"volume_db", event.volume_db + volume)
	player.set(&"pitch_scale", clampf(pitch * _loop_pitch, 0.05, 4.0))
