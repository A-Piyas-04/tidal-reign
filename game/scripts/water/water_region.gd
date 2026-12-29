@tool
class_name WaterRegion
extends Node3D
## A body of water. The surface sits at this node's height and the volume
## reaches [member depth] below it. Any system can ask where the surface is, and
## the answer uses the same wave formula the shader draws.

const _WAVE_DIRECTIONS: Array[Vector2] = [Vector2(0.8, 0.6), Vector2(-0.45, 0.89), Vector2(0.96, -0.28)]
const _WAVE_SHARES: Array[float] = [0.5, 0.3, 0.2]
const _WAVE_LENGTH_FACTORS: Array[float] = [1.0, 0.63, 0.42]

@export var size: Vector2 = Vector2(180.0, 180.0)
@export var depth: float = 16.0
## Width of the drawn surface. It can exceed [member size] to reach the horizon.
@export var visual_size: float = 600.0:
	set(value):
		visual_size = value
		_build_surface()
@export var material: ShaderMaterial:
	set(value):
		material = value
		_build_surface()

@export_group("Waves")
## Highest crest above the still surface. Movement tuning depends on this.
@export var wave_height: float = 0.15
@export var wave_length: float = 16.0
@export var wave_speed: float = 2.4

static var _regions: Array[WaterRegion] = []

var _waves: PackedVector4Array = []
var _time: float = 0.0
var _surface: MeshInstance3D
# A private copy, so animating it never edits the saved material.
var _live_material: ShaderMaterial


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


func get_surface_height(point: Vector3) -> float:
	var height := global_position.y
	for wave in _waves:
		height += wave.z * sin(wave.x * point.x + wave.y * point.z + wave.w * _time)
	return height


func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		_regions.append(self)


func _exit_tree() -> void:
	_regions.erase(self)


func _ready() -> void:
	# Each wave is (direction * wave number, amplitude, angular speed).
	for i in _WAVE_DIRECTIONS.size():
		var wave_number := TAU / (wave_length * _WAVE_LENGTH_FACTORS[i])
		var direction := _WAVE_DIRECTIONS[i].normalized() * wave_number
		_waves.append(Vector4(direction.x, direction.y, wave_height * _WAVE_SHARES[i], wave_speed * wave_number))
	_build_surface()


func _physics_process(delta: float) -> void:
	_time += delta


func _process(_delta: float) -> void:
	if _live_material:
		var tick_fraction := Engine.get_physics_interpolation_fraction() - 1.0
		_live_material.set_shader_parameter(&"wave_time", _time + tick_fraction * get_physics_process_delta_time())


func _build_surface() -> void:
	if not is_node_ready():
		return
	if _surface == null:
		_surface = MeshInstance3D.new()
		_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_surface)
	var plane := PlaneMesh.new()
	plane.size = Vector2(visual_size, visual_size)
	plane.subdivide_width = int(visual_size / 2.0)
	plane.subdivide_depth = plane.subdivide_width
	_surface.mesh = plane
	_surface.extra_cull_margin = 1.0
	_live_material = material.duplicate() as ShaderMaterial if material else null
	_surface.material_override = _live_material
	if _live_material:
		_live_material.set_shader_parameter(&"waves", _waves)
