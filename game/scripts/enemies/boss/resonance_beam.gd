class_name ResonanceBeam
extends Node3D
## Sweeping beam that pulses. The gaps between pulses, and the pillars, are safe.

const LENGTH := 90.0

@export var warning_line: MeshInstance3D
@export var beam: MeshInstance3D
@export var radius: float = 1.1
@export var damage: float = 18.0
@export var pulse_on: float = 0.85
@export var pulse_off: float = 0.6

var is_firing: bool = false
var source: Node3D

var _time: float = 0.0
var _hit_this_pulse: bool = false


func start_warning() -> void:
	show()
	is_firing = false
	warning_line.show()
	beam.hide()


func start_firing() -> void:
	is_firing = true
	_time = 0.0
	_hit_this_pulse = false
	warning_line.show()


func stop() -> void:
	is_firing = false
	hide()


## Aims the beam. Call every physics tick while it is visible.
func aim(from: Vector3, direction: Vector3, delta: float) -> void:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * LENGTH, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = hit["position"] if hit else query.to
	var length := maxf(from.distance_to(end), 0.1)
	global_transform = Transform3D(Basis.looking_at(direction).scaled_local(Vector3(1.0, 1.0, length)), from.lerp(end, 0.5))
	if not is_firing:
		return
	_time += delta
	var in_pulse := fmod(_time, pulse_on + pulse_off) < pulse_on
	if in_pulse and not beam.visible:
		_hit_this_pulse = false
	beam.visible = in_pulse
	var player := Game.player
	if not in_pulse or _hit_this_pulse or not is_instance_valid(player):
		return
	var nearest := Geometry3D.get_closest_point_to_segment(player.get_aim_point(), from, end)
	if nearest.distance_to(player.get_aim_point()) < radius + 0.35:
		_hit_this_pulse = true
		player.receive_hit(HitInfo.create(damage, &"boss", nearest, direction * 7.0, source, 0.3))
