class_name WaveBar
extends ColorRect
## Water-filled gauge. Losses leave a pale trail that drains away.

const SHADER: Shader = preload("res://shaders/ui/wave_bar.gdshader")

@export var deep: Color = Color(0.03, 0.32, 0.55)
@export var bright: Color = Color(0.35, 0.9, 1.0)

var value: float = 1.0:
	set(new_value):
		new_value = clampf(new_value, 0.0, 1.0)
		if new_value < value:
			_trail_delay = 0.35
		value = new_value

var _shown: float = 1.0
var _trail: float = 1.0
var _trail_delay: float = 0.0
var _pulse: float = 0.0
var _material: ShaderMaterial


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material
	set_colors(deep, bright)
	resized.connect(_update_size)
	_update_size()


func set_colors(low: Color, high: Color) -> void:
	if _material:
		_material.set_shader_parameter(&"deep", low)
		_material.set_shader_parameter(&"bright", high)


## Shows a value at once, with no trail or easing.
func snap(to: float) -> void:
	value = to
	_shown = value
	_trail = value


func pulse() -> void:
	_pulse = 1.0


func _update_size() -> void:
	_material.set_shader_parameter(&"pixels", size)


func _process(delta: float) -> void:
	_shown = lerpf(_shown, value, 1.0 - exp(-16.0 * delta))
	_trail_delay -= delta
	if _trail_delay <= 0.0:
		_trail = maxf(move_toward(_trail, value, 0.55 * delta), _shown)
	_pulse = move_toward(_pulse, 0.0, delta * 3.0)
	_material.set_shader_parameter(&"value", _shown)
	_material.set_shader_parameter(&"trail", _trail)
	_material.set_shader_parameter(&"pulse", _pulse)
