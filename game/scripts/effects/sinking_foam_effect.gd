class_name SinkingFoamEffect
extends Node3D
## A wide field of boiling white water, as a ship goes down. Put it anywhere over
## the spot: it finds the sea by itself and rides on its waves.
##
## [member radius] is in metres. set_strength(0-1) fades it in and out.

@export var radius: float = 14.0: set = set_radius
@export_range(0.0, 1.0) var strength: float = 1.0: set = set_strength
## Spouts of spray a second at full strength.
@export var spouts: float = 7.0
@export var field: MeshInstance3D
@export var spray: GPUParticles3D
@export var bubbles: GPUParticles3D

var _material: ShaderMaterial
var _region: WaterRegion
var _next: float = 0.0


func _ready() -> void:
	# After WaterRegion (100), so both show the same moment of the waves.
	process_priority = 101
	_material = field.material_override.duplicate()
	field.material_override = _material
	bubbles.process_material = bubbles.process_material.duplicate()
	set_radius(radius)


func set_radius(metres: float) -> void:
	radius = metres
	if _material:
		_material.set_shader_parameter(&"radius", radius)
		field.custom_aabb = AABB(Vector3(-radius, -3.0, -radius), Vector3(radius * 2.0, 6.0, radius * 2.0))
		(bubbles.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(radius * 0.7, 3.0, radius * 0.7)


func set_strength(value: float) -> void:
	strength = clampf(value, 0.0, 1.0)


func _process(delta: float) -> void:
	if not is_instance_valid(_region):
		_region = WaterRegion.find_at(global_position)
	field.visible = _region != null and strength > 0.01
	var camera := get_viewport().get_camera_3d()
	var watched_from_below := camera != null and WaterRegion.depth_at(camera.global_position) > 0.0
	bubbles.emitting = field.visible and watched_from_below
	if not field.visible:
		return
	field.global_position = Vector3(global_position.x, _region.global_position.y, global_position.z)
	bubbles.global_position = field.global_position + Vector3.DOWN * 5.0
	bubbles.amount_ratio = clampf(strength, 0.05, 1.0)
	field.set_instance_shader_parameter(&"strength", strength)
	_region.share_waves(_material)
	_next -= delta * spouts * strength
	while _next < 0.0:
		_next += randf_range(0.5, 1.5)
		_spout()


func _spout() -> void:
	var out := Vector2.from_angle(randf() * TAU) * radius * 0.72 * sqrt(randf()) * (0.5 + 0.5 * strength)
	var at := global_position + Vector3(out.x, 0.0, out.y)
	at.y = _region.get_surface_height(at)
	spray.emit_particle(Transform3D(Basis.IDENTITY, at), Vector3.ZERO, Color.WHITE, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION)
