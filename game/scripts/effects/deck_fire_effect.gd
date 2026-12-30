class_name DeckFireEffect
extends Node3D
## A burning patch of oil or cargo, about 2 m wide and 3 m high. The origin is on
## the floor.
##
## set_strength(0-1) sets its size; 0 is out. When the origin goes under water it
## dies in a burst of steam and emits [signal went_out] (play the hiss there).
## It can be lit again with relight() once it is dry.

signal went_out

@export_range(0.0, 1.0) var strength: float = 1.0: set = set_strength
## Seconds to die once water reaches it.
@export var quench_time: float = 0.45
@export var flames: MeshInstance3D
@export var embers: GPUParticles3D
@export var smoke: GPUParticles3D
@export var steam: GPUParticles3D
@export var light: OmniLight3D

var _quenched: bool = false
var _shown: float = -1.0
var _light_energy: float = 0.0
var _flicker: float = 1.0
var _time: float = randf() * 100.0
var _next_look: float = randf() * 0.1


func _ready() -> void:
	_light_energy = light.light_energy
	_shown = strength
	_apply()


func set_strength(value: float) -> void:
	strength = clampf(value, 0.0, 1.0)


func relight() -> void:
	_quenched = false


func is_out() -> bool:
	return _quenched


func _process(delta: float) -> void:
	_time += delta
	_next_look -= delta
	if _next_look <= 0.0 and not _quenched and strength > 0.0:
		_next_look = 0.1
		if WaterRegion.depth_at(global_position) > 0.0:
			_quench()
	var goal := 0.0 if _quenched else strength
	_shown = move_toward(_shown, goal, delta / (quench_time if _quenched else 0.8))
	# Slow and quick wavering together; never a strobe.
	var wanted := 0.86 + 0.10 * sin(_time * 7.3) * sin(_time * 3.1) + 0.08 * sin(_time * 12.7 + 1.0)
	_flicker = lerpf(_flicker, wanted, 1.0 - exp(-delta * 14.0))
	_apply()


func _apply() -> void:
	var alight := _shown > 0.01
	flames.visible = alight
	flames.set_instance_shader_parameter(&"strength", _shown)
	embers.emitting = alight
	smoke.emitting = alight
	embers.amount_ratio = clampf(_shown, 0.1, 1.0)
	smoke.amount_ratio = clampf(_shown, 0.3, 1.0)
	light.visible = alight
	light.light_energy = _light_energy * _shown * _flicker


func _quench() -> void:
	_quenched = true
	steam.restart()
	steam.emitting = true
	went_out.emit()
