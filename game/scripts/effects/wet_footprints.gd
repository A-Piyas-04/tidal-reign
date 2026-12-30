class_name WetFootprints
extends Node3D
## Wet marks that dry out on the ground. One scene serves the whole level: add it
## once and call step() for every footfall after the hero leaves the water.
##
## step(point, forward, left, wetness): point is on the ground, forward is where
## the foot points, left chooses the foot, wetness (0-1) sets how dark it starts.
## They never appear on water. clear() removes them all.

@export var drying_time: float = 9.0
@export var length: float = 0.3
@export var albedo: Texture2D
@export var orm: Texture2D
@export_range(4, 48) var most: int = 24

var _prints: Array[Decal] = []
var _wetness: PackedFloat32Array = []
var _next: int = 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in most:
		var decal := Decal.new()
		decal.size = Vector3(length * 0.45, 0.25, length)
		decal.texture_albedo = albedo
		decal.texture_orm = orm
		decal.normal_fade = 0.4
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 18.0
		decal.distance_fade_length = 6.0
		decal.visible = false
		add_child(decal)
		_prints.append(decal)
		_wetness.append(0.0)


func step(point: Vector3, forward: Vector3, left: bool, wetness: float = 1.0) -> void:
	var flat := Vector3(forward.x, 0.0, forward.z).normalized()
	if flat == Vector3.ZERO or wetness <= 0.02:
		return
	var decal := _prints[_next]
	var side := flat.cross(Vector3.UP) * (-0.09 if left else 0.09)
	decal.global_transform = Transform3D(Basis.looking_at(flat), point + side)
	_wetness[_next] = wetness
	_next = (_next + 1) % most


func clear() -> void:
	_wetness.fill(0.0)


func _process(delta: float) -> void:
	for i in most:
		_wetness[i] = maxf(_wetness[i] - delta / drying_time, 0.0)
		_prints[i].visible = _wetness[i] > 0.0
		_prints[i].albedo_mix = 0.75 * smoothstep(0.0, 0.7, _wetness[i])
		_prints[i].modulate.a = smoothstep(0.0, 0.7, _wetness[i])
