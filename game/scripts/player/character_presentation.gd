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

var _tilt: float = 0.0


func _ready() -> void:
	player.character_changed.connect(_show_character)
	player.teleported.connect(reset_physics_interpolation)
	_show_character(player.character)


func _show_character(profile: CharacterProfile) -> void:
	for child in get_children():
		child.queue_free()
	if profile and profile.visual_scene:
		add_child(profile.visual_scene.instantiate())


func _physics_process(delta: float) -> void:
	_tilt = lerp_angle(_tilt, _target_tilt(), 1.0 - exp(-tilt_response * delta))
	# Tilt is measured from upright: 90 degrees is flat, head first.
	basis = Basis(Vector3.UP, player.facing_yaw) * Basis(Vector3.RIGHT, -_tilt)


func _target_tilt() -> float:
	var velocity := player.velocity
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	match player.get_state_id():
		MovementState.Id.GROUND:
			return deg_to_rad(ground_lean) * planar_speed / player.tuning.ground_sprint_speed
		MovementState.Id.SURFACE:
			return deg_to_rad(surface_tilt) * clampf(planar_speed / player.tuning.surface_speed, 0.0, 1.0)
		MovementState.Id.UNDERWATER:
			var elevation := atan2(velocity.y, planar_speed)
			return (PI / 2.0 - elevation) * smoothstep(0.5, 2.5, velocity.length())
	return 0.0
