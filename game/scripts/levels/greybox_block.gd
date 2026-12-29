@tool
class_name GreyboxBlock
extends StaticBody3D
## Prototype building block: one box with matching mesh and collision.
## For blockout only, never for final art.

const MATERIAL: ShaderMaterial = preload("res://resources/materials/greybox.tres")

@export var size: Vector3 = Vector3.ONE:
	set(value):
		size = value
		_rebuild()
@export var color: Color = Color(0.55, 0.58, 0.6):
	set(value):
		color = value
		_rebuild()

var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_shape = CollisionShape3D.new()
	add_child(_mesh)
	add_child(_shape)
	_rebuild()


func _rebuild() -> void:
	if _mesh == null:
		return
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	_mesh.material_override = MATERIAL
	_mesh.set_instance_shader_parameter(&"base_color", color)
	var collision := BoxShape3D.new()
	collision.size = size
	_shape.shape = collision
