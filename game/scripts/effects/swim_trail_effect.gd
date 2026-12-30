class_name SwimTrailEffect
extends Node3D
## Bubbles and ribbons of disturbed water behind a fast swimmer. Parent it to the
## presentation node (feet at the origin, front is -Z).
##
## It reads its own speed; set_strength(0-1) overrides that. stop() lets the last
## bubbles fade and then frees the effect, which looks better than freeing it.

@export var full_speed: float = 11.0
@export var ribbons: Array[MeshInstance3D] = []
@export var bubbles: Array[GPUParticles3D] = []

var _amount: float = 0.0
var _fixed: float = -1.0
var _last: Vector3


func _ready() -> void:
	_last = global_position
	_apply()


func set_strength(value: float) -> void:
	_fixed = clampf(value, 0.0, 1.0)


func stop() -> void:
	if not is_inside_tree():
		queue_free()
		return
	_fixed = 0.0
	for each in bubbles:
		each.emitting = false
	get_tree().create_timer(1.6).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	# Hit-stop can halt time completely.
	if delta <= 0.0:
		return
	var goal := _fixed
	if goal < 0.0:
		goal = clampf((global_position - _last).length() / delta / full_speed, 0.0, 1.0)
	_last = global_position
	_amount = lerpf(_amount, goal, 1.0 - exp(-delta * 5.0))
	_apply()


func _apply() -> void:
	for ribbon in ribbons:
		ribbon.visible = _amount > 0.1
		ribbon.set_instance_shader_parameter(&"amount", _amount)
	for each in bubbles:
		each.amount_ratio = clampf(_amount, 0.05, 1.0)
