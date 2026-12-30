class_name CreatureSkin
extends RefCounted
## Puts the living-skin material on a creature model and drives its swimming.

const IVORY: Material = preload("res://resources/materials/creatures/ivory.tres")

var phase: float = 0.0
var _meshes: Array[GeometryInstance3D] = []
var _hurt: float = 0.0
var _turn: float = 0.0
var _life: float = 1.0
var _dying: bool = false


func _init(root: Node, material: ShaderMaterial) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var has_skin := false
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface)
			if original and original.resource_name == "Skin":
				mesh.set_surface_override_material(surface, material)
				has_skin = true
			elif original and original.resource_name == "Hard":
				mesh.set_surface_override_material(surface, IVORY)
		if has_skin:
			mesh.extra_cull_margin = 1.0
			_meshes.append(mesh)
	phase = randf() * TAU


## [param beat] is how fast the tail beats, [param power] how far it swings.
func animate(beat: float, power: float, turn: float, delta: float) -> void:
	phase += beat * delta
	_hurt = move_toward(_hurt, 0.0, delta * 4.0)
	_turn = lerpf(_turn, turn, 1.0 - exp(-5.0 * delta))
	if _dying:
		_life = move_toward(_life, 0.0, delta * 0.6)
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(&"swim_phase", phase)
		mesh.set_instance_shader_parameter(&"swim_power", power * _life)
		mesh.set_instance_shader_parameter(&"turn", _turn)
		mesh.set_instance_shader_parameter(&"hurt", _hurt)
		mesh.set_instance_shader_parameter(&"life", _life)


## Fins laid back from 0 to 1, and the bend of the body (one over its radius).
func set_shape(fold: float, curl: float) -> void:
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(&"fold", fold)
		mesh.set_instance_shader_parameter(&"curl", curl)


func set_telegraph(amount: float) -> void:
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(&"telegraph", amount)


func flash() -> void:
	_hurt = 1.0


func die() -> void:
	_dying = true
