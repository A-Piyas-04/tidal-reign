class_name ResonanceShrine
extends Node3D
## An old carved shrine with a crystal floating over it.
##
## Set [member active] or call [method wake] and [method sleep]. The crystal node is
## called "Crystal", so an AbilityShrine can hide it when its power is taken.

@export var active: bool = true:
	set(value):
		active = value
		if is_node_ready():
			_fade(1.0 if active else 0.08)
@export var bob_height: float = 0.12
@export var turn_speed: float = 0.35

var _level: float = 1.0
var _time: float = 0.0
var _tween: Tween

@onready var _crystal: MeshInstance3D = $Crystal
@onready var _base: MeshInstance3D = $Base/Mesh
@onready var _light: OmniLight3D = $Light
@onready var _light_energy: float = _light.light_energy
@onready var _rest: float = _crystal.position.y


func _ready() -> void:
	_show(1.0 if active else 0.08)


func _process(delta: float) -> void:
	_time += delta * _level
	_crystal.position.y = _rest + sin(_time * 1.3) * bob_height
	_crystal.rotation.y = _time * turn_speed


func wake() -> void:
	active = true


func sleep() -> void:
	active = false


func _fade(level: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_show, _level, level, 0.9)


func _show(level: float) -> void:
	_level = level
	_crystal.set_instance_shader_parameter(&"charge", level)
	_base.set_instance_shader_parameter(&"power", level)
	_light.light_energy = _light_energy * level
