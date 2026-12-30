class_name SurfWakeEffect
extends Node3D
## Spray and foam round the hero while surfing. Parent it to the presentation
## node; its origin is on the water at the feet, its front is -Z. Freeing it ends the wake.
##
## It reads its own speed and turning. These override that:
## set_speed(metres a second), set_turn(radians a second, positive to the left) and
## set_lean(-1 to 1, positive to the left). The outside of a turn throws more water.
## burst(strength) splashes water up all round the hero for about a second.

const SPLASH_TIME := 0.7

@export var full_speed: float = 14.0
## Left, then right.
@export var fins: Array[MeshInstance3D] = []
## The two lobes of the high tail of water at full speed.
@export var tails: Array[MeshInstance3D] = []
## Two for the left side, then two for the right.
@export var sprays: Array[GPUParticles3D] = []
## Play only when the tail stands.
@export var tail_sprays: Array[GPUParticles3D] = []
@export var drops: GPUParticles3D
## Play during a burst.
@export var splashes: Array[GPUParticles3D] = []
@export var wake: WaterWake

var _amount: float = 0.0
var _fixed_speed: float = -1.0
var _fixed_turn: float = INF
var _lean: float = 0.0
var _turn: float = 0.0
var _splash: float = 0.0
var _splash_strength: float = 0.0
var _last: Vector3
var _last_yaw: float = 0.0


func _ready() -> void:
	_last = global_position
	_last_yaw = global_rotation.y
	_apply()


func set_speed(value: float) -> void:
	_fixed_speed = maxf(value, 0.0)


func set_turn(value: float) -> void:
	_fixed_turn = value


func set_lean(value: float) -> void:
	_lean = clampf(value, -1.0, 1.0)


func burst(strength: float) -> void:
	# A weaker one does not cut a strong one short.
	_splash_strength = maxf(clampf(strength, 0.0, 1.0), _splash_strength if _splash > 0.3 else 0.0)
	_splash = 1.0
	for splash in splashes:
		splash.amount_ratio = lerpf(0.35, 1.0, _splash_strength)


func _physics_process(delta: float) -> void:
	# Hit-stop can halt time completely.
	if delta <= 0.0:
		return
	var moved := global_position - _last
	_last = global_position
	var speed := _fixed_speed if _fixed_speed >= 0.0 else Vector2(moved.x, moved.z).length() / delta
	_amount = lerpf(_amount, clampf(speed / full_speed, 0.0, 1.0), 1.0 - exp(-delta * 7.0))
	var yaw_rate := angle_difference(_last_yaw, global_rotation.y) / delta
	_last_yaw = global_rotation.y
	if _fixed_turn != INF:
		yaw_rate = _fixed_turn
	var turn := clampf(clampf(yaw_rate / 2.6, -1.0, 1.0) * 0.6 + _lean * 0.6, -1.0, 1.0)
	_turn = lerpf(_turn, turn, 1.0 - exp(-delta * 7.0))
	_splash = maxf(_splash - delta / SPLASH_TIME, 0.0)
	_stay_on_water()
	_apply()


## The hero bobs and leans; the spray leaves from the surface.
func _stay_on_water() -> void:
	var under := WaterRegion.depth_at(global_position)
	if absf(under) < 1.5:
		global_position.y += under


func _apply() -> void:
	var tail := smoothstep(0.5, 0.95, _amount)
	for i in 2:
		# The outside of a turn throws the higher fin: the right one when turning left.
		var side := -1.0 if i == 0 else 1.0
		var outside := side * _turn
		var amount := clampf(_amount * (1.0 + outside * 0.7), 0.0, 1.0)
		fins[i].visible = amount > 0.12
		fins[i].scale = Vector3(side * (0.75 + amount * 0.45), 0.3 + amount * 0.75 + maxf(outside, 0.0) * 0.45, 0.55 + _amount * 0.6)
		fins[i].set_instance_shader_parameter(&"amount", smoothstep(0.08, 0.7, amount))
		for spray in sprays.slice(i * 2, i * 2 + 2):
			spray.emitting = amount > 0.2
			spray.amount_ratio = clampf(amount * amount, 0.08, 1.0)
		var lobe := tail * clampf(1.0 + outside * 0.6, 0.0, 1.0)
		tails[i].visible = lobe > 0.03
		tails[i].scale = Vector3(side, 0.35 + lobe * 0.65 + maxf(outside, 0.0) * 0.3, 0.6 + _amount * 0.4)
		tails[i].set_instance_shader_parameter(&"amount", lobe)
	for spray in tail_sprays:
		spray.emitting = tail > 0.1
		spray.amount_ratio = clampf(tail, 0.1, 1.0)
	drops.emitting = _amount > 0.1
	drops.amount_ratio = clampf(_amount, 0.1, 1.0)
	for splash in splashes:
		splash.emitting = _splash > 0.0
	wake.strength = 0.25 + _amount * 0.45
