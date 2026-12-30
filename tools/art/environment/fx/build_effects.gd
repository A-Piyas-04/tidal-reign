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

var holder: OneShotEffect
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
		_shader_material("liquid_crown" + power, "liquid_sprite", {"shape_texture": "splash_crown", "sheet": Vector2i(8, 4), "facing_mode": 2, "power": glow, "churn": 0.45})
		_shader_material("liquid_burst" + power, "liquid_sprite", {"shape_texture": "splash_burst", "sheet": Vector2i(8, 4), "facing_mode": 1, "power": glow, "churn": 0.35})
		_shader_material("liquid_blob" + power, "liquid_sprite", {"shape_texture": "splash_blob", "sheet": Vector2i(8, 4), "facing_mode": 1, "power": glow, "churn": 0.12})
		_shader_material("liquid_drop" + power, "liquid_sprite", {"shape_texture": "droplet", "facing_mode": 0, "power": glow, "churn": 0.35, "bend": 0.03})
	_shader_material("mist", "soft_sprite", {"albedo_texture": "mist", "sheet": Vector2i(4, 4), "self_light": 0.12, "soft_distance": 0.5})
	_shader_material("fire", "soft_sprite", {"albedo_texture": "mist", "sheet": Vector2i(4, 4), "self_light": 5.0, "soft_distance": 0.4})
	_shader_material("bubble", "soft_sprite", {"albedo_texture": "bubble", "self_light": 0.35, "soft_distance": 0.05})
	_shader_material("glow_dot", "glow_sprite", {"albedo_texture": "soft_dot", "energy": 3.0})
	_shader_material("glow_streak", "glow_sprite", {"albedo_texture": "streak", "facing_mode": 0, "energy": 4.0})
	_shader_material("foam_ring", "foam_ring", {"foam_texture": "res://assets/textures/water/foam.png"})
	_shader_material("power_ring", "foam_ring", {"foam_texture": "res://assets/textures/water/foam.png", "ring_color": CYAN, "glow": 2.2, "centre_foam": 0.15, "thickness": 0.16})
	_shader_material("shock", "shock", {})
	_shader_material("shock_strong", "shock", {"strength": 0.1, "glow": 0.7})
	_shader_material("shock_warm", "shock", {"strength": 0.09, "glow": 0.5, "tint": Color(1.0, 0.75, 0.5)})
	_shader_material("sheet_crown", "water_sheet", {"flow_texture": "flow", "churn": 0.55})
	_shader_material("sheet_column", "water_sheet", {"flow_texture": "flow", "radius_start": 0.35, "radius_end": 0.75, "height": 2.7, "flare": 0.35, "churn": 0.6, "twist": 1.2, "flow_speed": 2.2})
	_shader_material("sheet_exit", "water_sheet", {"flow_texture": "flow", "radius_start": 0.35, "radius_end": 0.6, "height": 1.3, "flare": 0.5, "churn": 0.5})
	_shader_material("sheet_vortex", "water_sheet", {"flow_texture": "flow", "radius_start": 0.7, "radius_end": 2.6, "height": 2.4, "flare": 0.9, "twist": 4.5, "churn": 0.4, "power": 0.7, "flow_speed": 1.8})
	_shader_material("sheet_power", "water_sheet", {"flow_texture": "flow", "radius_start": 0.25, "radius_end": 1.1, "height": 1.0, "flare": 1.4, "churn": 0.35, "power": 1.0})
	_shader_material("sheet_swirl", "water_sheet", {"flow_texture": "flow", "radius_start": 0.55, "radius_end": 0.85, "height": 2.3, "flare": -0.1, "twist": 6.0, "churn": 0.25, "power": 1.1, "opacity": 0.8})
	var shard := StandardMaterial3D.new()
	shard.albedo_color = Color(0.12, 0.5, 0.62)
	shard.roughness = 0.12
	shard.emission_enabled = true
	shard.emission = Color(0.05, 0.75, 1.0)
	shard.emission_energy_multiplier = 1.6
	ResourceSaver.save(shard, MATERIALS + "crystal_shard.tres")
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.14, 0.15, 0.17)
	metal.metallic = 0.9
	metal.roughness = 0.45
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(metal, MATERIALS + "metal_shard.tres")


func _shader_material(name: String, shader: String, values: Dictionary) -> void:
	var material := ShaderMaterial.new()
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
	holder = OneShotEffect.new()
	holder.name = id.to_pascal_case()
	holder.duration = duration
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
	return particles


func ring(node_name: String, material: String, radius: float, life: float, delay: float = 0.0, height: float = 0.04) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	_shape(node_name, plane, material, life, delay).position.y = height


func shock(node_name: String, material: String, radius: float, life: float, at: Vector3 = Vector3.ZERO) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	_shape(node_name, quad, material, life, 0.0).position = at


func sheet(node_name: String, material: String, life: float, seed: float = 0.0, delay: float = 0.0) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 48
	tube.rings = 12
	var shape := _shape(node_name, _tube_mesh(), material, life, delay)
	shape.set_instance_shader_parameter(&"seed", seed)
	shape.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))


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
	const PATH := "res://assets/environments/effect_tube.res"
	if ResourceLoader.exists(PATH):
		return load(PATH)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 56
	const UP := 12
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


func _shard_mesh(size: Vector3) -> Mesh:
	var prism := PrismMesh.new()
	prism.size = size
	return prism


# --- The effects ---

func drops(amount: int, speed: Vector2, spread: float, size: Vector2, life: float, more: Dictionary = {}) -> void:
	var o := {"amount": amount, "life": life, "speed": speed, "spread": spread, "scale": size, "gravity": -9.8, "align": true, "quad": Vector2(0.55, 1.5), "fade": Vector2(0.0, 0.75), "vary": 0.5}
	o.merge(more, true)
	sprites(more.get("name", "Drops"), more.get("material", "liquid_drop"), o)


func mist(amount: int, speed: Vector2, size: Vector2, life: float, alpha: float, more: Dictionary = {}) -> void:
	var o := {"amount": amount, "life": life, "speed": speed, "spread": 60.0, "scale": size, "gravity": -1.2, "damping": 2.0, "color": Color(0.9, 0.96, 1.0, alpha), "fade": Vector2(0.08, 0.3), "grow": Vector2(0.5, 1.4)}
	o.merge(more, true)
	sprites(more.get("name", "Mist"), more.get("material", "mist"), o)


func _make_all() -> void:
	if begin("splash_small", 1.1):
		sprites("Crowns", "liquid_crown", {"amount": 4, "life": 0.55, "scale": Vector2(0.7, 1.0), "lift": 0.40, "ball": 0.12, "fade": Vector2(0.0, 0.8), "vary": 0.3})
		drops(26, Vector2(1.4, 3.0), 38.0, Vector2(0.018, 0.045), 0.7)
		mist(4, Vector2(0.4, 1.0), Vector2(0.35, 0.6), 0.6, 0.3)
		ring("Ripple", "foam_ring", 0.85, 1.0)
		finish()
	if begin("splash_large", 2.2):
		sheet("Crown", "sheet_crown", 0.95)
		sprites("Crowns", "liquid_crown", {"amount": 9, "life": 0.95, "scale": Vector2(1.7, 2.7), "lift": 0.40, "ring": 0.55, "fade": Vector2(0.0, 0.85), "vary": 0.35})
		drops(110, Vector2(3.0, 6.8), 34.0, Vector2(0.025, 0.075), 1.3, {"ring": 0.4})
		mist(16, Vector2(1.2, 3.2), Vector2(0.9, 1.7), 1.1, 0.4, {"ring": 0.6})
		ring("Ripple", "foam_ring", 2.6, 1.9)
		ring("Ripple2", "foam_ring", 1.7, 1.5, 0.35)
		finish()
	if begin("splash_exit", 1.7):
		sheet("Sheet", "sheet_exit", 0.7)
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
		shock("Shock", "shock_strong", 1.3, 0.32)
		ring("Pressure", "power_ring", 1.15, 0.4, 0.0, 0.03)
		sheet("Cone", "sheet_power", 0.42)
		sprites("Burst", "liquid_burst_power", {"amount": 3, "life": 0.42, "scale": Vector2(1.3, 1.9), "fade": Vector2(0.0, 0.8), "vary": 0.2})
		sprites("Jets", "glow_streak", {"amount": 26, "life": 0.26, "speed": Vector2(6.0, 12.0), "spread": 78.0, "damping": 14.0, "scale": Vector2(0.5, 1.0), "quad": Vector2(0.05, 0.75), "align": true, "color": CYAN, "fade": Vector2(0.0, 0.3)})
		drops(46, Vector2(3.0, 7.5), 72.0, Vector2(0.018, 0.05), 0.85, {"material": "liquid_drop_power"})
		mist(8, Vector2(1.5, 3.5), Vector2(0.5, 1.0), 0.6, 0.34, {"color": Color(0.75, 0.95, 1.0, 0.34)})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.16, "scale": Vector2(1.5, 1.5), "color": Color(0.5, 0.92, 1.0, 0.55), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 5.0, 5.0, 0.28)
		finish()
	if begin("blade_hit", 0.9):
		sprites("Slash", "glow_streak", {"amount": 2, "life": 0.17, "scale": Vector2(1.0, 1.0), "quad": Vector2(0.16, 2.4), "speed": Vector2(0.01, 0.02), "spread": 180.0, "align": true, "color": Color(0.7, 0.96, 1.0, 1.0), "fade": Vector2(0.0, 0.3), "vary": 0.0})
		sprites("Burst", "liquid_burst_power", {"amount": 2, "life": 0.34, "scale": Vector2(0.9, 1.3), "fade": Vector2(0.0, 0.8)})
		drops(34, Vector2(3.0, 7.0), 80.0, Vector2(0.015, 0.042), 0.6, {"flat": 0.75, "material": "liquid_drop_power"})
		sprites("Sparks", "glow_streak", {"amount": 16, "life": 0.2, "speed": Vector2(5.0, 10.0), "spread": 85.0, "flat": 0.7, "damping": 12.0, "quad": Vector2(0.03, 0.4), "align": true, "color": Color(0.8, 0.97, 1.0), "fade": Vector2(0.0, 0.3)})
		flash(CYAN, 3.0, 3.5, 0.18)
		finish()
	if begin("blood_free_hit", 0.7):
		sprites("Burst", "liquid_burst", {"amount": 2, "life": 0.3, "scale": Vector2(0.55, 0.85), "fade": Vector2(0.0, 0.8)})
		drops(16, Vector2(1.8, 4.2), 65.0, Vector2(0.012, 0.032), 0.5)
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.1, "scale": Vector2(0.6, 0.6), "color": Color(0.85, 0.97, 1.0, 0.5), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		mist(3, Vector2(0.4, 1.0), Vector2(0.3, 0.5), 0.4, 0.25)
		finish()
	if begin("shield_hit", 0.9):
		ring("Ripple", "power_ring", 0.75, 0.45, 0.0, 0.02)
		ring("Ripple2", "power_ring", 0.5, 0.5, 0.1, 0.03)
		shock("Shock", "shock", 0.8, 0.3)
		drops(22, Vector2(2.0, 4.5), 65.0, Vector2(0.015, 0.035), 0.6, {"material": "liquid_drop_power"})
		sprites("Pop", "glow_dot", {"amount": 1, "life": 0.13, "scale": Vector2(0.9, 0.9), "color": Color(0.55, 0.93, 1.0, 0.55), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 2.5, 3.5, 0.2)
		finish()
	if begin("shield_break", 1.8):
		shock("Shock", "shock_strong", 2.6, 0.45, Vector3(0, 0.0, 0))
		sprites("Pieces", "liquid_burst_power", {"amount": 14, "life": 0.6, "speed": Vector2(1.0, 3.2), "spread": 180.0, "scale": Vector2(0.9, 1.6), "ball": 0.95, "fade": Vector2(0.0, 0.8)})
		drops(120, Vector2(2.0, 6.0), 180.0, Vector2(0.02, 0.06), 1.2, {"ball": 1.0, "material": "liquid_drop_power", "radial": Vector2(1.0, 3.0)})
		mist(12, Vector2(1.0, 2.5), Vector2(0.8, 1.4), 0.9, 0.32, {"spread": 180.0, "ball": 0.8})
		flash(CYAN, 5.0, 6.0, 0.35)
		finish()
	if begin("vortex_burst", 1.9):
		sheet("Funnel", "sheet_vortex", 1.0)
		sheet("Funnel2", "sheet_vortex", 0.85, 0.5, 0.08)
		ring("Ring", "power_ring", 3.4, 0.8)
		ring("Foam", "foam_ring", 3.8, 1.5, 0.1)
		sprites("Bursts", "liquid_crown_power", {"amount": 8, "life": 0.8, "scale": Vector2(1.6, 2.4), "lift": 0.4, "ring": 1.2, "fade": Vector2(0.0, 0.8)})
		drops(130, Vector2(2.5, 6.0), 45.0, Vector2(0.02, 0.065), 1.3, {"ring": 1.1, "orbit": 14.0, "material": "liquid_drop_power"})
		mist(14, Vector2(1.5, 3.0), Vector2(1.0, 1.8), 1.0, 0.32, {"ring": 1.2})
		shock("Shock", "shock", 3.6, 0.5, Vector3(0, 0.8, 0))
		flash(CYAN, 4.0, 7.0, 0.5, Vector3(0, 1.0, 0))
		finish()
	if begin("launch_burst", 2.0):
		sheet("Column", "sheet_column", 0.85)
		sheet("Crown", "sheet_crown", 0.8, 0.4, 0.04)
		sprites("Crowns", "liquid_crown", {"amount": 8, "life": 0.85, "scale": Vector2(1.6, 2.6), "lift": 0.4, "ring": 0.4, "fade": Vector2(0.0, 0.85)})
		drops(110, Vector2(4.0, 9.0), 16.0, Vector2(0.025, 0.07), 1.4, {"ring": 0.3})
		mist(14, Vector2(1.5, 4.5), Vector2(0.9, 1.6), 1.0, 0.4, {"spread": 35.0})
		ring("Ripple", "foam_ring", 2.8, 1.6)
		ring("Pressure", "power_ring", 2.0, 0.4)
		finish()
	if begin("dash_burst", 1.2):
		# Up is the direction the dash pushed the water, away from the travel.
		shock("Shock", "shock", 1.4, 0.3)
		sheet("Jet", "sheet_power", 0.4)
		ring("Pressure", "power_ring", 1.1, 0.35)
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
		sprites("Fire", "fire", {"amount": 16, "life": 0.55, "speed": Vector2(1.5, 4.5), "spread": 180.0, "damping": 5.0, "gravity": 1.5, "scale": Vector2(0.9, 1.8), "ball": 0.35, "color": Color(1.0, 0.62, 0.22, 0.95), "late": Color(0.85, 0.16, 0.03, 0.7), "fade": Vector2(0.0, 0.55), "grow": Vector2(0.5, 1.5)})
		sprites("Smoke", "mist", {"amount": 16, "life": 2.2, "speed": Vector2(0.8, 2.6), "spread": 180.0, "damping": 1.8, "gravity": 1.0, "scale": Vector2(1.1, 2.2), "ball": 0.5, "color": Color(0.12, 0.12, 0.13, 0.75), "late": Color(0.22, 0.22, 0.24, 0.45), "fade": Vector2(0.15, 0.4), "grow": Vector2(0.6, 1.9), "explosive": 0.8})
		sprites("Sparks", "glow_streak", {"amount": 44, "life": 0.9, "speed": Vector2(4.0, 11.0), "spread": 180.0, "damping": 3.0, "gravity": -7.0, "quad": Vector2(0.025, 0.28), "align": true, "color": Color(1.0, 0.75, 0.35), "late": Color(1.0, 0.3, 0.08), "fade": Vector2(0.0, 0.5)})
		sprites("Debris", "metal_shard", {"amount": 14, "life": 1.3, "speed": Vector2(3.0, 7.5), "spread": 75.0, "gravity": -9.8, "scale": Vector2(0.5, 1.4), "mesh": _shard_mesh(Vector3(0.12, 0.18, 0.02))})
		flash(Color(1.0, 0.62, 0.3), 9.0, 11.0, 0.4, Vector3(0, 0.8, 0))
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
		shock("Shock", "shock_strong", 5.0, 0.6, Vector3(0, 0.5, 0))
		ring("Pulse", "power_ring", 4.5, 0.8)
		sprites("Metal", "metal_shard", {"amount": 34, "life": 2.2, "speed": Vector2(3.0, 9.0), "spread": 80.0, "gravity": -5.0, "damping": 0.6, "scale": Vector2(0.8, 2.6), "ball": 0.6, "mesh": _shard_mesh(Vector3(0.18, 0.34, 0.03)), "grow": Vector2(1.0, 0.0)})
		sprites("Shards", "crystal_shard", {"amount": 26, "life": 1.8, "speed": Vector2(3.0, 8.0), "spread": 85.0, "gravity": -4.0, "damping": 0.8, "scale": Vector2(0.6, 1.8), "ball": 0.5, "mesh": _shard_mesh(Vector3(0.12, 0.34, 0.08)), "grow": Vector2(1.0, 0.0)})
		sprites("Sparks", "glow_streak", {"amount": 60, "life": 0.8, "speed": Vector2(6.0, 16.0), "spread": 180.0, "damping": 9.0, "quad": Vector2(0.05, 0.8), "align": true, "color": Color(0.5, 0.92, 1.0), "late": Color(0.15, 0.5, 1.0), "fade": Vector2(0.0, 0.4)})
		sprites("Smoke", "mist", {"amount": 14, "life": 2.4, "speed": Vector2(0.8, 3.0), "spread": 180.0, "damping": 1.8, "gravity": 0.6, "scale": Vector2(1.3, 2.4), "ball": 0.6, "color": Color(0.16, 0.22, 0.27, 0.6), "grow": Vector2(0.6, 1.8)})
		sprites("Bubbles", "bubble", {"amount": 80, "life": 2.4, "speed": Vector2(1.0, 5.0), "spread": 180.0, "damping": 3.0, "gravity": 1.6, "scale": Vector2(0.04, 0.16), "ball": 0.6, "color": Color(0.85, 0.97, 1.0, 0.8), "turbulence": 0.7})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.3, "scale": Vector2(4.5, 4.5), "color": Color(0.5, 0.92, 1.0, 0.6), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		flash(CYAN, 12.0, 16.0, 0.6, Vector3(0, 0.5, 0))
		finish()
	if begin("unlock_burst", 3.0):
		sheet("Swirl", "sheet_swirl", 2.0)
		sheet("Swirl2", "sheet_swirl", 1.8, 0.45, 0.25)
		ring("Ring", "power_ring", 2.4, 0.9)
		ring("Ring2", "power_ring", 3.2, 1.2, 0.5)
		sprites("Motes", "glow_dot", {"amount": 90, "life": 2.2, "speed": Vector2(0.8, 2.6), "spread": 14.0, "ring": 0.8, "ring_height": 0.3, "orbit": 3.5, "scale": Vector2(0.03, 0.085), "color": Color(0.45, 0.93, 1.0), "explosive": 0.35, "turbulence": 0.4, "fade": Vector2(0.1, 0.6)})
		sprites("Drops", "liquid_blob_power", {"amount": 16, "life": 1.8, "speed": Vector2(0.9, 2.0), "spread": 12.0, "ring": 0.7, "orbit": 3.0, "scale": Vector2(0.08, 0.2), "explosive": 0.4, "fade": Vector2(0.1, 0.8)})
		sprites("Core", "glow_dot", {"amount": 1, "life": 0.7, "scale": Vector2(3.0, 3.0), "color": Color(0.35, 0.85, 1.0, 0.3), "fade": Vector2(0.15, 0.3), "vary": 0.0, "at": Vector3(0, 1.0, 0)})
		flash(CYAN, 4.0, 7.0, 1.4, Vector3(0, 1.0, 0))
		finish()
	if begin("heal_burst", 1.8):
		sheet("Swirl", "sheet_swirl", 1.2)
		sprites("Motes", "glow_dot", {"amount": 46, "life": 1.4, "speed": Vector2(0.7, 1.9), "spread": 10.0, "ring": 0.55, "ring_height": 0.8, "orbit": 2.0, "scale": Vector2(0.025, 0.07), "color": Color(0.5, 1.0, 0.86), "explosive": 0.5, "fade": Vector2(0.1, 0.6)})
		ring("Ring", "power_ring", 1.2, 0.8)
		flash(Color(0.45, 1.0, 0.85), 2.0, 4.0, 0.9, Vector3(0, 0.9, 0))
		finish()
	if begin("footstep_wet", 0.6):
		sprites("Crowns", "liquid_crown", {"amount": 2, "life": 0.32, "scale": Vector2(0.2, 0.32), "lift": 0.4, "ball": 0.05, "fade": Vector2(0.0, 0.8)})
		drops(10, Vector2(0.7, 1.7), 60.0, Vector2(0.008, 0.02), 0.4)
		ring("Ripple", "foam_ring", 0.3, 0.55, 0.0, 0.015)
		finish()
