class_name BreakableTarget
extends StaticBody3D
## Something the mission wants destroyed: a resonance crystal, the transmitter.
## Works as a SIGNAL mission target.

signal completed

@export var hits_health: float = 10.0
## Hit categories that count. Empty accepts all of them.
@export var accepts: Array[StringName] = []
@export var enabled: bool = true
@export var break_effect: StringName = &"crystal_shatter"
@export var break_sound: StringName = &"crystal_shatter"
@export var effect_scale: float = 1.0
@export var aim_offset: Vector3 = Vector3.ZERO
## Hidden once broken.
@export var intact: Node3D
## Shown once broken.
@export var broken: Node3D
@export var armored: bool = false

var _left: float = 0.0
var _is_broken: bool = false


func _ready() -> void:
	_left = hits_health
	collision_layer = 0b1000001
	if broken:
		broken.hide()
	if intact:
		# The model's own bodies would swallow the hits, and stay behind once it is broken.
		for body: CollisionObject3D in intact.find_children("*", "CollisionObject3D", true, false):
			body.collision_layer = 0
	if armored:
		add_to_group(&"armored")
	set_enabled(enabled)


func set_enabled(on: bool) -> void:
	enabled = on
	if on and not _is_broken:
		add_to_group(&"targets")
	elif is_in_group(&"targets"):
		remove_from_group(&"targets")


func enable() -> void:
	set_enabled(true)


func get_aim_point() -> Vector3:
	return to_global(aim_offset)


func receive_hit(hit: HitInfo) -> bool:
	if _is_broken or not enabled or (not accepts.is_empty() and not accepts.has(hit.category)):
		return false
	_left -= hit.damage
	if _left <= 0.0:
		_break()
	return true


func restore_completed() -> void:
	_show_broken()


func _break() -> void:
	_show_broken()
	Fx.spawn(break_effect, get_aim_point(), Vector3.UP, effect_scale)
	Audio.play(break_sound, get_aim_point())
	completed.emit()


func _show_broken() -> void:
	_is_broken = true
	if is_in_group(&"targets"):
		remove_from_group(&"targets")
	set_deferred(&"collision_layer", 0)
	if intact:
		intact.hide()
	if broken:
		broken.show()
