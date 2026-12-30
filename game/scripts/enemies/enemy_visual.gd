class_name EnemyVisual
extends Node3D
## Base for enemy bodies. Faces -Z, origin at the centre of the body.
## Subclasses animate; every method is safe to ignore.


## Called every physics tick with movement in the enemy's own space.
func set_motion(_local_velocity: Vector3, _delta: float) -> void:
	pass


## One-shots: alert, attack, fire, hit, stagger, death.
func play_action(_id: StringName) -> void:
	pass


## Attack warning from 0 (calm) to 1 (about to strike).
func set_telegraph(_amount: float) -> void:
	pass


## Where attacks come from, in world space.
func get_muzzle() -> Vector3:
	return global_position - global_basis.z * 0.6
