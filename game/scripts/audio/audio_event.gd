class_name AudioEvent
extends Resource
## One named sound: its variants and how it is played.
## An event called "<id>__<protagonist id>" replaces "<id>" while that hero is played.

@export var streams: Array[AudioStream] = []
@export var bus: StringName = &"SFX"
@export var volume_db: float = 0.0
## Random pitch either side of 1. Keep near zero for signature abilities.
@export_range(0.0, 0.3) var pitch_variation: float = 0.04
@export var looping: bool = false

@export_group("Position")
@export var positional: bool = true
## Distance at which the sound plays at full volume.
@export var unit_size: float = 8.0
@export var maximum_distance: float = 60.0

@export_group("Limits")
@export var maximum_voices: int = 4
## Minimum seconds between two starts of this event.
@export var cooldown: float = 0.03
## Higher priority sounds are kept when too many play at once.
@export var priority: int = 0

@export_group("Music and ambience")
## Continues from where it stopped instead of starting over.
@export var resumes: bool = false
## How much the place this ambience belongs to echoes (0 is open air).
@export_range(0.0, 1.0) var room_echo: float = 0.0
@export_range(0.0, 1.0) var room_size: float = 0.5

var _last_variant: int = -1


## A random variant, never the same one twice in a row.
func pick() -> AudioStream:
	if streams.is_empty():
		return null
	var index := randi() % streams.size()
	if index == _last_variant and streams.size() > 1:
		index = (index + 1 + randi() % (streams.size() - 1)) % streams.size()
	_last_variant = index
	var stream := streams[index]
	var vorbis := stream as AudioStreamOggVorbis
	if vorbis:
		vorbis.loop = looping
	return stream


func pick_pitch() -> float:
	return randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
