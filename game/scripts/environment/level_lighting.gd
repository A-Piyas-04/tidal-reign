@tool
class_name LevelLighting
extends Node3D
## Sky, fog and sun for a level, as one scene to instance. Turn
## [member sun_heading] to place the sun: light, sky picture and sea all follow.

## Compass direction the sunlight comes from, in degrees around the vertical axis.
@export_range(-180.0, 180.0) var sun_heading: float = 180.0:
	set(value):
		sun_heading = value
		_aim()
@export_range(-10.0, 90.0) var sun_elevation: float = 20.0:
	set(value):
		sun_elevation = value
		_aim()
## Where the sun sits in the sky picture, from 0 to 1 across. Printed by make_skies.py.
@export var picture_sun: float = 0.6

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = get_node_or_null(^"Sun")


func _ready() -> void:
	_aim()


## The sky's material, or null when the level has no visible sky.
func get_sky_material() -> ShaderMaterial:
	var environment := world_environment.environment
	return environment.sky.sky_material as ShaderMaterial if environment.sky else null


func _aim() -> void:
	if not is_node_ready() or sun == null:
		return
	sun.rotation = Vector3(-deg_to_rad(sun_elevation), deg_to_rad(sun_heading), 0.0)
	var sky := get_sky_material()
	if sky:
		sky.set_shader_parameter(&"rotation", fposmod(picture_sun - 1.0 + sun_heading / 360.0, 1.0))
