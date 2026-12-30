class_name DroneVisual
extends EnemyVisual
## The sentinel's shell: thruster pods lean into movement, the eye brightens
## before a shot, and hits knock it about.

const CALM := Color(1.0, 0.42, 0.12)
const ANGRY := Color(1.0, 0.1, 0.03)

@export var model: Node3D
@export var eye_light: OmniLight3D
## Finished materials by the name they have in the model.
@export var paints: Dictionary[StringName, Material] = {}

## Pitch of the shell and its eye, in radians. Up is positive.
var tip: float = 0.0

var _pods: Array[Node3D] = []
var _lens: Node3D
var _glow: StandardMaterial3D
var _telegraph: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _recoil: float = 0.0
var _flash: float = 0.0
var _lean: Vector3 = Vector3.ZERO
var _is_dead: bool = false
var _time: float = randf() * 10.0


func _ready() -> void:
	ModelPaint.apply(model, paints)
	for number in [1, 2, 3]:
		_pods.append(model.find_child("Pod%d" % number, true, false))
	_lens = model.find_child("Lens", true, false)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if original and original.resource_name == "Lens":
				if _glow == null:
					_glow = original.duplicate()
				mesh.set_surface_override_material(surface, _glow)


func set_motion(local_velocity: Vector3, delta: float) -> void:
	_time += delta
	var lean := local_velocity.limit_length(8.0) * 0.045
	_knock = _knock.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-9.0 * delta))
	var goal := Vector3(lean.z, 0.0, -lean.x) + _knock
	_lean = _lean.lerp(goal, 1.0 - exp(-6.0 * delta))
	if _is_dead:
		tip = lerpf(tip, 0.0, 1.0 - exp(-3.0 * delta))
	model.rotation = _lean + Vector3(tip, 0.0, 0.0)
	model.position = Vector3(0.0, sin(_time * 1.7) * 0.05, 0.0) + Vector3(0.0, 0.0, _recoil).rotated(Vector3.RIGHT, tip)
	for i in _pods.size():
		_pods[i].rotation.x = lerpf(_pods[i].rotation.x, clampf(local_velocity.z * 0.09, -0.7, 0.7), 1.0 - exp(-8.0 * delta))
		_pods[i].rotation.y = lerpf(_pods[i].rotation.y, clampf(-local_velocity.x * 0.09, -0.7, 0.7), 1.0 - exp(-8.0 * delta))
	var flicker := 0.0 if _is_dead and randf() < 0.6 else 1.0
	var power := (2.0 + sin(_time * 3.0) * 0.4 + _telegraph * 9.0) * flicker
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	power += _flash * 14.0
	_glow.emission = CALM.lerp(ANGRY, _telegraph).lerp(Color(1.0, 0.9, 0.8), _flash)
	_glow.emission_energy_multiplier = power
	_lens.scale = Vector3.ONE * (1.0 + _telegraph * 0.22)
	eye_light.light_color = _glow.emission
	eye_light.light_energy = power * 0.25


func _flash_body() -> void:
	_flash = 1.0
	if _knock.length() < 0.2:
		_knock = Vector3(randf_range(-0.25, 0.25), 0.0, randf_range(-0.25, 0.25))


func set_telegraph(amount: float) -> void:
	_telegraph = amount


func play_action(id: StringName) -> void:
	match id:
		&"fire":
			_recoil = 0.3
		&"hit":
			_knock = Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		&"stagger":
			_knock = Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.9, 0.9))
		&"death":
			_is_dead = true
			_knock = Vector3(1.2, 0.0, 1.0)


func get_muzzle() -> Vector3:
	return model.global_transform * Vector3(0.0, -0.42, -0.75)
