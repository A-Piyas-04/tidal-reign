class_name TendrilEffect
extends Node3D
## A rope of water from the hero's hand to whatever is held.
##
## set_endpoints(a, b): both points in the world; call it every tick. The rope
## shoots out from a the first time. set_slack(metres) lets it hang.
## Its own position does not matter, so it can be added anywhere in the level.

@export var reach_time: float = 0.2
## Seconds in which the water falls back once it lets go.
@export var fall_time: float = 0.22
@export var rope: MeshInstance3D
## Water wrapped round the target.
@export var grip: Node3D
@export var drops: GPUParticles3D
## Spray where it holds the target.
@export var splash: GPUParticles3D
@export var light: OmniLight3D

var _from: Vector3
var _to: Vector3
var _shown_from: Vector3
var _shown_to: Vector3
var _slack: float = 0.0
var _age: float = 0.0
var _has_ends: bool = false
var _sag: float = 0.0
var _gone: float = 0.0
var _is_loose: bool = false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	visible = false


func set_endpoints(a: Vector3, b: Vector3) -> void:
	_from = a
	_to = b
	if not _has_ends:
		_has_ends = true
		_shown_from = a
		_shown_to = b
		visible = true


func set_slack(metres: float) -> void:
	_slack = metres


## Lets go: the rope runs back to the hand and is gone.
func let_go() -> void:
	if _is_loose:
		return
	_is_loose = true
	if not _has_ends:
		queue_free()


## Calls arrive at the physics rate, so follow them smoothly at the frame rate.
func _process(delta: float) -> void:
	if not _has_ends:
		return
	_age += delta
	var follow := 1.0 - exp(-delta * 45.0)
	_shown_from = _shown_from.lerp(_from, follow)
	_shown_to = _shown_to.lerp(_to, follow)
	var grown := clampf(_age / reach_time, 0.0, 1.0)
	# Shoots out fast and arrives softly.
	grown = maxf(1.0 - pow(1.0 - grown, 2.2), 0.02)
	_sag = lerpf(_sag, _slack, 1.0 - exp(-delta * 7.0))
	if _is_loose:
		_gone += delta / fall_time
		grown *= 1.0 - smoothstep(0.0, 1.0, _gone)
		_sag += delta * 3.0
		if _gone >= 1.0:
			queue_free()
			return
	var middle := (_shown_from + _shown_to) * 0.5
	var span := (_shown_to - _shown_from).abs() + Vector3.ONE * (2.0 + _sag * 2.0)
	rope.global_position = middle
	rope.custom_aabb = AABB(-span * 0.5, span)
	rope.set_instance_shader_parameter(&"from_point", _shown_from)
	rope.set_instance_shader_parameter(&"to_point", _shown_to)
	rope.set_instance_shader_parameter(&"sag", _sag + 0.05)
	rope.set_instance_shader_parameter(&"amount", grown)
	grip.global_position = _shown_to
	grip.visible = grown >= 0.99
	grip.rotate_y(delta * 5.0)
	splash.global_position = _shown_to
	splash.emitting = grown >= 0.99
	drops.global_position = middle
	drops.emitting = grown >= 0.99
	(drops.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.05, 0.05, _shown_from.distance_to(_shown_to) * 0.5)
	if not _shown_from.is_equal_approx(_shown_to) and absf((_shown_to - _shown_from).normalized().y) < 0.99:
		drops.look_at(_shown_to)
	light.global_position = _shown_to
	light.light_energy = 1.6 * grown
