class_name FloatingProp
extends Node3D
## Rides the waves: buoys, wreckage, drifting crates.

@export var lift: float = 0.0
## How far apart the points are that tilt it. Larger floats tilt less.
@export var reach: float = 1.2
@export var follow: float = 4.0
@export var active_distance: float = 160.0

var _yaw: float


func _ready() -> void:
	_yaw = rotation.y


func _physics_process(delta: float) -> void:
	if is_instance_valid(Game.player) and global_position.distance_to(Game.player.global_position) > active_distance:
		return
	var water := WaterRegion.find_at(global_position)
	if water == null:
		return
	var weight := 1.0 - exp(-follow * delta)
	global_position.y = lerpf(global_position.y, water.get_surface_height(global_position) + lift, weight)
	var up := water.get_surface_normal(global_position, reach)
	var size := scale
	var goal := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _yaw)
	basis = Basis(basis.orthonormalized().get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), weight)).scaled_local(size)
