class_name TargetDummy
extends StaticBody3D
## Records every hit it receives.

var hits: Array[HitInfo] = []


func setup(radius: float) -> void:
	collision_layer = 0b100
	add_to_group(&"targets")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	add_child(shape)


func get_aim_point() -> Vector3:
	return global_position


func receive_hit(hit: HitInfo) -> bool:
	hits.append(hit)
	return true
