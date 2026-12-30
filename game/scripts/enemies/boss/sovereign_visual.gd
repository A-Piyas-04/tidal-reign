class_name SovereignVisual
extends Node3D
## Base for the Sovereign's body. Faces -Z, origin at the middle of the body.
## Subclasses animate; every method is safe to ignore.


## Called every physics tick with movement in the body's own space.
func set_motion(_local_velocity: Vector3, _delta: float) -> void:
	pass


## roar, lunge_warn, lunge, bite, tail_warn, tail, orbs, whirl, beam_warn, beam,
## stunned, recover, hurt, pylon_break, freed.
func play_action(_id: StringName) -> void:
	pass


## A blow landed somewhere on it.
func flash() -> void:
	pass


## Attack warning from 0 to 1.
func set_telegraph(_amount: float) -> void:
	pass


## Pylons left on the Crown, from 3 to 0.
func set_pylons(_count: int) -> void:
	pass


## Whether the Crown is exposed and takes extra damage.
func set_exposed(_on: bool) -> void:
	pass


## Wings laid back from 0 to 1, and the bend of the body (one over its radius).
func set_shape(_fold: float, _curl: float) -> void:
	pass


## The mouth, in world space.
func get_mouth() -> Vector3:
	return global_position - global_basis.z * 8.0
