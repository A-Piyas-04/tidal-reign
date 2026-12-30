class_name WaterWake
extends Node3D
## Leaves a foam wake wherever this node crosses the water surface. Put it on the
## player, a boat or a creature. It does nothing above or well below the surface.
##
## strength scales the foam (0 turns it off). width is the hull or body width.

@export var width: float = 0.8
@export_range(0.0, 2.0) var strength: float = 0.7
## Faster than this gives the full wake.
@export var full_speed: float = 8.0
## How far from the surface it still leaves a mark.
@export var reach: float = 1.2
## Arms that spread outwards behind a fast mover.
@export var arms: bool = true

var _last: Vector3
var _travelled: float = 0.0
var _idle: float = 0.0


func _ready() -> void:
	_last = global_position


func _physics_process(delta: float) -> void:
	# Hit-stop can halt time completely.
	if delta <= 0.0:
		return
	var moved := global_position - _last
	_last = global_position
	if strength <= 0.0 or moved.length() > 4.0:
		return
	var under := WaterRegion.depth_at(global_position)
	if under == -INF or absf(under) > reach:
		return
	var flat := Vector2(moved.x, moved.z)
	var speed := flat.length() / delta
	var closeness := 1.0 - absf(under) / reach * 0.5
	_travelled += flat.length()
	_idle += delta
	if speed < 0.5:
		if _idle > 0.9:
			_idle = 0.0
			WaterRegion.disturb(global_position, width * 1.3, 0.22 * strength * closeness)
		return
	if _travelled < maxf(width * 0.45, 0.35):
		return
	_travelled = 0.0
	var power := clampf(speed / full_speed, 0.15, 1.0) * strength * closeness
	WaterRegion.disturb(global_position, width * 0.9, power)
	if arms and speed > full_speed * 0.35:
		var side := Vector2(-flat.y, flat.x).normalized()
		for direction: float in [-1.0, 1.0]:
			var out := side * direction
			var point := global_position + Vector3(out.x, 0.0, out.y) * width * 0.5
			WaterRegion.disturb(point, width * 0.6, power * 0.75, out * speed * 0.22)
