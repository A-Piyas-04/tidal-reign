class_name RockingPlatform
extends AnimatableBody3D
## A ship's hull riding the swell. Put the deck's collision shapes under it, and
## the player is carried along. [method sink] ends it.

signal sunk

## Shown when the ship starts to sink: fires, sparks, foam.
@export var disaster: Node3D

@export var roll_degrees: float = 4.0
@export var pitch_degrees: float = 2.0
@export var heave: float = 0.4
@export var period: float = 9.0
## Constant list added as the ship takes damage.
@export var list_degrees: float = 0.0
@export var sink_seconds: float = 26.0
@export var sink_depth: float = 30.0
@export var sink_roll_degrees: float = 24.0

var _time: float = 0.0
var _rest: Transform3D
var _sinking: float = 0.0
var _is_sinking: bool = false
var _alarm: int = 0
var _list_goal: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	# The parts mounted on the hull follow it only when it is moved directly.
	sync_to_physics = false
	_rest = transform
	if disaster:
		disaster.hide()
		disaster.process_mode = Node.PROCESS_MODE_DISABLED


func sink() -> void:
	if _is_sinking:
		return
	_is_sinking = true
	Audio.play(&"metal_groan", self)
	Fx.shake(0.9)
	_alarm = Audio.start_loop(&"alarm_loop", self)
	if disaster:
		disaster.show()
		disaster.process_mode = Node.PROCESS_MODE_INHERIT


## Leans the ship over [param seconds]. Called through a mission step's node.
func lean_more() -> void:
	_list_goal += 3.0
	create_tween().tween_property(self, "list_degrees", _list_goal, 3.0).set_trans(Tween.TRANS_SINE)
	Audio.play(&"metal_groan", self)


func _physics_process(delta: float) -> void:
	_time += delta
	if _is_sinking and _sinking < 1.0:
		_sinking = minf(_sinking + delta / sink_seconds, 1.0)
		if _sinking >= 1.0:
			Audio.stop_loop(_alarm, 3.0)
			sunk.emit()
	var phase := _time * TAU / period
	var eased := _sinking * _sinking
	var roll := deg_to_rad(sin(phase) * roll_degrees * (1.0 - _sinking) + list_degrees + eased * sink_roll_degrees)
	var pitch := deg_to_rad(sin(phase * 0.71 + 1.0) * pitch_degrees * (1.0 - _sinking) + eased * 11.0)
	var offset := Vector3.UP * (sin(phase * 0.83) * heave - eased * sink_depth)
	transform = Transform3D(_rest.basis * Basis.from_euler(Vector3(pitch, 0.0, roll)), _rest.origin + offset)


func _exit_tree() -> void:
	Audio.stop_loop(_alarm)
