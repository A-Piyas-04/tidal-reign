class_name CharacterPresentation
extends Node3D
## Shows the selected character and poses it from gameplay state. It only reads
## the player; nothing here can change movement or collision.

@export var player: Player
## How quickly the body tilts between standing and swimming.
@export var tilt_response: float = 7.0
## Forward lean at ground sprint speed, in degrees.
@export var ground_lean: float = 9.0
## Body tilt while moving at the surface, in degrees.
@export var surface_tilt: float = 58.0
## Body tilt while attacking or aiming underwater, in degrees.
@export var aiming_tilt: float = 22.0

var visual: CharacterVisual

## How far the body follows the slope of a wave while surfing.
@export_range(0.0, 1.0) var wave_tilt: float = 0.75

var _tilt: float = 0.0
var _up: Vector3 = Vector3.UP
var _rest_height: float = 0.0
## 0 is fully shown, 1 leaves only the shadow.
var _hidden: float = 0.0
## Every mesh of the body and whether it casts a shadow by itself.
var _parts: Dictionary[GeometryInstance3D, GeometryInstance3D.ShadowCastingSetting] = {}


func _ready() -> void:
	_rest_height = position.y
	player.character_changed.connect(_show_character)
	player.teleported.connect(reset_physics_interpolation)
	Game.costume_changed.connect(_change_costume)
	_show_character(player.character)


func _show_character(profile: CharacterProfile) -> void:
	if visual:
		visual.queue_free()
	visual = null
	_parts.clear()
	_hidden = 0.0
	var look := Game.look(profile)
	if look:
		visual = look.instantiate() as CharacterVisual
		add_child(visual)
		for part: GeometryInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
			_parts[part] = part.cast_shadow


## Lets the view through the body when the camera has no room behind it: with
## the back to a wall it would otherwise fill the whole screen.
func hide_from_view(amount: float) -> void:
	if is_equal_approx(amount, _hidden):
		return
	_hidden = amount
	var is_gone := amount >= 1.0
	for part in _parts:
		part.transparency = 0.0 if is_gone else amount
		if _parts[part] != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if is_gone else _parts[part]
		else:
			part.visible = not is_gone


func _change_costume(hero: StringName) -> void:
	if player.character and player.character.id == hero:
		_show_character(player.character)


func _physics_process(delta: float) -> void:
	_tilt = lerp_angle(_tilt, _target_tilt(), 1.0 - exp(-tilt_response * delta))
	# Tilt is measured from upright: 90 degrees is flat, head first.
	_up = _up.lerp(_ground_up(), 1.0 - exp(-8.0 * delta)).normalized()
	var lean := Basis(Quaternion(Vector3.UP, _up)) if _up.y < 0.9999 else Basis.IDENTITY
	basis = lean * Basis(Vector3.UP, player.facing_yaw) * Basis(Vector3.RIGHT, -_tilt)
	# Stepping onto an edge moves the body at once; the figure follows smoothly.
	player.step_lift = lerpf(player.step_lift, 0.0, 1.0 - exp(-14.0 * delta))
	position.y = _rest_height - player.step_lift
	if visual:
		visual.stance = &"dive" if player.is_diving else player.stance
		if player.get_state_id() == MovementState.Id.SUPER_JUMP:
			visual.stance = &"super_rise" if player.is_rocketing() else &"super_charge"
		visual.set_motion(player.get_state_id(), player.velocity, player.is_sprinting, delta)


## Which way is up for the feet: the wave under a surfer, otherwise straight up.
func _ground_up() -> Vector3:
	if player.get_state_id() != MovementState.Id.SURF:
		return Vector3.UP
	var region := WaterRegion.find_at(player.global_position)
	return Vector3.UP.lerp(region.get_surface_normal(player.global_position, 1.4), wave_tilt).normalized() if region else Vector3.UP


func _target_tilt() -> float:
	var velocity := player.velocity
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if player.facing_override != Vector3.ZERO and player.get_state_id() == MovementState.Id.UNDERWATER:
		# Fighting underwater: stay upright enough to face the target.
		return deg_to_rad(aiming_tilt)
	if player.stance == &"vortex":
		return deg_to_rad(8.0)
	match player.get_state_id():
		MovementState.Id.AIR:
			if player.is_diving:
				return PI / 2.0 - atan2(velocity.y, planar_speed)
			if player.is_soaring():
				# Lies into the curve on the way up and stands up again to land.
				return deg_to_rad(38.0) * clampf(planar_speed / player.tuning.super_jump_run, 0.0, 1.0) * smoothstep(-12.0, 6.0, velocity.y)
		MovementState.Id.SUPER_JUMP:
			if player.is_rocketing():
				return PI / 2.0 - atan2(velocity.y, planar_speed)
			return deg_to_rad(48.0) * clampf(planar_speed / player.tuning.underwater_sprint_speed, 0.0, 1.0)
		MovementState.Id.GROUND:
			return deg_to_rad(ground_lean) * planar_speed / player.tuning.ground_sprint_speed
		MovementState.Id.SURFACE:
			return deg_to_rad(surface_tilt) * clampf(planar_speed / player.tuning.surface_speed, 0.0, 1.0)
		MovementState.Id.UNDERWATER, MovementState.Id.DASH, MovementState.Id.DISABLED:
			if player.water_depth < player.tuning.float_depth:
				return 0.0
			if player.get_state_id() == MovementState.Id.DASH and player.dash_way() != DashState.FORWARD:
				return deg_to_rad(aiming_tilt)
			var elevation := atan2(velocity.y, planar_speed)
			return (PI / 2.0 - elevation) * smoothstep(0.5, 2.5, velocity.length())
	return 0.0
