class_name OneShotEffect
extends Node3D
## A pooled effect made of particles, [EffectShape] meshes and [EffectFlash] lights.
## Fx calls [method restart]; the effect emits [signal finished] when it is over.
##
## Parts with the metadata "medium" only play in the air ("air") or under water ("water").

signal finished

## Seconds until every part has faded.
@export var duration: float = 1.5
## Plays once when added to a scene on its own.
@export var autoplay: bool = false

## Deeper than this counts as under water. Splashes lie on the surface itself.
const UNDER := 0.7

var _age: float = 0.0
var _parts: Array[Node] = []
var _particles: Array[GPUParticles3D] = []


func _ready() -> void:
	for child in find_children("*", "", true, false):
		if child is GPUParticles3D:
			_particles.append(child)
		elif child.has_method(&"show_age"):
			_parts.append(child)
	set_process(false)
	_show(INF)
	if autoplay:
		restart()


func restart() -> void:
	_age = 0.0
	visible = true
	var size := global_basis.get_scale().y
	var medium := "water" if WaterRegion.depth_at(global_position) > UNDER else "air"
	for particles in _particles:
		var fits: bool = particles.get_meta(&"medium", medium) == medium
		particles.visible = fits
		particles.emitting = fits
		if fits:
			particles.set_instance_shader_parameter(&"size_scale", size)
			particles.restart()
			particles.emitting = true
	for part in _parts:
		part.set(&"wanted", part.get_meta(&"medium", medium) == medium)
	_show(0.0)
	set_process(true)


func _process(delta: float) -> void:
	_age += delta
	_show(_age)
	if _age >= duration:
		set_process(false)
		finished.emit()


func _show(age: float) -> void:
	for part in _parts:
		part.call(&"show_age", age)
