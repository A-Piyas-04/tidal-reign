class_name EnemyVisual
extends Node3D
## Base for enemy bodies. Faces -Z, origin at the centre of the body.
## Subclasses animate; every method is safe to ignore.


const SHUDDER_TIME := 0.24

var _shudder: float = 0.0
var _shudder_left: float = 0.0
var _shudder_way: Vector3 = Vector3.ZERO
var _rest: Vector3 = Vector3.INF


## A blow landed: the body flashes, jerks away from it and trembles. [param strength]
## runs from 0 to 1.
func show_hit(push: Vector3, strength: float) -> void:
	if _rest == Vector3.INF:
		_rest = position
	_shudder = strength
	_shudder_left = SHUDDER_TIME
	var way := get_parent_node_3d().global_basis.inverse() * push
	_shudder_way = way.normalized() if way.length_squared() > 0.001 else Vector3.BACK
	_flash_body()


## Called every physics tick, whatever the enemy is doing.
func settle(delta: float) -> void:
	if _shudder_left <= 0.0:
		return
	_shudder_left = maxf(_shudder_left - delta, 0.0)
	var left := _shudder_left / SHUDDER_TIME
	position = _rest + _shudder_way * _shudder * left * (0.13 + 0.09 * sin(_shudder_left * 95.0))


func _flash_body() -> void:
	pass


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
