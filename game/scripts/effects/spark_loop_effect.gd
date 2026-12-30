class_name SparkLoopEffect
extends Node3D
## Broken electrics that spit sparks at uneven moments, upwards from the origin.
## Turn the node to aim them. [member active] switches it on and off, and
## [signal sparked] fires with every burst (for the sound).
##
## Bursts are always at least 0.4 s apart, so the light never flashes three times
## in one second. Under water it stays quiet.

signal sparked

const LEAST_GAP := 0.4

@export var active: bool = true
@export_range(0.4, 10.0) var shortest_gap: float = 0.5
@export_range(0.4, 10.0) var longest_gap: float = 2.8
@export var sparks: Array[GPUParticles3D] = []
@export var flash: EffectFlash

var _wait: float = 0.0
var _age: float = 10.0


func _ready() -> void:
	_wait = randf_range(0.1, longest_gap)
	flash.show_age(_age)


func _process(delta: float) -> void:
	_age += delta
	flash.show_age(_age)
	_wait -= delta
	if _wait > 0.0:
		return
	# Mostly quick spitting, now and then a long silence.
	_wait = maxf(lerpf(shortest_gap, longest_gap, pow(randf(), 2.0)), LEAST_GAP)
	if active and WaterRegion.depth_at(global_position) <= 0.0:
		_spit()


func _spit() -> void:
	_age = 0.0
	flash.peak = randf_range(1.6, 3.0)
	for each in sparks:
		each.amount_ratio = randf_range(0.35, 1.0)
		each.restart()
		each.emitting = true
	sparked.emit()
