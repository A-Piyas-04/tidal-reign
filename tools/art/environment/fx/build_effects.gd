extends SceneTree
## Writes the one-shot effect scenes in game/scenes/effects/ and their materials.
##
##   python tools/gd.py headless --script <project>/tools/art/environment/fx/build_effects.gd -- [id ...]
##
## Each entry in _run() describes one effect. Edit here and run again, or tune the
## saved scenes by hand and stop using this script for them.

const MATERIALS := "res://resources/materials/effects/"
const CYAN := Color(0.25, 0.85, 1.0)
const WATER := Color(1, 1, 1)

var holder: Node3D
var effect_id: String
var wanted: PackedStringArray


func _initialize() -> void:
	wanted = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(MATERIALS)
	_make_materials()
	_make_all()
	quit()


# --- Materials ---

func _make_materials() -> void:
	for power: String in ["", "_power"]:
		var glow := 0.9 if power else 0.0
		_shader_material("liquid_crown" + power, "liquid_sprite", {"shape_texture": "splash_crown", "sheet": Vector2i(8, 4), "facing_mode": 2, "power": glow, "churn": 0.45, "foot": 0.9})
		_shader_material("liquid_burst" + power, "liquid_sprite", {"shape_texture": "splash_burst", "sheet": Vector2i(8, 4), "facing_mode": 1, "power": glow, "churn": 0.35})
		_shader_material("liquid_blob" + power, "liquid_sprite", {"shape_texture": "splash_blob", "sheet": Vector2i(8, 4), "facing_mode": 1, "power": glow, "churn": 0.12})
		_shader_material("liquid_drop" + power, "liquid_sprite", {"shape_texture": "droplet", "facing_mode": 0, "power": glow, "churn": 0.35, "bend": 0.03})
	# Spray is drawn after the clear water, which shows what lies behind it only as it was before any effect.
	for shape: String in ["crown", "column", "burst"]:
		var look := {"albedo_texture": "spray_" + shape, "sheet": Vector2i(8, 4), "facing_mode": 1 if shape == "burst" else 2, "soft_distance": 0.4, "self_light": 0.3, "foot": 0.0 if shape == "burst" else 0.885}
		_shader_material("spray_" + shape, "soft_sprite", look, 1)
		look.self_light = 0.55
		_shader_material("spray_%s_power" % shape, "soft_sprite", look, 1)
		look.near_fade = Vector2(4.5, 8.0)
		_shader_material("spray_%s_far" % shape, "soft_sprite", look, 1)
	_shader_material("spray_drop", "soft_sprite", {"albedo_texture": "streak", "facing_mode": 0, "self_light": 0.3, "soft_distance": 0.05, "near_fade": Vector2(0.8, 2.2)}, 1)
	_shader_material("mist", "soft_sprite", {"albedo_texture": "mist", "sheet": Vector2i(4, 4), "self_light": 0.12, "soft_distance": 0.5})
	_shader_material("fire", "soft_sprite", {"albedo_texture": "mist", "sheet": Vector2i(4, 4), "self_light": 2.4, "soft_distance": 0.4})
	_shader_material("smoke_puff", "soft_sprite", {"albedo_texture": "smoke_puff", "sheet": Vector2i(4, 4), "play_sheet": false, "self_light": 0.04, "soft_distance": 0.9})
	_shader_material("fire_puff", "soft_sprite", {"albedo_texture": "smoke_puff", "sheet": Vector2i(4, 4), "play_sheet": false, "self_light": 2.3, "soft_distance": 0.6})
	_shader_material("vent_smoke", "soft_sprite", {"albedo_texture": "mist", "sheet": Vector2i(4, 4), "self_light": 0.05, "soft_distance": 1.2})
	_shader_material("bubble", "soft_sprite", {"albedo_texture": "bubble", "self_light": 0.35, "soft_distance": 0.05})
	_shader_material("glow_dot", "glow_sprite", {"albedo_texture": "soft_dot", "energy": 3.0}, 1)
	_shader_material("glow_streak", "glow_sprite", {"albedo_texture": "streak", "facing_mode": 0, "energy": 4.0}, 1)
	_shader_material("foam_ring", "foam_ring", {"foam_texture": "res://assets/textures/water/foam.png"})
	_shader_material("power_ring", "foam_ring", {"foam_texture": "res://assets/textures/water/foam.png", "ring_color": CYAN, "glow": 2.2, "centre_foam": 0.15, "thickness": 0.16})
	_shader_material("shock", "shock", {})
	_shader_material("shock_strong", "shock", {"strength": 0.1, "glow": 0.7})
	_shader_material("shock_wide", "shock", {"strength": 0.05, "glow": 1.6, "cover": 0.45, "tint": Color(1.0, 0.75, 0.5)})
	_shader_material("shock_warm", "shock", {"strength": 0.09, "glow": 0.5, "tint": Color(1.0, 0.75, 0.5)})
	_shader_material("sheet_crown", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "churn": 0.55})
	_shader_material("sheet_column", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.35, "radius_end": 0.75, "height": 2.7, "flare": 0.35, "churn": 0.6, "twist": 1.2, "flow_speed": 2.2})
	_shader_material("sheet_exit", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.35, "radius_end": 0.6, "height": 1.3, "flare": 0.5, "churn": 0.5})
	_shader_material("sheet_vortex", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.7, "radius_end": 2.6, "height": 2.4, "flare": 0.9, "twist": 4.5, "churn": 0.4, "power": 0.7, "flow_speed": 1.8})
	_shader_material("sheet_power", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.25, "radius_end": 1.1, "height": 1.0, "flare": 1.4, "churn": 0.35, "power": 1.0})
	_shader_material("sheet_swirl", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.55, "radius_end": 0.85, "height": 2.3, "flare": -0.1, "twist": 6.0, "churn": 0.25, "power": 1.1, "opacity": 0.8})
	var foam := "res://assets/textures/water/foam.png"
	_shader_material("ribbon", "water_arc", {"flow_texture": "flow", "foam_texture": foam, "power": 1.0, "churn": 0.5, "tail": 0.8, "bend": 0.05})
	_shader_material("ribbon_wide", "water_arc", {"flow_texture": "flow", "foam_texture": foam, "power": 0.7, "churn": 0.8, "tail": 0.9, "bend": 0.05})
	_shader_material("ribbon_wake", "water_arc", {"flow_texture": "flow", "foam_texture": foam, "power": 0.35, "churn": 1.0, "tail": 0.7, "bend": 0.05, "taper": 0.3})
	_shader_material("sheet_low", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.5, "radius_end": 2.6, "height": 1.35, "flare": 0.7, "churn": 0.8, "power": 0.25})
	var sea_foam := "res://assets/textures/water/foam.png"
	_shader_material("sheet_tower", "water_sheet", {"flow_texture": "flow", "foam_texture": sea_foam, "radius_start": 0.7, "radius_end": 1.7, "height": 9.5, "flare": 0.45, "churn": 0.75, "twist": 1.8, "power": 0.25})
	_shader_material("sheet_wide", "water_sheet", {"flow_texture": "flow", "foam_texture": sea_foam, "radius_start": 0.9, "radius_end": 4.8, "height": 3.2, "flare": 0.7, "churn": 0.8, "power": 0.2})
	_shader_material("sheet_wave", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 0.7, "radius_end": 4.7, "height": 1.5, "flare": 0.35, "churn": 0.8, "power": 0.9, "flow_speed": 2.0})
	_shader_material("sheet_open", "water_sheet", {"flow_texture": "flow", "foam_texture": "res://assets/textures/water/foam.png", "radius_start": 3.4, "radius_end": 1.3, "height": 2.6, "flare": 0.5, "twist": 3.0, "churn": 0.7, "power": 0.8, "flow_speed": 2.0})
	_shader_material("burst_raise", "water_burst", {"flow_texture": "flow", "foam_texture": foam, "radius_start": 0.35, "radius_end": 1.55, "power": 0.9, "churn": 0.7})
	_shader_material("burst_wave", "water_burst", {"flow_texture": "flow", "foam_texture": foam, "radius_start": 0.9, "radius_end": 3.2, "tall": 0.75, "power": 1.0, "churn": 0.85, "opacity": 0.8})
	_shader_material("burst_vortex", "water_burst", {"flow_texture": "flow", "foam_texture": foam, "radius_start": 0.8, "radius_end": 2.9, "tall": 0.8, "power": 0.6, "churn": 0.9, "opacity": 0.6})
	_shader_material("burst_small", "water_burst", {"flow_texture": "flow", "foam_texture": foam, "radius_start": 0.12, "radius_end": 0.85, "power": 1.0, "churn": 0.7})
	_shader_material("fan_carve", "water_fan", {"flow_texture": "flow", "foam_texture": foam, "reach": 3.4, "width": 1.5, "splay": 1.5, "churn": 0.95, "power": 0.2})
	_shader_material("fan_dodge", "water_fan", {"flow_texture": "flow", "foam_texture": foam, "reach": 2.6, "width": 0.8, "splay": 1.5, "fall": 0.7, "churn": 0.85, "power": 0.45})
	var shard := StandardMaterial3D.new()
	shard.albedo_color = Color(0.12, 0.5, 0.62)
	shard.roughness = 0.12
	shard.emission_enabled = true
	shard.emission = Color(0.05, 0.75, 1.0)
	shard.emission_energy_multiplier = 1.6
	ResourceSaver.save(shard, MATERIALS + "crystal_shard.tres")
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.23, 0.25)
	metal.metallic = 0.35
	metal.roughness = 0.45
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(metal, MATERIALS + "metal_shard.tres")
	var chip := StandardMaterial3D.new()
	chip.albedo_color = Color(0.16, 0.12, 0.08)
	chip.roughness = 0.6
	chip.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	chip.distance_fade_min_distance = 1.5
	chip.distance_fade_max_distance = 3.5
	chip.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(chip, MATERIALS + "flotsam.tres")


func _shader_material(name: String, shader: String, values: Dictionary, priority: int = 0) -> void:
	var material := ShaderMaterial.new()
	material.render_priority = priority
	material.shader = load("res://shaders/effects/%s.gdshader" % shader)
	for key: String in values:
		var value: Variant = values[key]
		if value is String:
			value = load(value if value.begins_with("res://") else "res://assets/textures/effects/%s.png" % value)
		material.set_shader_parameter(key, value)
	ResourceSaver.save(material, MATERIALS + name + ".tres")


# --- Building blocks ---

func begin(id: String, duration: float) -> bool:
	effect_id = id
	if not wanted.is_empty() and not wanted.has(id):
		return false
	var effect := OneShotEffect.new()
	effect.name = id.to_pascal_case()
	effect.duration = duration
	holder = effect
	return true


func finish() -> void:
	var packed := PackedScene.new()
	packed.pack(holder)
	ResourceSaver.save(packed, "res://scenes/effects/%s.tscn" % effect_id)
	holder.free()
	print("effect ", effect_id)


## o: amount life speed(Vector2) scale(Vector2) spread gravity dir box ring damping
##    color fade align flat orbit radial stretch explosive turbulence delay quad
func sprites(node_name: String, material: String, o: Dictionary) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.one_shot = true
	particles.emitting = false
	particles.amount = o.amount
	particles.lifetime = o.life
	particles.explosiveness = o.get("explosive", 0.95)
	particles.randomness = 0.3
	particles.fixed_fps = 60
	particles.interpolate = true
	particles.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	var process := ParticleProcessMaterial.new()
	process.direction = o.get("dir", Vector3.UP)
	process.spread = o.get("spread", 30.0)
	process.flatness = o.get("flat", 0.0)
	var speed: Vector2 = o.get("speed", Vector2.ZERO)
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = Vector3(0, o.get("gravity", 0.0), 0)
	var size: Vector2 = o.get("scale", Vector2.ONE)
	process.scale_min = size.x
	process.scale_max = size.y
	process.damping_min = o.get("damping", 0.0)
	process.damping_max = o.get("damping", 0.0) * 1.3
	process.lifetime_randomness = o.get("vary", 0.35)
	process.angle_min = -180.0 if o.get("spin", true) else 0.0
	process.angle_max = 180.0 if o.get("spin", true) else 0.0
	process.anim_offset_max = 1.0
	if o.has("ring"):
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		process.emission_ring_axis = Vector3.UP
		process.emission_ring_radius = o.ring
		process.emission_ring_inner_radius = o.ring * 0.75
		process.emission_ring_height = o.get("ring_height", 0.05)
	elif o.has("ball"):
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = o.ball
	if o.has("radial"):
		process.radial_velocity_min = o.radial.x
		process.radial_velocity_max = o.radial.y
	if o.has("orbit"):
		process.tangential_accel_min = o.orbit * 0.7
		process.tangential_accel_max = o.orbit
	if o.has("turbulence"):
		process.turbulence_enabled = true
		process.turbulence_noise_strength = o.turbulence
		process.turbulence_noise_scale = 2.2
		process.turbulence_influence_max = 0.25
	if o.has("grow"):
		var curve := Curve.new()
		curve.max_value = 4.0
		curve.add_point(Vector2(0, o.grow.x))
		curve.add_point(Vector2(1, o.grow.y))
		var texture := CurveTexture.new()
		texture.curve = curve
		process.scale_curve = texture
	var gradient := Gradient.new()
	var color: Color = o.get("color", WATER)
	var fade: Vector2 = o.get("fade", Vector2(0.05, 0.6))
	var late: Color = o.get("late", color)
	gradient.offsets = PackedFloat32Array([0.0, maxf(fade.x, 0.001), fade.y, 1.0])
	gradient.colors = PackedColorArray([Color(color, 0.0 if fade.x > 0.0 else color.a), color, late, Color(late, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	ramp.use_hdr = true
	process.color_ramp = ramp
	particles.process_material = process
	if o.has("mesh"):
		particles.draw_pass_1 = o.mesh
		particles.material_override = load(MATERIALS + material + ".tres")
		process.particle_flag_rotate_y = true
		process.angular_velocity_min = -500.0
		process.angular_velocity_max = 500.0
	else:
		var quad := QuadMesh.new()
		quad.size = o.get("quad", Vector2.ONE)
		if o.has("lift"):
			quad.center_offset = Vector3(0, o.lift, 0)
		particles.draw_pass_1 = quad
		particles.material_override = load(MATERIALS + material + ".tres")
	if o.get("align", false):
		particles.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(particles)
	if o.has("at"):
		particles.position = o.at
	if o.has("medium"):
		particles.set_meta(&"medium", o.medium)
	return particles


func ring(node_name: String, material: String, radius: float, life: float, delay: float = 0.0, height: float = 0.04) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var shape := _shape(node_name, plane, material, life, delay)
	shape.position.y = height
	# Rings lie on the ground or the sea; there is nothing to lie on under water.
	shape.set_meta(&"medium", "air")


func shock(node_name: String, material: String, radius: float, life: float, at: Vector3 = Vector3.ZERO) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	_shape(node_name, quad, material, life, 0.0).position = at


func sheet(node_name: String, material: String, life: float, seed: float = 0.0, delay: float = 0.0) -> void:
	var shape := _shape(node_name, _tube_mesh(), material, life, delay)
	shape.set_instance_shader_parameter(&"seed", seed)
	shape.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))


## A ball of water that flies apart. Its size is in the material.
func bubble(node_name: String, material: String, life: float, at: Vector3 = Vector3.ZERO, delay: float = 0.0) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 88
	ball.rings = 44
	var shape := _shape(node_name, ball, material, life, delay)
	shape.position = at
	shape.custom_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	shape.set_instance_shader_parameter(&"seed", 0.17 * node_name.length())


## A wall of water thrown along the effect's up direction.
func fan(node_name: String, material: String, life: float, seed: float, delay: float = 0.0) -> EffectShape:
	var grid := PlaneMesh.new()
	grid.size = Vector2.ONE
	grid.subdivide_width = 44
	grid.subdivide_depth = 20
	var shape := _shape(node_name, grid, material, life, delay)
	shape.custom_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	shape.set_instance_shader_parameter(&"seed", seed)
	return shape


## Bubbles that take the place of spray when the effect plays under water.
func fizz(amount: int, speed: Vector2, more: Dictionary = {}) -> void:
	var o := {"amount": amount, "life": 1.3, "speed": speed, "spread": 180.0, "damping": 4.0, "gravity": 1.2, "scale": Vector2(0.02, 0.10), "ball": 0.4, "color": Color(0.88, 0.98, 1.0, 0.85), "turbulence": 0.6, "fade": Vector2(0.0, 0.6), "medium": "water"}
	o.merge(more, true)
	sprites(more.get("name", "Fizz"), "bubble", o)


## Ribbons of water that climb round the middle one after another. size is the
## radius, the height and the depth; turns is how far each winds round.
func coil(node_name: String, material: String, count: int, size: Vector3, life: float, turns: float) -> void:
	for i in count:
		var shape := _shape("%s%d" % [node_name, i], _coil_mesh(turns), material, life, i * 0.12)
		shape.is_ribbon = true
		shape.scale = size
		shape.rotation.y = TAU * i / count
		shape.set_instance_shader_parameter(&"seed", i * 0.37)


## UV.x runs up the coil and UV.y across it, as the water_arc shader expects.
func _coil_mesh(turns: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ALONG := 72
	for x in ALONG + 1:
		var along := float(x) / ALONG
		var turn := along * turns * TAU
		var wide := 0.75 + 0.3 * sin(along * PI) + 0.25 * along
		for y in 5:
			var across := y / 4.0
			tool.set_uv(Vector2(along, across))
			tool.set_normal(Vector3(cos(turn), 0.25, sin(turn)).normalized())
			var reach := wide * (1.0 + 0.1 * across)
			tool.add_vertex(Vector3(cos(turn) * reach, along * 0.86 + across * 0.2 * sin(along * PI) + 0.02, sin(turn) * reach))
	for x in ALONG:
		for y in 4:
			var corner := x * 5 + y
			for index: int in [corner, corner + 1, corner + 5, corner + 1, corner + 6, corner + 5]:
				tool.add_index(index)
	return tool.commit()


func flash(color: Color, peak: float, reach: float, life: float, at: Vector3 = Vector3(0, 0.4, 0)) -> void:
	var light := EffectFlash.new()
	light.name = "Flash"
	light.light_color = color
	light.omni_range = reach
	light.peak = peak
	light.life = life
	light.light_specular = 0.6
	light.position = at
	light.visible = false
	_add(light)


func _shape(node_name: String, mesh: Mesh, material: String, life: float, delay: float) -> EffectShape:
	var shape := EffectShape.new()
	shape.name = node_name
	shape.mesh = mesh
	shape.material_override = load(MATERIALS + material + ".tres")
	shape.life = life
	shape.delay = delay
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.visible = false
	_add(shape)
	return shape


func _add(node: Node) -> void:
	holder.add_child(node)
	node.owner = holder


## A grid whose UVs drive the water_sheet shader: around in x, bottom to top in y.
func _tube_mesh() -> Mesh:
	const PATH := "res://assets/environments/effects/tube.res"
	if ResourceLoader.exists(PATH):
		return load(PATH)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 128
	const UP := 16
	for y in UP + 1:
		for x in AROUND + 1:
			var turn := TAU * x / AROUND
			tool.set_uv(Vector2(float(x) / AROUND, float(y) / UP))
			tool.set_normal(Vector3(cos(turn), 0, sin(turn)))
			tool.add_vertex(Vector3(cos(turn), float(y) / UP, sin(turn)))
	for y in UP:
		for x in AROUND:
			var corner := y * (AROUND + 1) + x
			for index: int in [corner, corner + 1, corner + AROUND + 1, corner + 1, corner + AROUND + 2, corner + AROUND + 1]:
				tool.add_index(index)
	var mesh := tool.commit()
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	ResourceSaver.save(mesh, PATH)
	mesh.take_over_path(PATH)
	return mesh


## A bent, uneven splinter: a prism has too regular a look when it tumbles.
func _shard_mesh(size: Vector3) -> Mesh:
	var corners: Array[Vector3] = [
		Vector3(-0.5, -0.35, 0.1), Vector3(0.1, -0.5, -0.4), Vector3(0.5, -0.1, 0.3),
		Vector3(0.25, 0.5, -0.1), Vector3(-0.2, 0.3, 0.5), Vector3(-0.35, 0.15, -0.5)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for index: int in [0, 4, 2, 2, 4, 3, 3, 4, 5, 5, 4, 0, 0, 2, 1, 1, 2, 3, 1, 3, 5, 1, 5, 0]:
		tool.add_vertex(corners[index] * size)
	tool.generate_normals()
	return tool.commit()


# --- The effects ---

func drops(amount: int, speed: Vector2, spread: float, size: Vector2, life: float, more: Dictionary = {}) -> void:
	var o := {"amount": amount, "life": life, "speed": speed, "spread": spread, "scale": size, "gravity": -9.8, "align": true, "quad": Vector2(0.55, 1.5), "fade": Vector2(0.0, 0.75), "vary": 0.5}
	o.merge(more, true)
	sprites(more.get("name", "Drops"), more.get("material", "liquid_drop"), o)


func mist(amount: int, speed: Vector2, size: Vector2, life: float, alpha: float, more: Dictionary = {}) -> void:
	var o := {"amount": amount, "life": life, "speed": speed, "spread": 60.0, "scale": size, "gravity": -1.2, "damping": 2.0, "color": Color(0.9, 0.96, 1.0, alpha), "fade": Vector2(0.08, 0.3), "grow": Vector2(0.5, 1.4)}
	o.merge(more, true)
	sprites(more.get("name", "Mist"), more.get("material", "mist"), o)


## Simulated spray, baked to flipbooks. shape is crown, column or burst and width is
## in metres. Crowns and columns stand on the surface at the effect's origin.
func spray(shape: String, amount: int, width: Vector2, life: float, more: Dictionary = {}) -> void:
	var power: bool = more.get("power", false)
	var o := {"amount": amount, "life": life, "scale": width, "fade": Vector2(0.0, 0.85), "vary": 0.2, "ball": 0.04, "color": Color(0.72, 0.95, 1.0) if power else Color(0.94, 1.0, 1.05)}
	if shape != "burst":
		o.lift = 0.38
		# These pictures stand on a surface.
		o.medium = "air"
	o.merge(more, true)
	sprites(more.get("name", "Spray" + shape.capitalize()), "spray_" + shape + ("_far" if more.get("far", false) else "_power" if power else ""), o)


func _make_all() -> void:
	if begin("splash_small", 1.1):
		spray("crown", 2, Vector2(1.2, 1.6), 0.7)
		sprites("Crowns", "liquid_crown", {"amount": 3, "life": 0.5, "scale": Vector2(0.6, 0.9), "lift": 0.40, "ball": 0.12, "fade": Vector2(0.0, 0.8), "vary": 0.3})
		drops(26, Vector2(1.4, 3.0), 38.0, Vector2(0.018, 0.045), 0.7)
		mist(4, Vector2(0.4, 1.0), Vector2(0.35, 0.6), 0.6, 0.3)
		ring("Ripple", "foam_ring", 0.85, 1.0)
		finish()
	if begin("splash_large", 2.2):
		spray("crown", 3, Vector2(3.4, 4.4), 1.15)
		spray("column", 2, Vector2(2.4, 3.2), 1.25)
		sprites("Crowns", "liquid_crown", {"amount": 7, "life": 0.9, "scale": Vector2(1.4, 2.2), "lift": 0.40, "ring": 0.55, "fade": Vector2(0.0, 0.85), "vary": 0.35})
		drops(110, Vector2(3.0, 6.8), 34.0, Vector2(0.025, 0.075), 1.3, {"ring": 0.4})
		mist(16, Vector2(1.2, 3.2), Vector2(0.9, 1.7), 1.1, 0.4, {"ring": 0.6})
		ring("Ripple", "foam_ring", 2.6, 1.9)
		ring("Ripple2", "foam_ring", 1.7, 1.5, 0.35)
		finish()
	if begin("splash_exit", 1.7):
		spray("column", 3, Vector2(1.7, 2.3), 1.0)
		sprites("Crowns", "liquid_crown", {"amount": 6, "life": 0.75, "scale": Vector2(1.0, 1.7), "lift": 0.40, "ring": 0.35, "fade": Vector2(0.0, 0.8)})
		drops(60, Vector2(2.0, 5.0), 20.0, Vector2(0.02, 0.055), 1.1, {"ring": 0.3})
		mist(7, Vector2(1.0, 2.4), Vector2(0.6, 1.1), 0.8, 0.32)
		ring("Ripple", "foam_ring", 1.7, 1.5)
		finish()
	if begin("bubbles_burst", 2.4):
		sprites("Bubbles", "bubble", {"amount": 70, "life": 2.0, "speed": Vector2(0.6, 2.6), "spread": 180.0, "damping": 2.6, "gravity": 1.9, "scale": Vector2(0.03, 0.12), "ball": 0.3, "turbulence": 0.7, "color": Color(0.85, 0.97, 1.0, 0.85), "fade": Vector2(0.02, 0.7)})
		sprites("Fizz", "bubble", {"amount": 90, "life": 1.3, "speed": Vector2(1.0, 3.4), "spread": 180.0, "damping": 4.0, "gravity": 1.0, "scale": Vector2(0.012, 0.03), "ball": 0.35, "color": Color(0.9, 1.0, 1.0, 0.7)})
		mist(6, Vector2(0.4, 1.4), Vector2(0.7, 1.2), 0.8, 0.22, {"gravity": 0.8, "spread": 180.0})
		finish()
	if begin("hydro_shot_impact", 1.3):
		bubble("Burst", "burst_small", 0.34)
		sheet("Crown", "sheet_power", 0.5, 0.3)
		ring("Pressure", "power_ring", 1.15, 0.4, 0.0, 0.03)
		spray("burst", 2, Vector2(2.0, 2.6), 0.5, {"power": true})
		spray("crown", 1, Vector2(1.9, 2.1), 0.55, {"power": true})
		sprites("Burst", "liquid_burst_power", {"amount": 3, "life": 0.42, "scale": Vector2(1.3, 1.9), "fade": Vector2(0.0, 0.8), "vary": 0.2})
		sprites("Jets", "glow_streak", {"amount": 26, "life": 0.26, "speed": Vector2(6.0, 12.0), "spread": 78.0, "damping": 14.0, "scale": Vector2(0.5, 1.0), "quad": Vector2(0.05, 0.75), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.3)})
		drops(46, Vector2(3.0, 7.5), 72.0, Vector2(0.018, 0.05), 0.85, {"material": "liquid_drop_power"})
		mist(8, Vector2(1.5, 3.5), Vector2(0.5, 1.0), 0.6, 0.34, {"color": Color(0.75, 0.95, 1.0, 0.34)})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.16, "scale": Vector2(1.5, 1.5), "color": Color(0.5, 0.92, 1.0, 0.55), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 5.0, 5.0, 0.28)
		fizz(50, Vector2(2.0, 7.0), {"life": 0.9})
		finish()
	if begin("blade_hit", 0.9):
		sprites("Slash", "glow_streak", {"amount": 2, "life": 0.17, "scale": Vector2(1.0, 1.0), "quad": Vector2(0.16, 2.4), "speed": Vector2(0.01, 0.02), "spread": 180.0, "align": true, "color": Color(0.7, 0.96, 1.0, 1.0), "fade": Vector2(0.0, 0.3), "vary": 0.0})
		spray("burst", 2, Vector2(1.5, 2.0), 0.4, {"power": true})
		sprites("Burst", "liquid_burst_power", {"amount": 1, "life": 0.3, "scale": Vector2(0.9, 1.2), "fade": Vector2(0.0, 0.8)})
		drops(34, Vector2(3.0, 7.0), 80.0, Vector2(0.015, 0.042), 0.6, {"flat": 0.75, "material": "liquid_drop_power"})
		sprites("Sparks", "glow_streak", {"amount": 16, "life": 0.2, "speed": Vector2(5.0, 10.0), "spread": 85.0, "flat": 0.7, "damping": 12.0, "quad": Vector2(0.03, 0.4), "align": true, "color": Color(0.8, 0.97, 1.0), "fade": Vector2(0.0, 0.3)})
		flash(CYAN, 3.0, 3.5, 0.18)
		finish()
	if begin("blood_free_hit", 0.7):
		spray("burst", 2, Vector2(0.8, 1.1), 0.36)
		drops(16, Vector2(1.8, 4.2), 65.0, Vector2(0.012, 0.032), 0.5)
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.1, "scale": Vector2(0.6, 0.6), "color": Color(0.85, 0.97, 1.0, 0.5), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		mist(3, Vector2(0.4, 1.0), Vector2(0.3, 0.5), 0.4, 0.25)
		finish()
	if begin("shield_hit", 0.9):
		ring("Ripple", "power_ring", 0.75, 0.45, 0.0, 0.02)
		ring("Ripple2", "power_ring", 0.5, 0.5, 0.1, 0.03)
		spray("crown", 1, Vector2(1.1, 1.3), 0.45, {"power": true})
		shock("Shock", "shock", 0.8, 0.3)
		drops(22, Vector2(2.0, 4.5), 65.0, Vector2(0.015, 0.035), 0.6, {"material": "liquid_drop_power"})
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.13, "scale": Vector2(0.9, 0.9), "color": Color(0.55, 0.93, 1.0, 0.55), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 2.5, 3.5, 0.2)
		finish()
	if begin("shield_break", 1.8):
		shock("Shock", "shock_strong", 2.6, 0.45, Vector3(0, 0.0, 0))
		spray("burst", 3, Vector2(3.4, 4.4), 0.7, {"power": true, "ball": 0.4})
		sprites("Pieces", "liquid_burst_power", {"amount": 9, "life": 0.6, "speed": Vector2(1.0, 3.2), "spread": 180.0, "scale": Vector2(0.9, 1.6), "ball": 0.95, "fade": Vector2(0.0, 0.8)})
		drops(120, Vector2(2.0, 6.0), 180.0, Vector2(0.02, 0.06), 1.2, {"ball": 1.0, "material": "liquid_drop_power", "radial": Vector2(1.0, 3.0)})
		mist(12, Vector2(1.0, 2.5), Vector2(0.8, 1.4), 0.9, 0.32, {"spread": 180.0, "ball": 0.8})
		flash(CYAN, 5.0, 6.0, 0.35)
		finish()
	if begin("vortex_burst", 1.9):
		# The hero stands in the middle of this one, so all of it is thin and torn.
		bubble("Burst", "burst_vortex", 0.7)
		sheet("Swirl", "sheet_low", 0.9, 0.3)
		spray("crown", 7, Vector2(2.4, 3.6), 1.0, {"far": true, "ring": 2.6, "color": Color(0.95, 1.12, 1.2, 0.45), "at": Vector3(0, -0.6, 0)})
		spray("burst", 9, Vector2(1.4, 2.4), 0.6, {"far": true, "ring": 2.0, "radial": Vector2(3.0, 6.0), "color": Color(1.0, 1.15, 1.2, 0.5)})
		ring("Foam", "foam_ring", 3.8, 1.5, 0.1, -0.7)
		drops(190, Vector2(2.5, 7.0), 60.0, Vector2(0.02, 0.055), 1.3, {"ring": 1.4, "radial": Vector2(1.0, 4.0), "orbit": 14.0, "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6)})
		mist(10, Vector2(1.5, 3.0), Vector2(0.9, 1.6), 0.9, 0.16, {"ring": 2.2, "radial": Vector2(1.0, 3.0)})
		fizz(150, Vector2(2.0, 7.0), {"ball": 0.8})
		flash(CYAN, 4.0, 7.0, 0.5, Vector3(0, 1.0, 0))
		finish()
	if begin("vortex_open", 1.4):
		# Water is pulled in from all round and leaps up; the vortex itself follows.
		sheet("Draw", "sheet_open", 0.7, 0.1)
		coil("Coil", "ribbon", 3, Vector3(1.5, 2.4, 1.5), 0.75, 1.1)
		ring("Pressure", "power_ring", 6.0, 0.55, 0.12)
		ring("Foam", "foam_ring", 5.0, 1.3, 0.1)
		sprites("Pulled", "glow_streak", {"amount": 60, "life": 0.45, "ring": 6.0, "ring_height": 1.2, "speed": Vector2(0.2, 0.6), "radial": Vector2(-13.0, -8.0), "quad": Vector2(0.04, 1.0), "align": true, "color": Color(0.35, 0.85, 1.0, 0.7), "fade": Vector2(0.15, 0.6), "explosive": 0.6, "at": Vector3(0, 0.7, 0)})
		spray("crown", 9, Vector2(1.8, 2.8), 0.8, {"far": true, "ring": 4.6, "color": Color(1.0, 1.2, 1.25, 0.6)})
		drops(110, Vector2(3.0, 7.5), 16.0, Vector2(0.02, 0.055), 1.0, {"ring": 3.4, "orbit": 9.0, "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6)})
		fizz(110, Vector2(0.5, 2.0), {"ring": 4.0, "ring_height": 2.0, "radial": Vector2(-5.0, -2.0), "damping": 1.0})
		flash(CYAN, 5.0, 9.0, 0.6, Vector3(0, 1.0, 0))
		finish()
	if begin("blade_finish", 1.7):
		sheet("Crown", "sheet_low", 0.85, 0.2)
		sheet("Crown2", "sheet_crown", 0.7, 0.6, 0.07)
		bubble("Burst", "burst_small", 0.35)
		ring("Pressure", "power_ring", 3.2, 0.42)
		ring("Foam", "foam_ring", 3.0, 1.5, 0.05)
		spray("crown", 7, Vector2(3.0, 4.6), 1.0, {"power": true, "ring": 1.5, "color": Color(0.95, 1.1, 1.15, 0.85)})
		spray("column", 3, Vector2(1.9, 2.8), 0.95, {"power": true, "ring": 0.4, "color": Color(0.95, 1.1, 1.15, 0.85)})
		sprites("Jets", "glow_streak", {"amount": 30, "life": 0.28, "speed": Vector2(7.0, 13.0), "spread": 85.0, "flat": 0.6, "damping": 14.0, "quad": Vector2(0.05, 0.8), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.3), "at": Vector3(0, 0.15, 0)})
		drops(170, Vector2(3.5, 9.0), 50.0, Vector2(0.03, 0.08), 1.2, {"ring": 0.7, "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6)})
		mist(10, Vector2(1.5, 4.0), Vector2(0.8, 1.5), 0.9, 0.28, {"ring": 0.7})
		fizz(130, Vector2(2.0, 7.0))
		flash(CYAN, 6.0, 7.0, 0.35, Vector3(0, 0.6, 0))
		finish()
	if begin("shield_raise", 1.0):
		# Spawned at the hero's chest.
		bubble("Burst", "burst_raise", 0.42)
		coil("Coil", "ribbon", 2, Vector3(0.95, 1.9, 0.95), 0.5, 1.0)
		for part: Node3D in holder.get_children():
			if part.name.begins_with("Coil"):
				part.position.y = -0.9
		ring("Foam", "foam_ring", 1.9, 0.8, 0.0, -0.85)
		ring("Pressure", "power_ring", 1.9, 0.35, 0.0, -0.8)
		sprites("Streaks", "glow_streak", {"amount": 22, "life": 0.26, "speed": Vector2(3.0, 6.0), "spread": 180.0, "ball": 0.9, "radial": Vector2(2.0, 4.0), "damping": 9.0, "quad": Vector2(0.03, 0.5), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.3)})
		drops(60, Vector2(1.5, 4.5), 180.0, Vector2(0.015, 0.04), 0.7, {"ball": 0.9, "radial": Vector2(1.0, 3.0), "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.4)})
		fizz(60, Vector2(1.0, 4.0), {"ball": 0.9, "life": 0.9})
		flash(CYAN, 3.5, 5.0, 0.3, Vector3.ZERO)
		finish()
	if begin("shield_wave", 1.4):
		# The answer to a perfect block: it reaches 5 m. Spawned at the hero's chest.
		sheet("Wave", "sheet_wave", 0.62, 0.0)
		sheet("Wave2", "sheet_wave", 0.6, 0.47, 0.08)
		for part: Node3D in holder.get_children():
			part.position.y = -0.8
		bubble("Burst", "burst_wave", 0.5)
		ring("Pressure", "power_ring", 5.2, 0.42, 0.0, -0.8)
		ring("Foam", "foam_ring", 5.0, 1.2, 0.05, -0.82)
		sprites("Streaks", "glow_streak", {"amount": 44, "life": 0.32, "speed": Vector2(9.0, 16.0), "spread": 180.0, "flat": 0.85, "damping": 16.0, "ball": 0.7, "quad": Vector2(0.05, 1.0), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.3)})
		spray("burst", 12, Vector2(1.2, 2.0), 0.5, {"far": true, "ring": 1.4, "radial": Vector2(6.0, 9.0), "damping": 6.0, "color": Color(1.0, 1.15, 1.2, 0.6)})
		drops(150, Vector2(2.0, 5.0), 60.0, Vector2(0.02, 0.05), 1.0, {"ring": 1.0, "radial": Vector2(4.0, 9.0), "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6)})
		fizz(150, Vector2(3.0, 10.0))
		flash(CYAN, 7.0, 9.0, 0.35, Vector3.ZERO)
		finish()
	if begin("shot_charge", 0.6):
		coil("Coil", "ribbon", 3, Vector3(0.22, 0.34, 0.22), 0.34, 1.2)
		for part: Node3D in holder.get_children():
			part.position.y = -0.16
		sprites("Pulled", "glow_streak", {"amount": 22, "life": 0.24, "ball": 0.7, "speed": Vector2(0.01, 0.05), "radial": Vector2(-3.6, -2.2), "quad": Vector2(0.018, 0.22), "align": true, "color": Color(0.35, 0.85, 1.0, 0.9), "fade": Vector2(0.15, 0.6), "explosive": 0.4})
		sprites("Gathered", "spray_drop", {"amount": 26, "life": 0.26, "ball": 0.55, "speed": Vector2(0.01, 0.1), "radial": Vector2(-2.6, -1.4), "orbit": 8.0, "scale": Vector2(0.012, 0.028), "quad": Vector2(0.8, 2.2), "align": true, "color": Color(0.95, 1.1, 1.15), "fade": Vector2(0.1, 0.7), "explosive": 0.4})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.36, "scale": Vector2(0.5, 0.5), "color": Color(0.45, 0.9, 1.0, 0.5), "fade": Vector2(0.6, 0.8), "vary": 0.0, "grow": Vector2(0.2, 1.1)})
		flash(CYAN, 1.8, 2.5, 0.35, Vector3.ZERO)
		finish()
	if begin("dodge_water", 0.8):
		# Up is up. Water kicked off the ground by the feet: low, so the hero stays in view.
		sprites("Crowns", "liquid_crown", {"amount": 3, "life": 0.4, "scale": Vector2(0.35, 0.6), "lift": 0.4, "ring": 0.35, "color": Color(1, 1, 1, 0.8), "fade": Vector2(0.0, 0.7)})
		drops(34, Vector2(1.0, 2.4), 62.0, Vector2(0.012, 0.03), 0.45, {"ring": 0.3, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.0)})
		mist(4, Vector2(0.3, 0.8), Vector2(0.25, 0.45), 0.45, 0.16, {"ring": 0.3, "spread": 80.0})
		ring("Ripple", "foam_ring", 0.95, 0.7, 0.0, 0.03)
		fizz(26, Vector2(0.4, 1.4), {"life": 0.7})
		finish()
	if begin("dodge_streaks", 0.5):
		# Up points back along the dash. Thin lines of water past both sides, none in the middle.
		sprites("Streaks", "spray_drop", {"amount": 22, "life": 0.3, "ring": 0.62, "speed": Vector2(1.2, 3.2), "spread": 4.0, "scale": Vector2(0.03, 0.055), "quad": Vector2(0.5, 5.5), "align": true, "color": Color(0.9, 1.05, 1.12, 0.6), "fade": Vector2(0.1, 0.4), "explosive": 0.6, "medium": "air"})
		sprites("Bubbles", "bubble", {"amount": 44, "life": 0.7, "ring": 0.6, "speed": Vector2(0.6, 2.2), "spread": 14.0, "damping": 2.0, "gravity": 0.6, "scale": Vector2(0.012, 0.04), "color": Color(0.88, 0.98, 1.0, 0.7), "fade": Vector2(0.05, 0.5), "medium": "water"})
		sprites("Lines", "glow_streak", {"amount": 10, "life": 0.22, "ring": 0.66, "speed": Vector2(2.0, 4.0), "spread": 3.0, "quad": Vector2(0.012, 0.6), "align": true, "color": Color(0.4, 0.88, 1.0, 0.5), "fade": Vector2(0.1, 0.4)})
		finish()
	if begin("hit_spray", 0.8):
		# Up is the way the blow travels: water bursts out behind whoever took it.
		spray("burst", 1, Vector2(1.0, 1.3), 0.36, {"power": true})
		drops(30, Vector2(3.0, 7.5), 34.0, Vector2(0.014, 0.036), 0.55, {"ball": 0.15, "material": "liquid_drop_power"})
		sprites("Sparks", "glow_streak", {"amount": 9, "life": 0.16, "speed": Vector2(5.0, 9.0), "spread": 42.0, "damping": 14.0, "quad": Vector2(0.022, 0.34), "align": true, "color": Color(0.75, 0.96, 1.0), "fade": Vector2(0.0, 0.3)})
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.09, "scale": Vector2(0.9, 0.9), "color": Color(0.85, 0.98, 1.0, 0.7), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		fizz(28, Vector2(1.5, 5.0), {"life": 0.7, "spread": 45.0})
		finish()
	if begin("hit_burst", 1.2):
		bubble("Burst", "burst_small", 0.3)
		shock("Shock", "shock_strong", 1.7, 0.28)
		spray("burst", 3, Vector2(1.7, 2.5), 0.5, {"power": true, "ball": 0.2})
		drops(80, Vector2(4.0, 11.0), 42.0, Vector2(0.018, 0.05), 0.8, {"ball": 0.25, "material": "liquid_drop_power"})
		sprites("Sparks", "glow_streak", {"amount": 24, "life": 0.22, "speed": Vector2(8.0, 15.0), "spread": 70.0, "damping": 15.0, "quad": Vector2(0.035, 0.6), "align": true, "color": Color(0.75, 0.96, 1.0), "fade": Vector2(0.0, 0.3)})
		mist(6, Vector2(1.5, 4.0), Vector2(0.6, 1.1), 0.6, 0.26, {"spread": 40.0})
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.12, "scale": Vector2(1.9, 1.9), "color": Color(0.8, 0.97, 1.0, 0.75), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		fizz(70, Vector2(2.0, 8.0), {"life": 0.9, "spread": 60.0})
		flash(CYAN, 5.0, 5.5, 0.2, Vector3.ZERO)
		finish()
	if begin("super_charge", 1.5):
		# Spawned at the middle of the body: the sea winds itself in.
		coil("Coil", "ribbon", 4, Vector3(1.5, 2.5, 1.5), 1.0, 1.6)
		for part: Node3D in holder.get_children():
			part.position.y = -1.2
		sprites("Pulled", "glow_streak", {"amount": 90, "life": 0.55, "ring": 4.2, "ring_height": 3.2, "speed": Vector2(0.1, 0.4), "radial": Vector2(-8.5, -5.5), "quad": Vector2(0.03, 0.75), "align": true, "color": Color(0.35, 0.88, 1.0, 0.85), "fade": Vector2(0.2, 0.7), "explosive": 0.15})
		sprites("Bubbles", "bubble", {"amount": 170, "life": 0.85, "ring": 3.0, "ring_height": 2.6, "speed": Vector2(0.1, 0.6), "radial": Vector2(-3.6, -2.0), "orbit": 9.0, "scale": Vector2(0.02, 0.09), "color": Color(0.88, 0.98, 1.0, 0.85), "fade": Vector2(0.1, 0.7), "explosive": 0.2})
		sprites("Core", "glow_dot", {"amount": 1, "life": 1.0, "scale": Vector2(2.4, 2.4), "color": Color(0.35, 0.88, 1.0, 0.32), "fade": Vector2(0.75, 0.85), "vary": 0.0, "grow": Vector2(0.15, 1.2)})
		flash(CYAN, 3.5, 6.0, 1.1, Vector3.ZERO)
		finish()
	if begin("super_launch", 2.2):
		# Under water, at the feet: the push that throws the hero up.
		bubble("Burst", "burst_vortex", 0.55)
		shock("Shock", "shock_strong", 5.0, 0.5)
		sprites("Bubbles", "bubble", {"amount": 260, "life": 1.7, "dir": Vector3.DOWN, "speed": Vector2(2.0, 11.0), "spread": 62.0, "damping": 6.0, "gravity": 2.4, "scale": Vector2(0.03, 0.17), "ball": 0.6, "color": Color(0.88, 0.98, 1.0, 0.85), "turbulence": 0.7, "fade": Vector2(0.0, 0.6)})
		sprites("Rush", "glow_streak", {"amount": 50, "life": 0.4, "speed": Vector2(9.0, 20.0), "spread": 14.0, "damping": 10.0, "ball": 0.7, "quad": Vector2(0.05, 1.5), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.4)})
		mist(14, Vector2(1.0, 4.0), Vector2(1.2, 2.2), 1.0, 0.26, {"spread": 180.0, "gravity": 0.8})
		flash(CYAN, 9.0, 11.0, 0.45, Vector3.ZERO)
		finish()
	if begin("super_breach", 4.2):
		# On the surface: the sea stands up in a tower and rolls away in rings.
		sheet("Tower", "sheet_tower", 1.7, 0.2)
		sheet("Tower2", "sheet_tower", 1.45, 0.63, 0.16)
		sheet("Crown", "sheet_wide", 1.25, 0.4, 0.05)
		for part: MeshInstance3D in holder.get_children():
			part.custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 16, 16))
		spray("column", 5, Vector2(6.0, 8.5), 2.1, {"quad": Vector2(1.0, 1.9), "lift": 0.75, "color": Color(0.95, 1.05, 1.1, 0.85)})
		spray("column", 4, Vector2(3.6, 5.2), 1.7, {"name": "SprayColumnInner", "power": true, "far": true, "quad": Vector2(1.0, 2.4), "lift": 0.95, "ring": 0.7})
		spray("crown", 14, Vector2(4.0, 6.4), 1.6, {"ring": 2.4, "color": Color(0.95, 1.05, 1.1, 0.8)})
		drops(420, Vector2(7.0, 21.0), 17.0, Vector2(0.035, 0.10), 2.8, {"ring": 0.9, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.6)})
		drops(200, Vector2(5.0, 11.0), 52.0, Vector2(0.03, 0.08), 1.9, {"name": "DropsWide", "ring": 1.6, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.6)})
		mist(26, Vector2(3.0, 11.0), Vector2(1.8, 3.6), 2.3, 0.34, {"spread": 26.0, "ring": 0.8})
		mist(16, Vector2(2.0, 5.0), Vector2(1.6, 2.8), 1.8, 0.26, {"name": "MistLow", "ring": 2.6, "radial": Vector2(2.0, 5.0)})
		ring("Foam", "foam_ring", 9.0, 3.6)
		ring("Foam2", "foam_ring", 6.0, 3.0, 0.35)
		ring("Foam3", "foam_ring", 3.4, 2.4, 0.8)
		ring("Pressure", "power_ring", 8.0, 0.7)
		flash(CYAN, 8.0, 16.0, 0.7, Vector3(0, 1.5, 0))
		for part in holder.get_children():
			if part is GPUParticles3D:
				(part as GPUParticles3D).visibility_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 30, 24))
		finish()
	if begin("super_shed", 1.6):
		# Water that falls off the hero on the way up. Up is up.
		drops(60, Vector2(0.4, 2.0), 180.0, Vector2(0.02, 0.055), 1.3, {"ball": 0.4, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.8)})
		mist(5, Vector2(0.2, 0.8), Vector2(0.6, 1.1), 0.9, 0.2, {"spread": 180.0, "ball": 0.3})
		sprites("Glints", "glow_dot", {"amount": 14, "life": 0.8, "speed": Vector2(0.3, 1.4), "spread": 180.0, "gravity": -4.0, "scale": Vector2(0.02, 0.055), "ball": 0.4, "color": Color(0.5, 0.92, 1.0, 0.8)})
		finish()
	if begin("surge_gather", 1.3):
		# Before the hero: the sea is drawn together into a head.
		coil("Coil", "ribbon", 3, Vector3(1.3, 2.4, 1.3), 0.7, 1.4)
		sprites("Pulled", "glow_streak", {"amount": 70, "life": 0.5, "ball": 4.0, "speed": Vector2(0.05, 0.2), "radial": Vector2(-8.0, -5.0), "quad": Vector2(0.035, 0.9), "align": true, "color": Color(0.35, 0.88, 1.0, 0.85), "fade": Vector2(0.2, 0.7), "explosive": 0.3, "at": Vector3(0, 1.0, 0)})
		drops(90, Vector2(2.0, 6.0), 20.0, Vector2(0.02, 0.05), 0.9, {"ring": 1.5, "orbit": 12.0, "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6)})
		fizz(90, Vector2(0.4, 2.0), {"ball": 2.6, "radial": Vector2(-3.5, -1.5)})
		flash(CYAN, 5.0, 8.0, 0.8, Vector3(0, 1.2, 0))
		finish()
	if begin("surge_break", 2.4):
		# Where the serpent ends: it falls apart into a wave.
		bubble("Burst", "burst_wave", 0.6)
		shock("Shock", "shock_strong", 6.0, 0.5)
		spray("burst", 9, Vector2(3.0, 5.0), 0.8, {"power": true, "far": true, "ball": 1.4, "radial": Vector2(2.0, 5.0)})
		drops(260, Vector2(5.0, 13.0), 180.0, Vector2(0.03, 0.08), 1.5, {"ball": 1.0, "material": "spray_drop", "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6)})
		mist(16, Vector2(2.0, 5.0), Vector2(1.4, 2.6), 1.3, 0.3, {"spread": 180.0, "ball": 1.0})
		fizz(200, Vector2(3.0, 11.0), {"ball": 1.2, "life": 1.7})
		flash(CYAN, 10.0, 14.0, 0.5, Vector3.ZERO)
		finish()
	if begin("surf_carve", 1.3):
		# Up is the way the water flies: outwards and up from the turn.
		fan("Wall", "fan_carve", 0.85, 0.1)
		fan("Wall2", "fan_carve", 0.8, 0.55, 0.07)
		spray("burst", 5, Vector2(1.1, 1.9), 0.55, {"speed": Vector2(2.5, 5.0), "spread": 22.0, "gravity": -5.0, "ball": 0.3, "color": Color(0.95, 1.05, 1.1, 0.7)})
		drops(95, Vector2(3.5, 8.0), 24.0, Vector2(0.018, 0.05), 1.1, {"ball": 0.4, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.6)})
		mist(9, Vector2(2.0, 4.5), Vector2(0.6, 1.2), 0.8, 0.3, {"spread": 24.0, "gravity": -3.0})
		finish()
	if begin("surf_land", 2.0):
		sheet("Crown", "sheet_low", 0.95, 0.15)
		sheet("Crown2", "sheet_crown", 0.8, 0.7, 0.09)
		spray("crown", 8, Vector2(3.0, 4.6), 1.1, {"ring": 0.9, "color": Color(0.95, 1.05, 1.1, 0.8)})
		ring("Ripple", "foam_ring", 3.6, 1.9)
		ring("Ripple2", "foam_ring", 2.5, 1.6, 0.2)
		drops(190, Vector2(3.0, 8.0), 40.0, Vector2(0.028, 0.075), 1.45, {"ring": 0.7, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.6)})
		mist(12, Vector2(1.5, 3.8), Vector2(0.8, 1.5), 1.1, 0.3, {"ring": 0.9})
		finish()
	if begin("plunge", 2.5):
		sheet("Cavity", "sheet_low", 0.8, 0.35)
		sheet("Jet", "sheet_column", 1.0, 0.6, 0.28)
		spray("crown", 8, Vector2(3.4, 5.4), 1.15, {"ring": 1.1, "color": Color(0.95, 1.05, 1.1, 0.75)})
		spray("column", 4, Vector2(2.2, 3.4), 1.3, {"quad": Vector2(1.0, 1.7), "lift": 0.65, "color": Color(0.95, 1.05, 1.1, 0.8)})
		drops(220, Vector2(3.5, 10.5), 28.0, Vector2(0.03, 0.08), 1.6, {"ring": 0.6, "material": "spray_drop", "color": Color(1.0, 1.05, 1.1), "quad": Vector2(0.8, 2.6)})
		mist(14, Vector2(1.5, 4.0), Vector2(0.8, 1.6), 1.1, 0.34, {"ring": 0.5})
		ring("Ripple", "foam_ring", 3.4, 2.1)
		ring("Ripple2", "foam_ring", 2.2, 1.7, 0.4)
		# Seen from below: the cloud of air dragged down.
		sprites("Bubbles", "bubble", {"amount": 120, "life": 1.9, "dir": Vector3.DOWN, "speed": Vector2(1.5, 6.0), "spread": 24.0, "damping": 4.0, "gravity": 2.0, "scale": Vector2(0.03, 0.13), "ball": 0.4, "turbulence": 0.7, "color": Color(0.87, 0.98, 1.0, 0.85), "fade": Vector2(0.02, 0.7), "at": Vector3(0, -0.5, 0)})
		finish()
	if begin("launch_burst", 2.0):
		spray("column", 3, Vector2(3.2, 4.0), 1.35)
		spray("crown", 2, Vector2(3.0, 3.8), 1.05)
		sprites("Crowns", "liquid_crown", {"amount": 5, "life": 0.85, "scale": Vector2(1.6, 2.6), "lift": 0.4, "ring": 0.4, "fade": Vector2(0.0, 0.85)})
		drops(110, Vector2(4.0, 9.0), 16.0, Vector2(0.025, 0.07), 1.4, {"ring": 0.3})
		mist(14, Vector2(1.5, 4.5), Vector2(0.9, 1.6), 1.0, 0.4, {"spread": 35.0})
		ring("Ripple", "foam_ring", 2.8, 1.6)
		ring("Pressure", "power_ring", 2.0, 0.4)
		finish()
	if begin("dash_burst", 1.2):
		# Up is the direction the dash pushed the water, away from the travel.
		bubble("Burst", "burst_small", 0.32)
		spray("burst", 1, Vector2(1.7, 1.9), 0.45, {"power": true})
		coil("Coil", "ribbon_wake", 2, Vector3(0.45, 2.4, 0.45), 0.5, 0.9)
		sprites("Bubbles", "bubble", {"amount": 60, "life": 0.9, "speed": Vector2(2.0, 7.0), "spread": 24.0, "damping": 6.0, "scale": Vector2(0.02, 0.08), "ball": 0.25, "color": Color(0.88, 0.98, 1.0, 0.8)})
		sprites("Streaks", "glow_streak", {"amount": 14, "life": 0.25, "speed": Vector2(5.0, 9.0), "spread": 18.0, "damping": 10.0, "ball": 0.3, "quad": Vector2(0.03, 0.8), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.3)})
		mist(6, Vector2(1.5, 4.0), Vector2(0.6, 1.0), 0.5, 0.28, {"spread": 20.0, "gravity": 0.0})
		finish()
	if begin("muzzle_flash", 0.35):
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.05, "scale": Vector2(0.42, 0.42), "color": Color(1.0, 0.75, 0.4, 0.9), "fade": Vector2(0.0, 0.5), "vary": 0.0})
		sprites("Tongue", "glow_streak", {"amount": 5, "life": 0.06, "speed": Vector2(1.0, 4.0), "spread": 16.0, "quad": Vector2(0.12, 0.55), "lift": 0.22, "align": true, "color": Color(1.0, 0.7, 0.32), "fade": Vector2(0.0, 0.5)})
		sprites("Smoke", "mist", {"amount": 3, "life": 0.3, "speed": Vector2(0.5, 1.6), "spread": 12.0, "damping": 3.0, "scale": Vector2(0.12, 0.26), "color": Color(0.55, 0.55, 0.57, 0.25), "grow": Vector2(0.5, 1.6)})
		flash(Color(1.0, 0.72, 0.4), 3.0, 4.0, 0.07, Vector3(0, 0.1, 0))
		finish()
	if begin("bullet_impact", 0.7):
		sprites("Sparks", "glow_streak", {"amount": 12, "life": 0.28, "speed": Vector2(2.5, 7.0), "spread": 55.0, "gravity": -9.0, "quad": Vector2(0.014, 0.16), "align": true, "color": Color(1.0, 0.78, 0.42), "late": Color(1.0, 0.35, 0.1), "fade": Vector2(0.0, 0.4)})
		sprites("Dust", "mist", {"amount": 5, "life": 0.55, "speed": Vector2(0.6, 1.8), "spread": 32.0, "damping": 3.0, "scale": Vector2(0.14, 0.32), "color": Color(0.62, 0.59, 0.55, 0.5), "grow": Vector2(0.5, 1.8)})
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.06, "scale": Vector2(0.28, 0.28), "color": Color(1.0, 0.85, 0.6, 0.8), "fade": Vector2(0.0, 0.4), "vary": 0.0})
		finish()
	if begin("explosion", 2.6):
		shock("Shock", "shock_warm", 3.6, 0.4, Vector3(0, 0.6, 0))
		sprites("Fire", "fire", {"amount": 16, "life": 0.55, "speed": Vector2(1.5, 4.5), "spread": 180.0, "damping": 5.0, "gravity": 1.5, "scale": Vector2(1.5, 2.8), "ball": 0.6, "color": Color(1.0, 0.52, 0.13, 0.95), "late": Color(0.5, 0.07, 0.015, 0.8), "fade": Vector2(0.0, 0.55), "grow": Vector2(0.5, 1.5)})
		sprites("Heart", "glow_dot", {"amount": 3, "life": 0.22, "scale": Vector2(1.4, 2.2), "ball": 0.3, "color": Color(1.0, 0.72, 0.35, 0.9), "fade": Vector2(0.0, 0.3)})
		sprites("Smoke", "mist", {"amount": 24, "life": 2.2, "speed": Vector2(0.8, 2.6), "spread": 180.0, "damping": 1.8, "gravity": 1.0, "scale": Vector2(1.8, 3.4), "ball": 0.7, "color": Color(0.12, 0.12, 0.13, 0.75), "late": Color(0.22, 0.22, 0.24, 0.45), "fade": Vector2(0.1, 0.4), "grow": Vector2(0.5, 1.9), "explosive": 0.85})
		sprites("Sparks", "glow_streak", {"amount": 44, "life": 0.9, "speed": Vector2(4.0, 11.0), "spread": 180.0, "damping": 3.0, "gravity": -7.0, "quad": Vector2(0.025, 0.28), "align": true, "color": Color(1.0, 0.75, 0.35), "late": Color(1.0, 0.3, 0.08), "fade": Vector2(0.0, 0.5)})
		sprites("Debris", "metal_shard", {"amount": 14, "life": 1.3, "speed": Vector2(3.0, 7.5), "spread": 75.0, "gravity": -9.8, "scale": Vector2(0.5, 1.4), "mesh": _shard_mesh(Vector3(0.12, 0.2, 0.05))})
		flash(Color(1.0, 0.62, 0.3), 9.0, 11.0, 0.4, Vector3(0, 0.8, 0))
		finish()
	if begin("explosion_large", 5.5):
		shock("Shock", "shock_wide", 9.0, 0.55, Vector3(0, 1.4, 0))
		sprites("Fire", "fire_puff", {"amount": 36, "life": 0.85, "speed": Vector2(1.0, 10.0), "spread": 180.0, "damping": 9.0, "gravity": 3.5, "scale": Vector2(3.2, 6.0), "ball": 1.3, "color": Color(1.0, 0.36, 0.06, 1.0), "late": Color(0.42, 0.05, 0.01, 0.9), "fade": Vector2(0.0, 0.55), "grow": Vector2(0.4, 1.35), "at": Vector3(0, 1.0, 0)})
		sprites("Heart", "glow_dot", {"amount": 4, "life": 0.3, "scale": Vector2(3.5, 5.5), "ball": 0.7, "color": Color(1.0, 0.62, 0.25, 0.32), "fade": Vector2(0.0, 0.3), "at": Vector3(0, 1.2, 0)})
		sprites("Smoke", "smoke_puff", {"amount": 48, "life": 4.8, "speed": Vector2(1.5, 7.5), "spread": 180.0, "damping": 3.6, "gravity": 1.5, "scale": Vector2(4.0, 7.5), "ball": 1.4, "color": Color(0.05, 0.046, 0.045, 0.95), "late": Color(0.11, 0.11, 0.115, 0.7), "fade": Vector2(0.13, 0.5), "grow": Vector2(0.4, 1.7), "explosive": 0.86, "at": Vector3(0, 1.2, 0)})
		sprites("Sparks", "glow_streak", {"amount": 90, "life": 1.5, "speed": Vector2(8.0, 24.0), "spread": 85.0, "damping": 4.0, "gravity": -8.0, "quad": Vector2(0.05, 0.6), "align": true, "color": Color(1.0, 0.72, 0.32), "late": Color(1.0, 0.28, 0.07), "fade": Vector2(0.0, 0.5)})
		sprites("Embers", "glow_dot", {"amount": 50, "life": 3.6, "speed": Vector2(1.0, 6.0), "spread": 180.0, "damping": 2.0, "gravity": 0.4, "turbulence": 1.5, "ball": 1.5, "scale": Vector2(0.04, 0.10), "color": Color(1.0, 0.5, 0.15), "late": Color(1.0, 0.2, 0.04), "fade": Vector2(0.05, 0.5), "at": Vector3(0, 1.5, 0)})
		sprites("Debris", "metal_shard", {"amount": 26, "life": 2.4, "speed": Vector2(6.0, 15.0), "spread": 65.0, "gravity": -9.8, "scale": Vector2(1.0, 3.2), "mesh": _shard_mesh(Vector3(0.16, 0.26, 0.05))})
		flash(Color(1.0, 0.62, 0.3), 7.0, 26.0, 0.65, Vector3(0, 2.0, 0))
		finish()
	if begin("drone_sparks", 0.8):
		sprites("Sparks", "glow_streak", {"amount": 24, "life": 0.42, "speed": Vector2(2.0, 6.0), "spread": 180.0, "gravity": -8.0, "damping": 1.5, "quad": Vector2(0.016, 0.2), "align": true, "color": Color(0.75, 0.9, 1.0), "late": Color(0.3, 0.55, 1.0), "fade": Vector2(0.0, 0.4)})
		sprites("Arc", "glow_dot", {"amount": 3, "life": 0.09, "scale": Vector2(0.3, 0.6), "ball": 0.12, "color": Color(0.6, 0.8, 1.0, 0.8), "fade": Vector2(0.0, 0.3), "explosive": 0.4})
		sprites("Smoke", "mist", {"amount": 4, "life": 0.7, "speed": Vector2(0.3, 0.9), "spread": 40.0, "gravity": 0.8, "scale": Vector2(0.25, 0.45), "color": Color(0.25, 0.26, 0.28, 0.4), "grow": Vector2(0.6, 1.8)})
		flash(Color(0.6, 0.8, 1.0), 2.5, 3.5, 0.12)
		finish()
	if begin("crystal_shatter", 1.9):
		sprites("Shards", "crystal_shard", {"amount": 34, "life": 1.4, "speed": Vector2(2.0, 5.5), "spread": 85.0, "gravity": -6.5, "damping": 0.8, "scale": Vector2(0.35, 1.3), "ball": 0.3, "mesh": _shard_mesh(Vector3(0.09, 0.24, 0.07)), "grow": Vector2(1.0, 0.0)})
		sprites("Glints", "glow_dot", {"amount": 46, "life": 1.1, "speed": Vector2(0.8, 3.6), "spread": 180.0, "damping": 2.5, "scale": Vector2(0.03, 0.09), "ball": 0.3, "color": Color(0.45, 0.95, 1.0), "turbulence": 0.6, "fade": Vector2(0.0, 0.5)})
		sprites("Dust", "mist", {"amount": 8, "life": 0.9, "speed": Vector2(0.6, 1.8), "spread": 180.0, "damping": 2.0, "scale": Vector2(0.5, 0.9), "color": Color(0.55, 0.92, 1.0, 0.3), "grow": Vector2(0.6, 1.7)})
		shock("Shock", "shock_strong", 1.7, 0.35)
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.18, "scale": Vector2(2.0, 2.0), "color": Color(0.5, 0.95, 1.0, 0.6), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 6.0, 6.0, 0.4)
		finish()
	if begin("pylon_break", 3.0):
		shock("Shock", "pressure_ring_cold", 5.0, 0.6, Vector3(0, 0.5, 0))
		shock("Pulse", "pressure_ring", 7.5, 0.8)
		sprites("Metal", "metal_shard", {"amount": 34, "life": 2.2, "speed": Vector2(3.0, 9.0), "spread": 80.0, "gravity": -5.0, "damping": 0.6, "scale": Vector2(0.4, 1.4), "ball": 0.6, "mesh": _shard_mesh(Vector3(0.24, 0.36, 0.05)), "grow": Vector2(1.0, 0.0)})
		sprites("Shards", "crystal_shard", {"amount": 26, "life": 1.8, "speed": Vector2(3.0, 8.0), "spread": 85.0, "gravity": -4.0, "damping": 0.8, "scale": Vector2(0.6, 1.8), "ball": 0.5, "mesh": _shard_mesh(Vector3(0.12, 0.34, 0.08)), "grow": Vector2(1.0, 0.0)})
		sprites("Sparks", "glow_streak", {"amount": 60, "life": 0.8, "speed": Vector2(6.0, 16.0), "spread": 180.0, "damping": 9.0, "quad": Vector2(0.05, 0.8), "align": true, "color": Color(0.5, 0.92, 1.0), "late": Color(0.15, 0.5, 1.0), "fade": Vector2(0.0, 0.4)})
		sprites("Smoke", "mist", {"amount": 14, "life": 2.4, "speed": Vector2(0.8, 3.0), "spread": 180.0, "damping": 1.8, "gravity": 0.6, "scale": Vector2(1.3, 2.4), "ball": 0.6, "color": Color(0.16, 0.22, 0.27, 0.6), "grow": Vector2(0.6, 1.8)})
		sprites("Bubbles", "bubble", {"amount": 80, "life": 2.4, "speed": Vector2(1.0, 5.0), "spread": 180.0, "damping": 3.0, "gravity": 1.6, "scale": Vector2(0.04, 0.16), "ball": 0.6, "color": Color(0.85, 0.97, 1.0, 0.8), "turbulence": 0.7})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.3, "scale": Vector2(4.5, 4.5), "color": Color(0.5, 0.92, 1.0, 0.6), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 12.0, 16.0, 0.6, Vector3(0, 0.5, 0))
		finish()
	if begin("unlock_burst", 3.0):
		coil("Coil", "ribbon", 3, Vector3(0.75, 2.1, 0.75), 1.5, 2.2)
		ring("Ring", "power_ring", 2.4, 0.9)
		ring("Ring2", "power_ring", 3.2, 1.2, 0.5)
		sprites("Motes", "glow_dot", {"amount": 90, "life": 2.2, "speed": Vector2(0.8, 2.6), "spread": 14.0, "ring": 0.8, "ring_height": 0.3, "orbit": 3.5, "scale": Vector2(0.03, 0.085), "color": Color(0.45, 0.93, 1.0), "explosive": 0.35, "turbulence": 0.4, "fade": Vector2(0.1, 0.6)})
		sprites("Drops", "liquid_blob_power", {"amount": 16, "life": 1.8, "speed": Vector2(0.9, 2.0), "spread": 12.0, "ring": 0.7, "orbit": 3.0, "scale": Vector2(0.08, 0.2), "explosive": 0.4, "fade": Vector2(0.1, 0.8)})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.7, "scale": Vector2(3.0, 3.0), "color": Color(0.35, 0.85, 1.0, 0.3), "fade": Vector2(0.15, 0.3), "vary": 0.0, "at": Vector3(0, 1.0, 0)})
		flash(CYAN, 4.0, 7.0, 1.4, Vector3(0, 1.0, 0))
		finish()
	if begin("heal_burst", 1.8):
		coil("Coil", "ribbon", 2, Vector3(0.6, 1.9, 0.6), 1.1, 1.5)
		sprites("Motes", "glow_dot", {"amount": 46, "life": 1.4, "speed": Vector2(0.7, 1.9), "spread": 10.0, "ring": 0.55, "ring_height": 0.8, "orbit": 2.0, "scale": Vector2(0.025, 0.07), "color": Color(0.5, 1.0, 0.86), "explosive": 0.5, "fade": Vector2(0.1, 0.6)})
		ring("Ring", "power_ring", 1.2, 0.8)
		flash(Color(0.45, 1.0, 0.85), 2.0, 4.0, 0.9, Vector3(0, 0.9, 0))
		finish()
	if begin("footstep_wet", 0.6):
		spray("crown", 1, Vector2(0.5, 0.65), 0.42)
		drops(10, Vector2(0.7, 1.7), 60.0, Vector2(0.008, 0.02), 0.4)
		ring("Ripple", "foam_ring", 0.3, 0.55, 0.0, 0.015)
		finish()
