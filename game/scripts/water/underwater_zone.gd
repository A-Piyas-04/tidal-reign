@tool
class_name UnderwaterZone
extends Node3D
## A box of water with its own [UnderwaterLook], such as a cave inside a reef.
## The view fades between looks as the camera moves. Smaller zones win.

@export var size: Vector3 = Vector3(20.0, 10.0, 20.0)
@export var look: UnderwaterLook

static var _zones: Array[UnderwaterZone] = []


static func look_at_point(point: Vector3) -> UnderwaterLook:
	var best: UnderwaterZone = null
	for zone in _zones:
		var local := (zone.global_transform.affine_inverse() * point).abs()
		var half := zone.size * 0.5
		if zone.look and local.x <= half.x and local.y <= half.y and local.z <= half.z:
			if best == null or zone.size.length_squared() < best.size.length_squared():
				best = zone
	return best.look if best else null


func _enter_tree() -> void:
	_zones.append(self)


func _exit_tree() -> void:
	_zones.erase(self)
