class_name RazorfinVisual
extends EnemyVisual
## The razorfin's body: a tail beat that follows its speed, a spine that bends
## and rolls into every turn, and jaws that gape before a charge and snap shut.

## Roll into a full-rate turn, in radians.
@export var bank_angle: float = 0.95
## Sharpest bend of the spine, one over its radius in metres.
@export var sharpest_bend: float = 0.5

@export var material: ShaderMaterial
@export var model: Node3D

const FULL_TURN := 2.4
const GAPE := 0.62
const SNAP_TIME := 0.4

var _skin: CreatureSkin
var _jaw: Node3D
var _open: float = 0.0
var _warning: float = 0.0
var _charge_left: float = 0.0
var _snap_left: float = 0.0
var _last_yaw: float = 0.0
var _turn: float = 0.0
var _bend: float = 0.0
var _coil_side: float = 1.0
var _is_dead: bool = false


func _ready() -> void:
	_skin = CreatureSkin.new(model, material)
	_jaw = model.find_child("Jaw", true, false)
	_last_yaw = global_rotation.y


func set_motion(local_velocity: Vector3, delta: float) -> void:
	var yaw := global_rotation.y
	var rate := angle_difference(_last_yaw, yaw) / maxf(delta, 0.001)
	_last_yaw = yaw
	var speed := local_velocity.length()
	_turn = lerpf(_turn, clampf(rate / FULL_TURN, -1.2, 1.2), 1.0 - exp(-7.0 * delta))
	_charge_left = maxf(_charge_left - delta, 0.0)
	_snap_left = maxf(_snap_left - delta, 0.0)
	_bend_spine(rate, speed, delta)
	_beat_tail(speed, delta)
	var shake := sin(_snap_left * 42.0) * _snap_left / SNAP_TIME
	model.rotation.z = lerpf(model.rotation.z, _turn * bank_angle, 1.0 - exp(-6.0 * delta))
	model.rotation.y = shake * 0.22
	_work_jaw(delta)


func _flash_body() -> void:
	_skin.flash()


func set_telegraph(amount: float) -> void:
	if amount > 0.0 and _warning <= 0.0:
		_coil_side = 1.0 if _bend >= 0.0 else -1.0
	_warning = amount
	_skin.set_telegraph(amount)


func play_action(id: StringName) -> void:
	match id:
		&"attack":
			_charge_left = 0.7
		&"bite":
			_charge_left = 0.0
			_snap_left = SNAP_TIME
		&"hit", &"stagger":
			_skin.flash()
		&"death":
			_is_dead = true
			_skin.flash()
			_skin.die()
			set_telegraph(0.0)


## The body lies along the curve it swims. Before a charge it winds up instead.
func _bend_spine(rate: float, speed: float, delta: float) -> void:
	var goal := clampf(-rate / clampf(speed, 3.0, 8.0) * 1.15, -sharpest_bend, sharpest_bend)
	if _warning > 0.0:
		goal = _coil_side * sharpest_bend * 1.1 * smoothstep(0.1, 0.85, _warning)
	elif _charge_left > 0.0:
		goal = 0.0
	if _is_dead:
		goal = 0.12
	_bend = lerpf(_bend, goal, 1.0 - exp(-(14.0 if _charge_left > 0.0 else 6.0) * delta))
	_skin.set_shape(0.0, _bend)


func _beat_tail(speed: float, delta: float) -> void:
	var beat := 3.2 + speed * 1.35
	var power := clampf(0.5 + speed * 0.07, 0.5, 1.45)
	if _warning > 0.0:
		# Held still, then trembling just before it lets go.
		beat = lerpf(4.0, 24.0, smoothstep(0.65, 1.0, _warning))
		power = 0.35
	elif _charge_left > 0.0:
		beat = 27.0
		power = 1.5
	_skin.animate(beat, power, 0.0, delta)


func _work_jaw(delta: float) -> void:
	var goal := GAPE * smoothstep(0.0, 0.8, _warning)
	var pace := 9.0
	if _charge_left > 0.0:
		goal = GAPE * 1.25
		pace = 16.0
	if _snap_left > 0.0:
		goal = 0.0
		pace = 45.0
	_open = lerpf(_open, goal, 1.0 - exp(-pace * delta))
	if _jaw:
		_jaw.rotation.x = -_open
