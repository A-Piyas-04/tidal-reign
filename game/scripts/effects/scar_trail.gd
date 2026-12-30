class_name ScarTrail
extends Node3D
## Glowing scars burnt into rock. They cool from white to red and go out.

@export var glow: Texture2D
@export var size: float = 2.6
## A new scar is made after the strike has moved this far.
@export var gap: float = 0.7
@export var cooling: float = 3.2
@export var count: int = 18
@export var hot: Color = Color(1.0, 0.62, 0.45)
@export var cold: Color = Color(0.75, 0.05, 0.12)

var _marks: Array[Decal] = []
var _ages: Array[float] = []
var _next: int = 0
var _last: Vector3 = Vector3.INF


func _ready() -> void:
	top_level = true
	for i in count:
		var mark := Decal.new()
		mark.texture_albedo = glow
		mark.texture_emission = glow
		mark.size = Vector3(size, 1.6, size)
		mark.cull_mask = 1
		mark.visible = false
		add_child(mark)
		_marks.append(mark)
		_ages.append(cooling)
	set_process(false)


func mark(at: Vector3, normal: Vector3) -> void:
	if at.distance_to(_last) < gap:
		return
	_last = at
	var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	var turn := Basis(side, normal, side.cross(normal)).rotated(normal, randf() * TAU)
	_marks[_next].global_transform = Transform3D(turn, at)
	_marks[_next].visible = true
	_ages[_next] = 0.0
	_next = (_next + 1) % count
	set_process(true)


func _process(delta: float) -> void:
	var is_busy := false
	for i in count:
		if not _marks[i].visible:
			continue
		_ages[i] += delta
		var left := 1.0 - _ages[i] / cooling
		_marks[i].visible = left > 0.0
		if left > 0.0:
			is_busy = true
			_marks[i].emission_energy = 9.0 * left * left * left
			_marks[i].modulate = Color(cold.lerp(hot, left * left), minf(left * 1.6, 1.0))
			_marks[i].albedo_mix = 0.0
	set_process(is_busy)
