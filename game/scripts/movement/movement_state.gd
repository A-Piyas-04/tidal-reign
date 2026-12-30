class_name MovementState
extends RefCounted
## One way of moving. A state decides when it ends and how velocity changes.

enum Id { GROUND, AIR, SURFACE, UNDERWATER, SURF, DASH, DISABLED, SUPER_JUMP }

var id: Id
var player: Player
var tuning: MovementTuning


func _init(owner: Player, state_id: Id) -> void:
	player = owner
	tuning = owner.tuning
	id = state_id


func enter(_previous: Id) -> void:
	pass


## Checked once per tick, before [method physics_update].
func next_state() -> Id:
	return id


func physics_update(_delta: float) -> void:
	pass


## Surfing is free: no stamina, however tired the player is.
func _wants_surf() -> bool:
	return player.input.sprint_held and player.input.move != Vector2.ZERO


func _planar_velocity() -> Vector3:
	return Vector3(player.velocity.x, 0.0, player.velocity.z)


func _set_planar_velocity(value: Vector3) -> void:
	player.velocity.x = value.x
	player.velocity.z = value.z


func _can_dive() -> bool:
	return not player.test_move(player.global_transform, Vector3.DOWN * tuning.dive_clearance)
