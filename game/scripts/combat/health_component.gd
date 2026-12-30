class_name HealthComponent
extends Node
## Health pool for players, enemies and breakable objects.

signal changed(current: float, maximum: float)
signal damaged(hit: HitInfo)
signal died(hit: HitInfo)

@export var maximum: float = 100.0
## Damage multiplier for each hit category. Missing categories count as 1.
@export var resistances: Dictionary[StringName, float] = {}
## Seconds of immunity after a hit.
@export var grace_time: float = 0.0

var current: float = 0.0
var is_dead: bool = false
var invulnerable: bool = false

var _grace_left: float = 0.0


func _ready() -> void:
	reset()


func _physics_process(delta: float) -> void:
	_grace_left = maxf(_grace_left - delta, 0.0)


func reset() -> void:
	current = maximum
	is_dead = false
	_grace_left = 0.0
	changed.emit(current, maximum)


func apply(hit: HitInfo) -> bool:
	if is_dead or invulnerable or _grace_left > 0.0:
		return false
	_grace_left = grace_time
	current = maxf(current - hit.damage * resistances.get(hit.category, 1.0), 0.0)
	changed.emit(current, maximum)
	damaged.emit(hit)
	if current <= 0.0:
		is_dead = true
		died.emit(hit)
	return true


func heal(amount: float) -> void:
	if is_dead:
		return
	current = minf(current + amount, maximum)
	changed.emit(current, maximum)


func fraction() -> float:
	return current / maximum
