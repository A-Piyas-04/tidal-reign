class_name SovereignBody
extends SovereignVisual
## The leviathan's body: slow wing beats, a jaw, and the Crown with its pylons.

const EMBER := Color(1.0, 0.36, 0.08)
const WHITE_HOT := Color(1.0, 0.75, 0.5)

@export var material: ShaderMaterial
@export var model: Node3D
@export var crown_light: OmniLight3D
@export var mouth: Node3D
## Finished materials by the name they have in the model.
@export var paints: Dictionary[StringName, Material] = {}

var _skin: CreatureSkin
var _jaw: Node3D
var _pylons: Array[Node3D] = []
var _glow: StandardMaterial3D
var _open: float = 0.0
var _open_goal: float = 0.0
var _hold_open: float = 0.0
var _beat: float = 1.0
var _roll: float = 0.0
var _roll_goal: float = 0.0
var _exposed: float = 0.0
var _exposed_goal: float = 0.0
var _telegraph: float = 0.0
var _left: int = 3
var _time: float = 0.0
var _last_yaw: float = 0.0


func _ready() -> void:
	ModelPaint.apply(model, paints)
	_skin = CreatureSkin.new(model, material)
	_jaw = model.find_child("Jaw", true, false)
	for number in [1, 2, 3]:
		_pylons.append(model.find_child("Pylon%d" % number, true, false))
	for pylon in _pylons:
		var mesh := pylon as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if original and original.resource_name == "Core":
				if _glow == null:
					_glow = original.duplicate()
				mesh.set_surface_override_material(surface, _glow)


func set_motion(local_velocity: Vector3, delta: float) -> void:
	_time += delta
	var yaw := global_rotation.y
	var turn := clampf(angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), -1.0, 1.0)
	_last_yaw = yaw
	var speed := local_velocity.length()
	var stunned := _exposed_goal
	_beat = lerpf(_beat, lerpf(1.1 + speed * 0.11, 0.35, stunned), 1.0 - exp(-2.0 * delta))
	_skin.animate(_beat, lerpf(clampf(0.7 + speed * 0.02, 0.7, 1.25), 0.4, stunned), turn, delta)
	_roll = lerpf(_roll, _roll_goal - turn * 0.45, 1.0 - exp(-2.2 * delta))
	model.rotation = Vector3(-0.12 * stunned, 0.0, _roll)
	_hold_open -= delta
	var goal := 1.0 if _hold_open > 0.0 else _open_goal
	_open = lerpf(_open, goal, 1.0 - exp(-7.0 * delta))
	_jaw.rotation.x = -_open * 0.62 - sin(_time * 0.8) * 0.02
	_exposed = move_toward(_exposed, _exposed_goal, delta * 1.5)
	var flicker := 0.8 + 0.2 * sin(_time * 7.0) * sin(_time * 3.1)
	_glow.emission = EMBER.lerp(WHITE_HOT, _exposed)
	_glow.emission_energy_multiplier = (4.0 + _telegraph * 6.0 + _exposed * 12.0) * flicker
	crown_light.light_color = _glow.emission
	crown_light.light_energy = (2.5 + _telegraph * 3.0 + _exposed * 8.0) * flicker * (1.0 if _left > 0 else 0.0)


func set_telegraph(amount: float) -> void:
	_telegraph = amount
	_skin.set_telegraph(amount)


func set_exposed(on: bool) -> void:
	_exposed_goal = 1.0 if on else 0.0


func set_pylons(count: int) -> void:
	_left = count
	for i in _pylons.size():
		# The side pylons go first; the middle one is last.
		_pylons[i].visible = i < count


func play_action(id: StringName) -> void:
	_open_goal = 0.0
	_roll_goal = 0.0
	match id:
		&"roar":
			_hold_open = 1.8
		&"lunge_warn":
			_open_goal = 0.7
		&"lunge":
			_open_goal = 1.0
		&"bite":
			_hold_open = 0.0
		&"tail_warn":
			_roll_goal = 0.35
		&"orbs", &"beam_warn":
			_open_goal = 0.5
		&"beam":
			_open_goal = 1.0
		&"stunned":
			_hold_open = 0.8
			_skin.flash()
		&"hurt":
			_skin.flash()
		&"pylon_break":
			_hold_open = 2.0
			_skin.flash()


func get_mouth() -> Vector3:
	return mouth.global_position
