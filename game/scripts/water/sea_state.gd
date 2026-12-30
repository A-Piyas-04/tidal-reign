@tool
class_name SeaState
extends Resource
## How rough the sea is. Assign one to [member WaterRegion.sea_state].
## Ready-made ones are in res://resources/environments/sea/.

## Highest crest above the still surface, in metres. Movement tuning expects 0.15.
@export_range(0.0, 2.0) var wave_height: float = 0.15
## Longest wave, crest to crest.
@export var wave_length: float = 16.0
@export var wave_speed: float = 2.4
## 1 is a gentle swell. Around 2 gives the narrow crests of a storm.
@export_range(1.0, 3.0) var crest_sharpness: float = 1.2
@export_range(0.0, 1.0) var ripple_strength: float = 0.17
## White water on the crests.
@export_range(0.0, 1.0) var crest_foam: float = 0.0
@export var shore_foam_width: float = 0.7
@export var absorption: Vector3 = Vector3(0.46, 0.105, 0.075)
@export var scatter_color: Color = Color(0.09, 0.44, 0.5)
