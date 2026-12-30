extends Node3D
## Lit turntable for judging a creature: a new angle every second.

const ANGLES: Array[float] = [35.0, 90.0, 0.0, 200.0]

@export var distance: float = 5.0
@export var height: float = 1.0

var _time: float = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var index := int(_time) % ANGLES.size()
	var angle := deg_to_rad(ANGLES[index])
	var camera: Camera3D = $Camera
	camera.look_at_from_position(Vector3(sin(angle) * distance, height, -cos(angle) * distance), Vector3.ZERO)
	$Subject.set_motion(Vector3(0.0, 0.0, -6.0), delta)
	$Subject.set_telegraph(1.0 if index == 2 else 0.0)
