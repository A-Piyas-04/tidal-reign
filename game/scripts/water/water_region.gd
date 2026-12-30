@tool
class_name WaterRegion
extends Node3D
## A body of water. The surface sits at this node's height and the volume
## reaches [member depth] below it. Any system can ask where the surface is, and
## the answer uses the same wave formula the shader draws.
##
## An endless region draws a sea that follows the camera to the horizon. Clear
## [member endless] for a pool or flooded room, which draws [member size] only.

const _WAVE_ANGLES: Array[float] = [0.0, 0.62, -0.47, 1.13, -0.98, 0.29]
const _WAVE_SHARES: Array[float] = [0.36, 0.23, 0.16, 0.11, 0.08, 0.06]
const _WAVE_LENGTH_FACTORS: Array[float] = [1.0, 0.71, 0.53, 0.38, 0.28, 0.2]
const _FINEST_CELL := 0.4
const _MAXIMUM_WAVES := 8

@export var size: Vector2 = Vector2(180.0, 180.0)
@export var depth: float = 16.0
## Whether the drawn surface reaches the horizon, beyond [member size].
@export var endless: bool = true:
	set(value):
		endless = value
		_build_surface()
## Width of the drawn surface of an endless region.
@export var visual_size: float = 7000.0:
	set(value):
		visual_size = value
		_build_surface()
@export var material: ShaderMaterial:
	set(value):
		material = value
		_build_surface()
@export var underwater_look: UnderwaterLook
## Mirrors nearby rocks and ships in the surface. Costs about a millisecond.
@export var screen_reflections: bool = true:
	set(value):
		screen_reflections = value
		if _live_material:
			_live_material.set_shader_parameter(&"screen_reflections", value)

@export_group("Waves")
## Replaces the wave settings below when set.
@export var sea_state: SeaState:
	set(value):
		sea_state = value
		if is_node_ready():
			apply_sea_state(value)
## Highest crest above the still surface. Movement tuning depends on this.
@export var wave_height: float = 0.15
@export var wave_length: float = 16.0
@export var wave_speed: float = 2.4
@export_range(1.0, 3.0) var crest_sharpness: float = 1.2
## Where the main swell travels, in degrees around the vertical axis.
@export var wind_angle: float = 37.0

static var _regions: Array[WaterRegion] = []

var _waves: PackedVector4Array = []
var _time: float = 0.0
var _surface: MeshInstance3D
# A private copy, so animating it never edits the saved material.
var _live_material: ShaderMaterial
var _wakes: WaterWakeMap
var _view: UnderwaterView
var _sun: DirectionalLight3D


## The region containing [param point], ignoring height, or null.
static func find_at(point: Vector3) -> WaterRegion:
	for region in _regions:
		var offset := point - region.global_position
		if absf(offset.x) <= region.size.x * 0.5 and absf(offset.z) <= region.size.y * 0.5:
			return region
	return null


## Distance from [param point] up to the surface. Negative above the water,
## -INF where there is none.
static func depth_at(point: Vector3) -> float:
	var region := find_at(point)
	if region == null or point.y < region.global_position.y - region.depth - 4.0:
		return -INF
	return region.get_surface_height(point) - point.y


## Leaves foam and a ripple on the surface at [param point]. [param drift] is how
## fast the patch slides across the water, in metres per second.
static func disturb(point: Vector3, radius: float, strength: float, drift: Vector2 = Vector2.ZERO) -> void:
	var region := find_at(point)
	if region and region._wakes:
		region._wakes.add(point, radius, strength, drift)


func get_surface_height(point: Vector3) -> float:
	var height := global_position.y
	for wave in _waves:
		var lift := 0.5 + 0.5 * sin(wave.x * point.x + wave.y * point.z + wave.w * _time)
		height += wave.z * (2.0 * pow(lift, crest_sharpness) - 1.0)
	return height


## The direction the surface faces at [param point]. Useful for tilting boats.
func get_surface_normal(point: Vector3, reach: float = 1.0) -> Vector3:
	var x := get_surface_height(point + Vector3(reach, 0, 0)) - get_surface_height(point - Vector3(reach, 0, 0))
	var z := get_surface_height(point + Vector3(0, 0, reach)) - get_surface_height(point - Vector3(0, 0, reach))
	return Vector3(-x, 2.0 * reach, -z).normalized()


func apply_sea_state(state: SeaState) -> void:
	if state:
		wave_height = state.wave_height
		wave_length = state.wave_length
		wave_speed = state.wave_speed
		crest_sharpness = state.crest_sharpness
	_build_waves()
	_push_sea_state()


func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		_regions.append(self)


func _exit_tree() -> void:
	_regions.erase(self)


func _ready() -> void:
	# Run after the camera, so the sea and the underwater view match this frame.
	process_priority = 100
	apply_sea_state(sea_state)
	_build_surface()
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	_wakes = WaterWakeMap.new()
	add_child(_wakes)
	_view = UnderwaterView.new()
	add_child(_view)
	_find_light.call_deferred()


func _physics_process(delta: float) -> void:
	_time += delta


func _process(delta: float) -> void:
	if _live_material == null:
		return
	var tick_fraction := Engine.get_physics_interpolation_fraction() - 1.0
	var time := _time + tick_fraction * get_physics_process_delta_time()
	_live_material.set_shader_parameter(&"wave_time", time)
	var camera := get_viewport().get_camera_3d() if not Engine.is_editor_hint() else null
	if camera == null:
		return
	if endless:
		var eye := camera.global_position.snapped(Vector3.ONE * _FINEST_CELL)
		_surface.global_position = Vector3(eye.x, global_position.y, eye.z)
	if _wakes:
		_live_material.set_shader_parameter(&"wake_map", _wakes.get_map())
		_live_material.set_shader_parameter(&"wake_area", _wakes.follow(camera.global_position, delta))
	if _sun and _sun.is_inside_tree():
		_live_material.set_shader_parameter(&"sun_direction", _sun.global_basis.z)
		_live_material.set_shader_parameter(&"sun_color", get_sun_color())
	if _view:
		_view.update_view(self, camera, time, delta)


## The colour the sea ceiling fades to when seen from far below.
func set_deep_color(color: Color) -> void:
	if _live_material:
		_live_material.set_shader_parameter(&"deep_color", color)


## Gives a material that includes water_common.gdshaderinc the waves of this
## moment, so its mesh can ride on the sea. Call it every frame.
func share_waves(target: ShaderMaterial) -> void:
	if _live_material == null:
		return
	for parameter: StringName in [&"waves", &"wave_count", &"crest_sharpness", &"wave_time"]:
		target.set_shader_parameter(parameter, _live_material.get_shader_parameter(parameter))


## The strongest directional light in the level, or null.
func get_sun() -> DirectionalLight3D:
	return _sun


## Sunlight as a linear colour times its energy.
func get_sun_color() -> Vector3:
	if _sun == null or not _sun.visible:
		return Vector3.ZERO
	var light := _sun.light_color.srgb_to_linear() * _sun.light_energy
	return Vector3(light.r, light.g, light.b)


func get_sun_direction() -> Vector3:
	return _sun.global_basis.z if _sun and _sun.is_inside_tree() else Vector3(0.3, 0.9, 0.2).normalized()


## Finds the sun and sky again. Call it after swapping the level's lighting.
func refresh_lighting() -> void:
	_find_light()


func _build_waves() -> void:
	_waves.clear()
	for i in _WAVE_ANGLES.size():
		var length := wave_length * _WAVE_LENGTH_FACTORS[i]
		var wave_number := TAU / length
		var direction := Vector2.from_angle(deg_to_rad(wind_angle) + _WAVE_ANGLES[i]) * wave_number
		# Short waves travel slower, as they do on real water.
		var speed := wave_speed * sqrt(_WAVE_LENGTH_FACTORS[i])
		_waves.append(Vector4(direction.x, direction.y, wave_height * _WAVE_SHARES[i], speed * wave_number))


func _push_sea_state() -> void:
	if _live_material == null:
		return
	var padded := _waves.duplicate()
	padded.resize(_MAXIMUM_WAVES)
	_live_material.set_shader_parameter(&"waves", padded)
	_live_material.set_shader_parameter(&"wave_count", _waves.size())
	_live_material.set_shader_parameter(&"crest_sharpness", crest_sharpness)
	if sea_state:
		_live_material.set_shader_parameter(&"ripple_strength", sea_state.ripple_strength)
		_live_material.set_shader_parameter(&"crest_foam", sea_state.crest_foam)
		_live_material.set_shader_parameter(&"shore_foam_width", sea_state.shore_foam_width)
		_live_material.set_shader_parameter(&"absorption", sea_state.absorption)
		_live_material.set_shader_parameter(&"scatter_color", sea_state.scatter_color)


func _build_surface() -> void:
	if not is_node_ready():
		return
	if _surface == null:
		_surface = MeshInstance3D.new()
		_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_surface.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_surface)
	_surface.mesh = _sea_mesh(visual_size * 0.5) if endless else _pool_mesh()
	_surface.position = Vector3.ZERO
	_surface.extra_cull_margin = 4.0
	_live_material = material.duplicate() as ShaderMaterial if material else null
	_surface.material_override = _live_material
	if _live_material:
		# First of the see-through things, so splashes and bubbles draw over it.
		_live_material.render_priority = -20
		_live_material.set_shader_parameter(&"screen_reflections", screen_reflections)
	_push_sea_state()


## A square grid, fine near the middle and coarser outwards. It has no gaps
## because every row and column runs the whole way across.
static func _sea_mesh(reach: float) -> ArrayMesh:
	var line: PackedFloat32Array = [0.0]
	var cell := _FINEST_CELL
	while line[-1] < reach:
		if line[-1] > 22.0:
			cell *= 1.065
		line.append(line[-1] + cell)
	var full: PackedFloat32Array = []
	for i in range(line.size() - 1, 0, -1):
		full.append(-line[i])
	full.append_array(line)
	return _grid_mesh(full, full)


func _pool_mesh() -> ArrayMesh:
	var across: PackedFloat32Array = []
	var along: PackedFloat32Array = []
	var columns := clampi(ceili(size.x / 0.6), 1, 160)
	var rows := clampi(ceili(size.y / 0.6), 1, 160)
	for i in columns + 1:
		across.append((float(i) / columns - 0.5) * size.x)
	for i in rows + 1:
		along.append((float(i) / rows - 0.5) * size.y)
	return _grid_mesh(across, along)


## The cell size is stored in UV.x, so the shader can drop waves a cell cannot show.
static func _grid_mesh(across: PackedFloat32Array, along: PackedFloat32Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var cells := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var columns := across.size()
	for z in along.size():
		for x in columns:
			vertices.append(Vector3(across[x], 0.0, along[z]))
			normals.append(Vector3.UP)
			var wide := absf(across[mini(x + 1, columns - 1)] - across[maxi(x - 1, 0)]) * 0.5
			var tall := absf(along[mini(z + 1, along.size() - 1)] - along[maxi(z - 1, 0)]) * 0.5
			cells.append(Vector2(maxf(wide, tall), 0.0))
	for z in along.size() - 1:
		for x in columns - 1:
			var corner := z * columns + x
			indices.append_array([corner, corner + 1, corner + columns, corner + 1, corner + columns + 1, corner + columns])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = cells
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _find_light() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	_sun = null
	for light: DirectionalLight3D in viewport.find_children("*", "DirectionalLight3D", true, false):
		if light.visible and (_sun == null or light.light_energy > _sun.light_energy):
			_sun = light
	var world := get_world_3d()
	var environment := world.environment
	if environment == null or environment.sky == null or _live_material == null:
		return
	var sky := environment.sky.sky_material
	if sky is ProceduralSkyMaterial:
		_live_material.set_shader_parameter(&"sky_top", sky.sky_top_color)
		_live_material.set_shader_parameter(&"sky_horizon", sky.sky_horizon_color)
	elif sky is ShaderMaterial and sky.get_shader_parameter(&"panorama"):
		_live_material.set_shader_parameter(&"has_panorama", true)
		_live_material.set_shader_parameter(&"sky_panorama", sky.get_shader_parameter(&"panorama"))
		_live_material.set_shader_parameter(&"sky_rotation", sky.get_shader_parameter(&"rotation"))
		_live_material.set_shader_parameter(&"sky_energy", sky.get_shader_parameter(&"energy"))
