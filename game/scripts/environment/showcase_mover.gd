class_name ShowcaseMover
extends Node3D
## Carries its children round a circle on the water. For showcase scenes only.

@export var radius: float = 9.0
@export var speed: float = 8.0
@export var centre: Vector3 = Vector3(6.0, 0.0, -22.0)

var _angle: float = 0.0


func _physics_process(delta: float) -> void:
	_angle += speed / radius * delta
	var place := centre + Vector3(cos(_angle), 0.0, sin(_angle)) * radius
	var region := WaterRegion.find_at(place)
	if region:
		place.y = region.get_surface_height(place)
	global_position = place
	rotation.y = -_angle
