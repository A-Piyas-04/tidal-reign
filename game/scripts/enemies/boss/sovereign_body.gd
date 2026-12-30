class_name SovereignBody
extends SovereignVisual
## The leviathan's body: slow wing beats, a jaw, and the Crown with its pylons.

const EMBER := Color(1.0, 0.36, 0.08)
const WHITE_HOT := Color(1.0, 0.75, 0.5)
## From the first warning of the whirlpool to its end.
const WHIRL_TIME := 9.0

@export var material: ShaderMaterial
@export var model: Node3D
@export var crown_light: OmniLight3D
## A soft halo that makes the Crown visible from far away.
@export var crown_glow: Node3D
@export var maelstrom: Node3D
@export var mouth: Node3D
## Finished materials by the name they have in the model.
@export var paints: Dictionary[StringName, Material] = {}

var _skin: CreatureSkin
var _jaw: Node3D
var _crown: MeshInstance3D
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
var _whirl_left: float = 0.0
var _whirl: float = 0.0
var _shed: Array[_Shed] = []


## A part of the Crown that broke off and is sinking.
class _Shed:
	var part: Node3D
	var velocity: Vector3
	var spin: Vector3
	var floor_height: float


func _ready() -> void:
	ModelPaint.apply(model, paints)
	_skin = CreatureSkin.new(model, material)
	_jaw = model.find_child("Jaw", true, false)
	_crown = model.find_child("Crown", true, false)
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
	_skin.animate(_beat, lerpf(clampf(0.7 + speed * 0.02, 0.7, 1.25), 0.4, stunned), 0.0, delta)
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
	crown_glow.visible = _left > 0
	crown_glow.scale = Vector3.ONE * (1.0 + _telegraph * 0.35 + _exposed * 0.6) * (0.55 + _left * 0.15)
	_stir_water(delta)
	_sink_parts(delta)


func _stir_water(delta: float) -> void:
	_whirl_left -= delta
	_whirl = move_toward(_whirl, 1.0 if _whirl_left > 0.0 else 0.0, delta * 0.6)
	maelstrom.visible = _whirl > 0.0
	if not maelstrom.visible:
		return
	# It stands on the floor below the body.
	maelstrom.global_position = global_position + Vector3.DOWN * 9.0
	for sheet: GeometryInstance3D in maelstrom.find_children("Sheet*", "GeometryInstance3D", true, false):
		sheet.set_instance_shader_parameter(&"amount", _whirl)
	(maelstrom.get_node("Bubbles") as GPUParticles3D).amount_ratio = _whirl


func _sink_parts(delta: float) -> void:
	for shed in _shed:
		var place := shed.part.global_position
		if place.y <= shed.floor_height:
			continue
		shed.velocity = shed.velocity.lerp(Vector3.DOWN * 5.0, 1.0 - exp(-1.1 * delta))
		shed.part.global_position = place + shed.velocity * delta
		shed.part.rotation += shed.spin * delta
		if shed.part.global_position.y <= shed.floor_height:
			Fx.spawn(&"debris_impact", shed.part.global_position, Vector3.UP, 0.8)
			Audio.play(&"metal_groan", shed.part.global_position)


func set_shape(fold: float, curl: float) -> void:
	_skin.set_shape(fold, curl)


func set_telegraph(amount: float) -> void:
	_telegraph = amount
	_skin.set_telegraph(amount)


func set_exposed(on: bool) -> void:
	_exposed_goal = 1.0 if on else 0.0


func set_pylons(count: int) -> void:
	_left = count
	for i in _pylons.size():
		# The side pylons go first; the middle one is last.
		_keep(_pylons[i], i < count)
	# With the last pylon gone the whole Crown lets go.
	_keep(_crown, count > 0)


## Shows a part of the Crown, or breaks it off if the creature is already moving.
func _keep(part: MeshInstance3D, on: bool) -> void:
	var breaks := part.visible and not on and _time > 0.0
	part.visible = on
	if not breaks:
		return
	var shed := _Shed.new()
	shed.part = part.duplicate()
	shed.part.top_level = true
	shed.part.visible = true
	add_child(shed.part)
	shed.part.global_transform = part.global_transform
	for surface in part.mesh.get_surface_count():
		if part.get_surface_override_material(surface) == _glow:
			(shed.part as MeshInstance3D).set_surface_override_material(surface, paints[&"Steel"])
	var out := (part.global_position - global_position).slide(global_basis.z) * 0.8
	shed.velocity = out + Vector3(randf_range(-2, 2), 4.0, randf_range(-2, 2))
	shed.spin = Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 0.6), randf_range(-1.2, 1.2))
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 60.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	shed.floor_height = (hit["position"].y if hit else global_position.y - 60.0) + 0.5
	_shed.append(shed)


func play_action(id: StringName) -> void:
	_open_goal = 0.0
	_roll_goal = 0.0
	if id not in [&"hurt", &"bite"]:
		_whirl_left = WHIRL_TIME if id == &"whirl" else 0.0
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


func flash() -> void:
	_skin.flash()


func get_mouth() -> Vector3:
	return mouth.global_position
