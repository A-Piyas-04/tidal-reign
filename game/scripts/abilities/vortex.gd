class_name Vortex
extends Ability
## Raises a whirlpool around the player, who is its eye and carries it along.
## It needs water below: under water, on the surface, or high above it on a
## bridge. It runs beside the other abilities, so the player can fight inside
## it. Pressing the button again ends it early with the same burst.

const FIELD := "res://scenes/abilities/vortex_field.tscn"

## From the closing gesture to the burst.
@export var burst_delay: float = 0.28
## The water still carries the player this long after the burst.
@export var afterglow: float = 0.35

# Loaded at the start for the same reason as in HydroShot.
var _field_scene: PackedScene
var _field: VortexField
var _closing: float = 0.0
var _is_closing: bool = false


func _ready() -> void:
	_field_scene = load(FIELD)


func denial_reason() -> StringName:
	var reason := super()
	if reason == &"" and not player.has_water_below():
		return &"no_water"
	return reason


## Ends the vortex early, with its burst.
func close() -> void:
	if is_active and _has_released and not _is_closing:
		_is_closing = true
		_closing = burst_delay
		player.stance = &"vortex_end"
		controller.animate(&"vortex_end")


## Seconds of whirlpool left, for the HUD.
func time_left() -> float:
	return maxf(definition.startup + definition.duration - _elapsed, 0.0) if is_active else 0.0


func _on_start() -> void:
	_is_closing = false
	controller.animate(&"vortex_cast")
	Audio.play(&"vortex_cast", player)
	var opening := player.global_position + Vector3.UP * maxf(player.water_depth, 0.0) if not player.is_submerged() else player.global_position
	Fx.spawn(&"vortex_open", opening)


func _on_release() -> void:
	player.stance = &"vortex"
	_field = _field_scene.instantiate()
	player.get_parent().add_child(_field)
	_field.begin(player, definition)
	Fx.shake(0.3)


func _on_tick(delta: float) -> void:
	if not _has_released:
		return
	if _is_closing:
		_closing -= delta
		if _closing <= 0.0:
			_burst()
		if _closing <= -afterglow:
			end()
	elif _elapsed >= definition.startup + definition.duration or not player.has_water_below():
		close()


func _is_done() -> bool:
	return false


func _on_end() -> void:
	player.stance = &""
	_burst()


func _burst() -> void:
	if is_instance_valid(_field):
		_field.burst()
	_field = null
