class_name UnderwaterView
extends Node3D
## Everything the player sees while the camera is under water: distance colour,
## caustics on solid surfaces, light shafts and drifting specks. [WaterRegion]
## owns one and updates it after the camera has moved.

const _BLEND_SPEED := 1.6
## The haze hides shadows beyond this, so the shadow map is spent on nearer, sharper ones.
const _SHADOW_REACH := 55.0

var environment: Environment = Environment.new()

var _look: UnderwaterLook
var _sky: ShaderMaterial = ShaderMaterial.new()
var _tint: ShaderMaterial
var _shafts: ShaderMaterial
var _motes: ShaderMaterial
var _dressed: Camera3D
var _sun: DirectionalLight3D
var _sun_reach: float = 0.0
var _current: UnderwaterLook = UnderwaterLook.new()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sky.shader = preload("res://shaders/sky/underwater_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.2
	_tint = _add_screen_pass(preload("res://shaders/water/underwater_tint.gdshader"), -30)
	_shafts = _add_screen_pass(preload("res://shaders/water/underwater_shafts.gdshader"), -10)
	_shafts.set_shader_parameter(&"pattern_texture", preload("res://assets/textures/water/foam.png"))
	var frames := preload("res://assets/textures/water/caustics.png")
	_tint.set_shader_parameter(&"caustic_frames", frames)
	_motes = ShaderMaterial.new()
	_motes.shader = preload("res://shaders/water/water_motes.gdshader")
	var specks := _add_mesh(_mote_mesh(900), _motes)
	specks.name = "Motes"
	visible = false


## Shows or hides the view for where [param camera] is now.
func update_view(region: WaterRegion, camera: Camera3D, time: float, delta: float) -> void:
	var eye := camera.global_position
	var submerged := WaterRegion.find_at(eye) == region and WaterRegion.depth_at(eye) > 0.0
	if not submerged:
		if visible:
			visible = false
			_undress()
		return
	var wanted := UnderwaterZone.look_at_point(eye)
	if wanted == null:
		wanted = region.underwater_look
	if wanted == null:
		wanted = preload("res://resources/environments/underwater/reef.tres")
	_blend(wanted, 1.0 if not visible or _look == null else 1.0 - exp(-_BLEND_SPEED * delta))
	_look = wanted
	visible = true
	global_position = eye
	if _dressed != camera:
		_undress()
		_dressed = camera
		_shorten_shadows(region.get_sun())
	var world := get_world_3d().environment
	if world:
		environment.tonemap_mode = world.tonemap_mode
	camera.environment = environment
	_push(region, time)


func _undress() -> void:
	if is_instance_valid(_dressed) and _dressed.environment == environment:
		_dressed.environment = null
	_dressed = null
	if is_instance_valid(_sun):
		_sun.directional_shadow_max_distance = _sun_reach
	_sun = null


func _shorten_shadows(sun: DirectionalLight3D) -> void:
	if sun and sun.directional_shadow_max_distance > _SHADOW_REACH:
		_sun = sun
		_sun_reach = sun.directional_shadow_max_distance
		sun.directional_shadow_max_distance = _SHADOW_REACH


func _blend(goal: UnderwaterLook, weight: float) -> void:
	for property: StringName in [
		&"above_color", &"level_color", &"below_color", &"ambient_color", &"ambient_energy", &"fog_density",
		&"depth_absorption", &"exposure", &"caustic_strength", &"light_reach", &"shaft_strength", &"shaft_color",
		&"particle_amount", &"particle_color", &"glow",
	]:
		_current.set(property, lerp(_current.get(property), goal.get(property), weight))


func _push(region: WaterRegion, time: float) -> void:
	var sun_direction := region.get_sun_direction()
	var sun_color := region.get_sun_color()
	_sky.set_shader_parameter(&"above_color", _current.above_color)
	_sky.set_shader_parameter(&"level_color", _current.level_color)
	_sky.set_shader_parameter(&"below_color", _current.below_color)
	_sky.set_shader_parameter(&"sun_direction", sun_direction)
	_sky.set_shader_parameter(&"sun_color", sun_color * minf(_current.shaft_strength, 1.0))
	environment.ambient_light_color = _current.ambient_color
	environment.ambient_light_energy = _current.ambient_energy
	environment.fog_density = _current.fog_density
	environment.fog_light_color = _current.level_color
	environment.tonemap_exposure = _current.exposure
	environment.glow_enabled = _current.glow > 0.0
	environment.glow_intensity = _current.glow
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.0
	region.set_deep_color(_current.above_color)
	var height := region.get_surface_height(global_position)
	for material: ShaderMaterial in [_tint, _shafts]:
		material.set_shader_parameter(&"wave_time", time)
		material.set_shader_parameter(&"sun_direction", sun_direction)
		material.set_shader_parameter(&"sun_color", sun_color)
		material.set_shader_parameter(&"surface_height", height)
		material.set_shader_parameter(&"fog_density", _current.fog_density)
		material.set_shader_parameter(&"light_reach", _current.light_reach)
	_tint.set_shader_parameter(&"absorption", _current.depth_absorption)
	_tint.set_shader_parameter(&"caustic_strength", _current.caustic_strength if sun_color != Vector3.ZERO else 0.0)
	_shafts.set_shader_parameter(&"shaft_strength", _current.shaft_strength)
	_shafts.set_shader_parameter(&"shaft_color", _current.shaft_color)
	(get_child(1) as Node3D).visible = _current.shaft_strength > 0.01 and sun_color != Vector3.ZERO
	_motes.set_shader_parameter(&"wave_time", time)
	_motes.set_shader_parameter(&"amount", _current.particle_amount)
	_motes.set_shader_parameter(&"mote_color", _current.particle_color)
	_motes.set_shader_parameter(&"brightness", clampf(_current.ambient_energy, 0.25, 1.0))


func _add_screen_pass(shader: Shader, priority: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	_add_mesh(QuadMesh.new(), material)
	return material


func _add_mesh(mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(instance)
	return instance


static func _mote_mesh(count: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var vertices := PackedVector3Array()
	var corners := PackedVector2Array()
	var data := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in count:
		var place := Vector3(random.randf(), random.randf(), random.randf())
		var trait_value := Vector2(random.randf_range(0.012, 0.03) * (2.2 if random.randf() < 0.06 else 1.0), random.randf())
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			vertices.append(place)
			corners.append(corner)
			data.append(trait_value)
		var first := i * 4
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = data
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
