class_name RunningMachine
extends Node3D
## Keeps a machine turning and humming.

@export var wheel: Node3D
@export var turns_per_second: float = 0.35
@export var sound: StringName = &"pump_loop"

var _loop: int = 0


func _ready() -> void:
	_loop = Audio.start_loop(sound, self)
	if wheel:
		wheel.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if wheel:
		wheel.rotate_object_local(Vector3.UP, TAU * turns_per_second * delta)


func _exit_tree() -> void:
	Audio.stop_loop(_loop)
