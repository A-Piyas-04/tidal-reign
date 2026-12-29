class_name Stamina
extends Node
## Stamina pool. It knows nothing about what spends it.

signal changed(current: float, maximum: float)
signal depleted
signal recovered

@export var tuning: StaminaTuning

var current: float = 0.0
var is_exhausted: bool = false

var _idle_time: float = 0.0
var _drained_this_tick: bool = false
var _was_draining: bool = false


func _ready() -> void:
	refill()


func refill() -> void:
	current = tuning.maximum
	is_exhausted = false
	changed.emit(current, tuning.maximum)


## Spends [param rate] points per second. Returns false if the action may not run.
func drain(rate: float, delta: float) -> bool:
	if is_exhausted or (not _was_draining and current < tuning.minimum_to_start):
		return false
	_drained_this_tick = true
	current = maxf(current - rate * delta, 0.0)
	changed.emit(current, tuning.maximum)
	if current <= 0.0:
		is_exhausted = true
		depleted.emit()
	return true


## Called by the player once per physics tick, after movement has run.
func tick(delta: float) -> void:
	_was_draining = _drained_this_tick
	_idle_time = 0.0 if _drained_this_tick else _idle_time + delta
	_drained_this_tick = false
	if _idle_time < tuning.regeneration_delay or current >= tuning.maximum:
		return
	current = minf(current + tuning.regeneration_rate * delta, tuning.maximum)
	changed.emit(current, tuning.maximum)
	if is_exhausted and current >= tuning.exhausted_recovery:
		is_exhausted = false
		recovered.emit()
