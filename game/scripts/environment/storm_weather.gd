class_name StormWeather
extends Node3D
## Rain around the camera and lightning. Child of a storm lighting scene.
## [signal struck] fires with each flash so the level can play thunder.

signal struck(delay_seconds: float)

@export var rain_amount: float = 1.0:
	set(value):
		rain_amount = value
		if _rain_material:
			_rain_material.set_shader_parameter(&"amount", value)
@export var lightning: bool = true
@export var shortest_pause: float = 5.0
@export var longest_pause: float = 14.0
@export var wind: Vector2 = Vector2(5.0, 2.0)

@onready var _flash_light: DirectionalLight3D = $FlashLight

var _rain_material: ShaderMaterial
var _rain: MeshInstance3D
var _wait: float = 3.0
var _flash_age: float = 9.0
var _time: float = 0.0


func _ready() -> void:
	process_priority = 101
	_flash_light.visible = false
	_rain_material = ShaderMaterial.new()
	_rain_material.shader = preload("res://shaders/environment/rain.gdshader")
	_rain_material.set_shader_parameter(&"amount", rain_amount)
	_rain_material.set_shader_parameter(&"wind", wind)
	_rain = MeshInstance3D.new()
	_rain.mesh = UnderwaterView._mote_mesh(3500)
	_rain.material_override = _rain_material
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rain)


## Lightning now. Levels can call it to mark a story beat.
func strike(heading_degrees: float = randf_range(-180.0, 180.0)) -> void:
	_flash_age = 0.0
	_flash_light.rotation = Vector3(-0.6, deg_to_rad(heading_degrees), 0.0)
	var sky := _sky()
	if sky:
		sky.set_shader_parameter(&"flash_direction", _flash_light.global_basis.z)
	var delay := randf_range(0.4, 2.4)
	struck.emit(delay)
	get_tree().create_timer(delay, false).timeout.connect(func() -> void: Audio.play(&"thunder"))


func _process(delta: float) -> void:
	_time += delta
	_rain_material.set_shader_parameter(&"rain_time", _time)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_rain.global_position = camera.global_position
		_rain.visible = WaterRegion.depth_at(camera.global_position) <= 0.0
	_wait -= delta
	if lightning and _wait <= 0.0:
		_wait = randf_range(shortest_pause, longest_pause)
		strike()
	_flash_age += delta
	# Two quick pulses with a slow tail, well under three flashes a second.
	var flash := exp(-_flash_age * 9.0) + 0.7 * exp(-pow((_flash_age - 0.22) * 11.0, 2.0)) + 0.25 * exp(-_flash_age * 2.6)
	flash = flash if _flash_age < 2.0 else 0.0
	_flash_light.visible = flash > 0.01
	_flash_light.light_energy = flash * 1.6
	var sky := _sky()
	if sky:
		sky.set_shader_parameter(&"flash", flash)


func _sky() -> ShaderMaterial:
	var lighting := get_parent() as LevelLighting
	return lighting.get_sky_material() if lighting else null
