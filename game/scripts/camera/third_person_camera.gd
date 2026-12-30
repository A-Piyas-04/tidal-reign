class_name ThirdPersonCamera
extends Node3D
## Orbit camera. It runs every rendered frame from the interpolated player
## position, so it stays smooth at any refresh rate. There is no motion blur and
## no temporal filtering anywhere in this rig.

@export var target: Player
@export var tuning: CameraTuning
## Used while the camera itself is below the water surface.
@export var underwater_environment: Environment

@onready var camera: Camera3D = $Camera3D

var yaw: float = 0.0
var pitch: float = 0.0
var is_underwater: bool = false

var _focus: Vector3 = Vector3.ZERO
var _head: Vector3 = Vector3.ZERO
var _reach: float = 1.0
var _water_offset: float = 0.0
var _probe: SphereShape3D = SphereShape3D.new()
var _aim_blend: float = 0.0
var _speed_blend: float = 0.0
var _leap_blend: float = 0.0
var _shake: float = 0.0
var _shake_time: float = 0.0
var _quake: float = 0.0
var _quake_time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_probe.radius = tuning.collision_radius
	target.teleported.connect(snap_to_target)
	Fx.shake_requested.connect(func(strength: float) -> void: _shake = clampf(_shake + strength, 0.0, 1.0))
	Fx.quake_requested.connect(func(strength: float) -> void: _quake = maxf(_quake, minf(strength, 1.0)))
	pitch = deg_to_rad(tuning.starting_pitch)
	snap_to_target()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).screen_relative * tuning.mouse_sensitivity)


## Turns the view by [param degrees]: x to the right, y downwards.
func look(degrees: Vector2) -> void:
	degrees *= float(Settings.get_value(&"look_sensitivity")) * lerpf(1.0, tuning.aim_sensitivity, _aim_blend)
	var vertical := -degrees.y if Settings.get_value(&"invert_y") else degrees.y
	yaw = wrapf(yaw - deg_to_rad(degrees.x), -PI, PI)
	pitch = clampf(
		pitch - deg_to_rad(vertical),
		deg_to_rad(tuning.minimum_pitch),
		deg_to_rad(tuning.maximum_pitch)
	)


func snap_to_target() -> void:
	_head = target.global_position + Vector3.UP * tuning.focus_height
	_focus = _head
	_reach = 1.0
	_water_offset = 0.0


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	look(stick * tuning.stick_sensitivity * delta)
	target.input.view_yaw = yaw
	target.input.view_pitch = pitch

	_read_context(delta)
	_follow(delta)
	_place_camera(delta)
	_apply_shake(delta)
	_apply_quake(delta)
	_update_environment()


## Tightens for aiming and opens up with speed.
func _read_context(delta: float) -> void:
	var blend := 1.0 - exp(-tuning.context_response * delta)
	var speed := clampf((target.velocity.length() - 6.0) / (tuning.full_speed - 6.0), 0.0, 1.0)
	_aim_blend = lerpf(_aim_blend, float(target.abilities.is_aiming), blend)
	_speed_blend = lerpf(_speed_blend, speed, blend * 0.35)
	var leaping := maxf(target.super_charge(), float(target.is_soaring()))
	_leap_blend = lerpf(_leap_blend, leaping, 1.0 - exp(-(5.0 if leaping > _leap_blend else 1.8) * delta))
	var open_view := tuning.field_of_view + maxf(tuning.speed_field_of_view * _speed_blend, tuning.leap_field_of_view * _leap_blend)
	camera.fov = lerpf(open_view, tuning.aim_field_of_view, _aim_blend)


func _follow(delta: float) -> void:
	var submerged := target.is_submerged()
	var height := tuning.underwater_focus_height if submerged else tuning.focus_height
	var goal := target.get_global_transform_interpolated().origin + Vector3.UP * height
	_head = goal
	var horizontal := 1.0 - exp(-tuning.horizontal_response * delta)
	_focus.x = lerpf(_focus.x, goal.x, horizontal)
	_focus.z = lerpf(_focus.z, goal.z, horizontal)
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-tuning.vertical_response * delta))
	# The focus trails behind and can cut a corner into rock. A view that starts
	# inside something is not stopped by it, so hold the focus on this side.
	_focus = _head + (_focus - _head) * _free_fraction(_head, _focus - _head)


func _place_camera(delta: float) -> void:
	var view := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var distance := lerpf(tuning.distance + maxf(tuning.speed_distance * _speed_blend, tuning.leap_distance * _leap_blend), tuning.aim_distance, _aim_blend)
	var shoulder := view.x * tuning.aim_shoulder * _aim_blend
	var arm := view * Vector3(0.0, 0.0, distance) + shoulder
	var wanted_offset := _water_correction(_focus + arm)
	_water_offset = lerpf(_water_offset, wanted_offset, 1.0 - exp(-tuning.water_response * delta))
	arm.y += _water_offset

	# Pull in at once when blocked, ease back out when clear.
	var free := _free_fraction(_focus, arm)
	_reach = minf(free, lerpf(_reach, free, 1.0 - exp(-tuning.recover_response * delta)))
	# With her back to a wall there may be no room at all: then the view is from her eyes.
	camera.global_position = _focus + arm * _reach
	camera.look_at(camera.global_position + shoulder - arm)
	var body := target.get_global_transform_interpolated().origin + Vector3.UP * tuning.underwater_focus_height
	var gap := minf(camera.global_position.distance_to(_head), camera.global_position.distance_to(body))
	target.presentation.hide_from_view(1.0 - smoothstep(tuning.body_fade.x, tuning.body_fade.y, gap))


## Small rotations from smooth noise, squared so light hits stay subtle.
func _apply_shake(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(_shake - tuning.shake_decay * delta, 0.0)
	_shake_time += delta * tuning.shake_frequency
	var amount := deg_to_rad(tuning.shake_degrees) * _shake * _shake
	camera.rotate_object_local(Vector3.RIGHT, _noise.get_noise_1d(_shake_time * 4.0) * amount * 2.0)
	camera.rotate_object_local(Vector3.UP, _noise.get_noise_1d(_shake_time * 4.0 + 500.0) * amount * 2.0)


## The whole view sways like a boat and opens a little, then settles.
func _apply_quake(delta: float) -> void:
	if _quake <= 0.0:
		return
	_quake = maxf(_quake - delta / tuning.quake_seconds, 0.0)
	_quake_time += delta
	var amount := deg_to_rad(tuning.quake_degrees) * smoothstep(0.0, 1.0, _quake)
	camera.rotate_object_local(Vector3.FORWARD, _noise.get_noise_1d(_quake_time * 190.0) * amount * 2.0)
	camera.rotate_object_local(Vector3.RIGHT, _noise.get_noise_1d(_quake_time * 230.0 + 900.0) * amount * 1.4)
	camera.fov += tuning.quake_field_of_view * _quake * _quake * _quake


## Vertical shift that keeps the camera on the same side of the surface as the player.
func _water_correction(point: Vector3) -> float:
	var region := WaterRegion.find_at(point)
	if region == null:
		return 0.0
	var surface := region.get_surface_height(point)
	if target.is_submerged():
		return minf(surface - tuning.water_margin - point.y, 0.0)
	return maxf(surface + tuning.water_margin - point.y, 0.0)


func _free_fraction(from: Vector3, arm: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = arm
	query.collision_mask = tuning.collision_mask
	return get_world_3d().direct_space_state.cast_motion(query)[0]


func _update_environment() -> void:
	is_underwater = WaterRegion.depth_at(camera.global_position) > 0.0
	camera.environment = underwater_environment if is_underwater else null
