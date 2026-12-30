class_name Boss
extends Node3D
## What every boss shares: phases that end at fixed amounts of health, openings in
## which it takes more damage, and attacks that can be sent back at it.

signal phase_changed(number: int)
signal opened
signal freed

## Sent back attacks count together when they arrive within this many seconds.
const COUNTER_MEMORY := 6.0

@export var health: HealthComponent
## The share of health at which each phase ends.
@export var phase_floors: Array[float] = [0.66, 0.33, 0.0]

@export_group("Openings")
## Extra damage taken while stunned.
@export var stunned_multiplier: float = 1.6
@export var stun_time: float = 5.0
## How long it is stunned by its own attacks coming back, and how many that takes.
@export var countered_time: float = 3.6
@export var counters_needed: int = 2

var phase: int = 1

var _counters: int = 0
var _last_counter: int = 0


## Wakes the boss and starts the fight. A later phase can be set for tests.
func begin(_start_phase: int = 1) -> void:
	pass


func is_vulnerable() -> bool:
	return true


func is_open() -> bool:
	return false


## Leaves it open to attack for a while.
func stagger(_seconds: float) -> void:
	pass


## Where an attack that is sent back should strike it.
func get_counter_point() -> Vector3:
	return global_position


func take_hit(hit: HitInfo, multiplier: float, on_weak_point: bool) -> bool:
	if not is_vulnerable():
		return false
	var amount := hit.damage * multiplier * (stunned_multiplier if is_open() else 1.0)
	# A phase always ends exactly at its own limit.
	amount = minf(amount, health.current - phase_floor(phase))
	health.apply(HitInfo.create(amount, hit.category, hit.position, Vector3.ZERO, hit.source))
	_on_struck(on_weak_point)
	if phase < phase_floors.size() and health.current <= phase_floor(phase) + 0.01:
		_end_phase()
	return true


## One of its own attacks came back. [param weight] says how many it counts for.
func take_counter(damage: float, at: Vector3, weight: int = 1) -> void:
	if not is_vulnerable():
		return
	var now := Engine.get_physics_frames()
	if now - _last_counter > int(COUNTER_MEMORY * Engine.physics_ticks_per_second):
		_counters = 0
	_last_counter = now
	_counters += weight
	Impact.quake(at, 0.7)
	var before := phase
	take_hit(HitInfo.create(damage, &"counter", at, Vector3.ZERO, Game.player), 1.0, true)
	if _counters >= counters_needed and phase == before and is_vulnerable() and not is_open():
		_counters = 0
		stagger(countered_time)


func phase_floor(number: int) -> float:
	return health.maximum * phase_floors[number - 1]


## Reacts to damage that was done.
func _on_struck(_on_weak_point: bool) -> void:
	pass


## Called when the health of the present phase is used up. The last phase ends with
## the health itself.
func _end_phase() -> void:
	pass


func hurt_player(damage: float, push: Vector3, stagger_time: float) -> void:
	Game.player.receive_hit(HitInfo.create(damage, &"boss", Game.player.get_aim_point(), push, self, stagger_time))
