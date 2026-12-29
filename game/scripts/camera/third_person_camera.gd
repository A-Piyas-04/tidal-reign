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
var _reach: float = 1.0
var _water_offset: float = 0.0
var _probe: SphereShape3D = SphereShape3D.new()


func _ready() -> void:
	_probe.radius = tuning.collision_radius
	target.teleported.connect(snap_to_target)
	pitch = deg_to_rad(tuning.starting_pitch)
	snap_to_target()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).screen_relative * tuning.mouse_sensitivity)


## Turns the view by [param degrees]: x to the right, y downwards.
func look(degrees: Vector2) -> void:
	yaw = wrapf(yaw - deg_to_rad(degrees.x), -PI, PI)
	var vertical := -degrees.y if tuning.invert_y else degrees.y
	pitch = clampf(
		pitch - deg_to_rad(vertical),
		deg_to_rad(tuning.minimum_pitch),
		deg_to_rad(tuning.maximum_pitch)
	)


func snap_to_target() -> void:
	_focus = target.global_position + Vector3.UP * tuning.focus_height
	_reach = 1.0
	_water_offset = 0.0


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	look(stick * tuning.stick_sensitivity * delta)
	target.input.view_yaw = yaw
	target.input.view_pitch = pitch

	_follow(delta)
	_place_camera(delta)
	_update_environment()


func _follow(delta: float) -> void:
	var submerged := target.get_state_id() == MovementState.Id.UNDERWATER
	var height := tuning.underwater_focus_height if submerged else tuning.focus_height
	var goal := target.get_global_transform_interpolated().origin + Vector3.UP * height
	var horizontal := 1.0 - exp(-tuning.horizontal_response * delta)
	_focus.x = lerpf(_focus.x, goal.x, horizontal)
	_focus.z = lerpf(_focus.z, goal.z, horizontal)
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-tuning.vertical_response * delta))


func _place_camera(delta: float) -> void:
	var view := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var arm := view * Vector3(0.0, 0.0, tuning.distance)
	var wanted_offset := _water_correction(_focus + arm)
	_water_offset = lerpf(_water_offset, wanted_offset, 1.0 - exp(-tuning.water_response * delta))
	arm.y += _water_offset

	# Pull in at once when blocked, ease back out when clear.
	var free := _free_fraction(arm)
	_reach = minf(free, lerpf(_reach, free, 1.0 - exp(-tuning.recover_response * delta)))
	camera.global_position = _focus + arm * maxf(_reach, 0.05)
	camera.look_at(_focus)


## Vertical shift that keeps the camera on the same side of the surface as the player.
func _water_correction(point: Vector3) -> float:
	var region := WaterRegion.find_at(point)
	if region == null:
		return 0.0
	var surface := region.get_surface_height(point)
	if target.get_state_id() == MovementState.Id.UNDERWATER:
		return minf(surface - tuning.water_margin - point.y, 0.0)
	return maxf(surface + tuning.water_margin - point.y, 0.0)


func _free_fraction(arm: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, _focus)
	query.motion = arm
	query.collision_mask = tuning.collision_mask
	return get_world_3d().direct_space_state.cast_motion(query)[0]


func _update_environment() -> void:
	is_underwater = WaterRegion.depth_at(camera.global_position) > 0.0
	camera.environment = underwater_environment if is_underwater else null
