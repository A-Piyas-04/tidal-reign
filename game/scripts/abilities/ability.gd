class_name Ability
extends Node
## Lifecycle shared by every ability: startup, release, active time, recovery.
## Subclasses override the underscore methods. An ability never touches UI or
## saves; it emits signals and the controller passes them on.

signal started
signal released
signal finished

@export var definition: AbilityDefinition

var player: Player
var controller: AbilityController
var is_active: bool = false
var cooldown_left: float = 0.0

var _elapsed: float = 0.0
var _has_released: bool = false


func can_activate() -> bool:
	return denial_reason() == &""


## Why the ability cannot be used now: locked, cooldown, stamina, or empty.
func denial_reason() -> StringName:
	if not Game.is_unlocked(definition.id):
		return &"locked"
	if is_active or cooldown_left > 0.0:
		return &"cooldown"
	if not player.stamina.can_spend(definition.stamina_cost):
		return &"stamina"
	return &""


func activate() -> void:
	if definition.stamina_cost > 0.0:
		player.stamina.spend(definition.stamina_cost)
	is_active = true
	_elapsed = 0.0
	_has_released = false
	_on_start()
	started.emit()


func tick(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	if not is_active:
		return
	_elapsed += delta
	if not _has_released and _elapsed >= _startup():
		_has_released = true
		_on_release()
		released.emit()
	if is_active:
		_on_tick(delta)
	if is_active and _is_done():
		end()


## Ends the ability early or on time. Always leaves it on cooldown.
func end() -> void:
	if not is_active:
		return
	is_active = false
	cooldown_left = definition.cooldown
	_on_end()
	finished.emit()


func _is_done() -> bool:
	return _elapsed >= _startup() + definition.active + _recovery()


func _startup() -> float:
	return definition.startup


func _recovery() -> float:
	return definition.recovery


func _on_start() -> void:
	pass


func _on_release() -> void:
	pass


func _on_tick(_delta: float) -> void:
	pass


func _on_end() -> void:
	pass
