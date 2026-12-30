extends "build_effects.gd"
## Writes the long-lived effects in game/scenes/effects/persistent/, which the
## ability code owns and drives. Same use as build_effects.gd.

const MESHES := "res://assets/environments/effects/"
const POWER := {"flow_texture": "flow", "power": 0.55, "churn": 0.7}


func _initialize() -> void:
	wanted = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(MESHES)
	DirAccess.make_dir_recursive_absolute("res://scenes/effects/persistent")
	_flow("bolt_body", "water_body", {"ripple": 0.16, "speed": 6.0, "tail": 1.6, "power": 0.8, "churn": 0.5})
	_flow("bolt_ribbon", "water_flow", {"tiling": Vector2(1, 1.5), "flow": Vector2(0, 5), "ripple": 0.03, "tear": 0.85, "side_fade": 0.4, "fade_out": 0.8, "power": 0.8, "churn": 0.8})
	var lace := "res://assets/textures/water/foam.png"
	_flow("blade_arc", "water_arc", {"foam_texture": lace, "power": 0.9, "churn": 0.8, "bend": 0.07, "murk": 0.3, "tail": 0.75})
	_flow("blade_sheet", "water_arc", {"foam_texture": lace, "power": 0.45, "churn": 1.0, "bend": 0.05, "murk": 0.2, "tail": 0.6, "opacity": 0.75, "taper": 0.26})
	_flow("shield_shell", "water_shell", {"power": 0.5, "churn": 0.45, "bend": 0.03, "murk": 0.05})
	_flow("shield_band", "water_flow", {"tiling": Vector2(0.7, 2.0), "flow": Vector2(0, -1.6), "ripple": 0.02, "tear": 0.75, "side_fade": 0.45, "fade_in": 0.35, "fade_out": 0.4, "power": 0.6, "churn": 0.45, "opacity": 0.6})
	_flow("tendril", "water_rope", {"power": 0.9, "churn": 0.5, "bend": 0.05, "murk": 0.45, "core_radius": 0.075, "strand_radius": 0.026})
	_flow("tendril_grip", "water_body", {"ripple": 0.22, "speed": 4.0, "power": 0.6, "churn": 0.5})
	_flow("surf_fin", "surf_sheet", {"foam_texture": lace, "churn": 0.75, "murk": 0.2, "bend": 0.03})
	_flow("surf_tail", "surf_sheet", {"foam_texture": lace, "churn": 1.0, "murk": 0.1, "bend": 0.02, "tiling": Vector2(0.8, 0.9), "shear": 0.0, "speed": 2.8, "ripple": 0.14, "opacity": 0.75})
	_flow("swim_ribbon", "water_flow", {"tiling": Vector2(1, 1.2), "flow": Vector2(0, 2.4), "ripple": 0.05, "tear": 0.65, "side_fade": 0.4, "fade_out": 0.8, "power": 0.25, "churn": 0.35, "opacity": 0.7})
	_flow("serpent", "serpent", {"foam_texture": lace, "power": 0.42, "churn": 0.55, "bend": 0.07, "murk": 0.5})
	_flow("serpent_head", "serpent_head", {"foam_texture": lace, "power": 0.3, "churn": 0.45, "bend": 0.06, "murk": 0.6})
	_shader_material("bolt_tail", "glow_sprite", {"albedo_texture": "streak", "facing_mode": 0, "energy": 1.6, "tint": CYAN})
	var foam := "res://assets/textures/water/foam.png"
	_shader_material("vortex_wall", "vortex_wall", {"flow_texture": "flow", "foam_texture": foam}, -3)
	_shader_material("vortex_ground", "vortex_ground", {"foam_texture": foam}, -5)
	_shader_material("vortex_sea", "vortex_sea", {"foam_texture": foam}, -6)
	_shader_material("vortex_rope", "vortex_rope", {"flow_texture": "flow", "foam_texture": foam}, -1)
	_shader_material("vortex_arm", "vortex_arm", {"flow_texture": "flow", "foam_texture": foam}, -2)
	var eye := StandardMaterial3D.new()
	eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye.albedo_color = Color(3.2, 3.6, 3.4)
	ResourceSaver.save(eye, MATERIALS + "serpent_eye.tres")
	_projectile()
	_blade()
	_shield()
	_vortex()
	_tendril()
	_serpent()
	_surf()
	_swim()
	_footprints()
	quit()


func _flow(name: String, shader: String, more: Dictionary) -> void:
	var values := POWER.duplicate()
	if not more.has("power"):
		values.power = 0.0
	values.merge(more, true)
	_shader_material(name, shader, values)


func start(id: String, script: String) -> bool:
	effect_id = id
	if not wanted.is_empty() and not wanted.has(id):
		return false
	holder = (load("res://scripts/effects/%s.gd" % script) as GDScript).new()
	holder.name = id.to_pascal_case()
	return true


func finish() -> void:
	var packed := PackedScene.new()
	packed.pack(holder)
	print("persistent ", effect_id, " ", error_string(ResourceSaver.save(packed, "res://scenes/effects/persistent/%s.tscn" % effect_id)))
	holder.free()


func piece(node_name: String, mesh: Mesh, material: String, parent: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = load(MATERIALS + material + ".tres")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else holder).add_child(node)
	node.owner = holder
	return node


func glow(color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.4
	_add(light)
	return light


## Particles that never stop. trails keeps them where they were made.
func stream(node_name: String, material: String, o: Dictionary, trails: bool = true) -> GPUParticles3D:
	o.merge({"explosive": 0.0, "vary": 0.4})
	var particles := sprites(node_name, material, o)
	particles.one_shot = false
	particles.emitting = true
	particles.local_coords = not trails
	return particles


## A grid of points from place(u, v), saved so scenes share it.
func surface(name: String, across: int, along: int, place: Callable, strands: int = 1) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in strands:
		var first := strand * (across + 1) * (along + 1)
		for y in along + 1:
			for x in across + 1:
				var u := float(x) / across
				var v := float(y) / along
				var at: Vector3 = place.call(u, v)
				var side: Vector3 = place.call(u + 0.001, v) - at
				var on: Vector3 = place.call(u, v + 0.001) - at
				tool.set_uv(Vector2(u, v))
				tool.set_uv2(Vector2(strand, 0))
				tool.set_normal(on.cross(side).normalized())
				tool.add_vertex(at)
		for y in along:
			for x in across:
				var corner := first + y * (across + 1) + x
				for index: int in [corner, corner + 1, corner + across + 1, corner + 1, corner + across + 2, corner + across + 1]:
					tool.add_index(index)
	var mesh := tool.commit()
	var path := MESHES + name + ".res"
	ResourceSaver.save(mesh, path)
	mesh.take_over_path(path)
	return mesh


func _ball(radius: float, around: int = 32) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = around
	ball.rings = around / 2
	return ball


func _projectile() -> void:
	if not start("hydro_shot_projectile", "hydro_shot_effect"):
		return
	var effect := holder as HydroShotEffect
	var body := Node3D.new()
	body.name = "Body"
	_add(body)
	effect.body = body
	var core := piece("Core", _ball(1.0, 24), "bolt_body", body)
	core.scale = Vector3(0.13, 0.13, 0.24)
	var twist := surface("bolt_ribbon", 4, 28, func(u: float, v: float) -> Vector3:
		var turn := v * TAU * 1.3 + (u - 0.5) * 1.1
		var wide := 0.15 + 0.07 * sin(v * PI) - 0.08 * v
		return Vector3(cos(turn) * wide, sin(turn) * wide, v * 1.15 - 0.1))
	for i in 4:
		var ribbon := piece("Ribbon%d" % i, twist, "bolt_ribbon", body)
		ribbon.rotation.z = TAU * i / 4.0
		# The odd ones wind wider and trail further back.
		ribbon.scale = Vector3(1.5, 1.5, 1.45) if i % 2 else Vector3.ONE
		ribbon.set_instance_shader_parameter(&"seed", i * 0.37)
	stream("Drops", "spray_drop", {"amount": 80, "life": 0.4, "speed": Vector2(0.6, 2.4), "spread": 180.0, "gravity": -5.0, "scale": Vector2(0.014, 0.036), "ball": 0.12, "align": true, "quad": Vector2(0.8, 2.4), "color": Color(0.95, 1.1, 1.15), "fade": Vector2(0.0, 0.6)})
	stream("Spray", "spray_burst_power", {"amount": 16, "life": 0.3, "speed": Vector2(0.1, 0.4), "spread": 180.0, "scale": Vector2(0.45, 0.8), "color": Color(0.9, 1.05, 1.1, 0.5), "fade": Vector2(0.0, 0.3)})
	stream("Mist", "mist", {"amount": 28, "life": 0.32, "speed": Vector2(0.1, 0.5), "spread": 180.0, "scale": Vector2(0.18, 0.32), "ball": 0.05, "color": Color(0.7, 0.93, 1.0, 0.26), "fade": Vector2(0.05, 0.2), "grow": Vector2(0.6, 1.5)})
	# Two crossed streaks, so it reads from every side at any speed.
	var streak := QuadMesh.new()
	streak.size = Vector2(0.22, 3.0)
	for i in 2:
		var tail := piece("Tail%d" % i, streak, "bolt_tail")
		tail.basis = Basis(Vector3.BACK, i * PI / 2) * Basis(Vector3.RIGHT, -PI / 2)
		tail.position.z = 1.25
	effect.light = glow(CYAN, 1.6, 4.0)
	finish()


func _blade() -> void:
	if not start("water_blade_trail", "blade_trail_effect"):
		return
	var effect := holder as BladeTrailEffect
	# Thickness of the water at the tip for every cut; the kick carries the most.
	var thick: Array[float] = [0.09, 0.09, 0.17, 0.08, 0.13]
	for kind in BladeTrailEffect.CUTS:
		var cut := Node3D.new()
		cut.name = "Cut%d" % kind
		_add(cut)
		effect.cuts.append(cut)
		var strands: int = [1, 1, 1, 2, 3][kind]
		for strand in strands:
			var splash := kind == 4 and strand > 0
			var stroke := piece("Blade%d" % strand, _stroke_mesh("blade_%d_%d" % [kind, strand], kind, strand, 0.05 if splash else thick[kind], 0.0), "blade_arc", cut)
			stroke.set_meta(&"lag", 0.05 * strand)
			if splash:
				stroke.set_meta(&"splash", true)
			else:
				var sheet := piece("Sheet%d" % strand, _stroke_mesh("blade_sheet_%d_%d" % [kind, strand], kind, strand, 0.0, 0.34), "blade_sheet", cut)
				sheet.set_meta(&"lag", 0.10 + 0.05 * strand)
		for stroke: MeshInstance3D in cut.get_children():
			stroke.set_instance_shader_parameter(&"head", 0.0)
	effect.drops = stream("Drops", "spray_drop", {"amount": 170, "life": 0.55, "speed": Vector2(1.5, 5.5), "spread": 38.0, "gravity": -7.0, "scale": Vector2(0.014, 0.042), "ball": 0.34, "align": true, "quad": Vector2(0.8, 2.6), "color": Color(0.95, 1.1, 1.15), "fade": Vector2(0.0, 0.6)})
	effect.drops.process_material.resource_local_to_scene = true
	effect.spray = stream("Spray", "spray_burst_power", {"amount": 14, "life": 0.38, "speed": Vector2(0.3, 1.2), "spread": 180.0, "scale": Vector2(0.45, 0.95), "ball": 0.2, "color": Color(0.9, 1.05, 1.1, 0.5), "fade": Vector2(0.0, 0.4)})
	effect.drops.emitting = false
	effect.spray.emitting = false
	effect.light = glow(CYAN, 0.0, 4.5)
	finish()


## A stroke of water along BladeTrailEffect.path: a lens in section, thickest near the
## tip, or a flat sheet that trails behind the blade when thick is 0.
func _stroke_mesh(name: String, kind: int, strand: int, thick: float, inwards: float) -> Mesh:
	const ALONG := 84
	var round_it := 14 if thick > 0.0 else 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in ALONG + 1:
		var along := float(x) / ALONG
		var hand := BladeTrailEffect.path(kind, strand, along, -inwards)
		var tip := BladeTrailEffect.path(kind, strand, along, 1.0 - inwards * 0.4)
		var onward := (BladeTrailEffect.path(kind, strand, along + 0.004, 0.8) - BladeTrailEffect.path(kind, strand, along - 0.004, 0.8)).normalized()
		var out := tip - hand
		var face := onward.cross(out).normalized()
		for y in round_it + 1:
			var way := float(y) / round_it
			var reach := (1.0 - absf(way * 2.0 - 1.0)) if thick > 0.0 else way
			var side := 1.0 if way <= 0.5 else -1.0
			var bulge := thick * pow(sin(pow(reach, 2.2) * PI), 0.8)
			var slope := cos(pow(reach, 2.2) * PI) * thick * 4.0
			var camber := 0.16 * reach * reach + (0.12 * sin(along * 9.0 + reach * 4.0) if thick == 0.0 else 0.0)
			tool.set_uv(Vector2(along, reach))
			tool.set_normal((face * side - out.normalized() * slope).normalized())
			tool.add_vertex(hand + out * reach + face * (camber + bulge * side))
	# One face after the other, or the two would show through each other in bars.
	for y in round_it:
		for x in ALONG:
			var corner := x * (round_it + 1) + y
			var next := corner + round_it + 1
			for index: int in [corner, corner + 1, next, corner + 1, next + 1, next]:
				tool.add_index(index)
	var mesh := tool.commit()
	ResourceSaver.save(mesh, MESHES + name + ".res")
	mesh.take_over_path(MESHES + name + ".res")
	return mesh


func _shield() -> void:
	if not start("water_shield", "shield_effect"):
		return
	var effect := holder as ShieldEffect
	effect.shell = piece("Shell", _ball(1.0, 64), "shield_shell")
	effect.shell.scale = Vector3(1.12, 1.2, 1.12)
	effect.shell.set_instance_shader_parameter(&"rise", 0.0)
	# Bands of water that race round it, thin so the hero stays in sight.
	var band := surface("shield_band", 5, 64, func(u: float, v: float) -> Vector3:
		var turn := v * TAU * 0.82
		var half := (u - 0.5) * 0.22 * sin(v * PI) * (0.6 + 0.8 * v)
		var out := 1.0 + 0.035 * sin(u * PI)
		return Vector3(cos(turn) * out, half + 0.07 * sin(turn * 2.0), sin(turn) * out))
	for i in 3:
		var ribbon := piece("Band%d" % i, band, "shield_band")
		ribbon.scale = Vector3(1.19, 1.24, 1.19)
		ribbon.rotation = Vector3([0.35, -0.5, 1.15][i], i * 2.1, [0.25, 0.4, -0.3][i])
		ribbon.set_instance_shader_parameter(&"seed", i * 0.37)
		effect.bands.append(ribbon)
	var drops := stream("Drops", "spray_drop", {"amount": 34, "life": 0.7, "speed": Vector2(0.2, 0.9), "spread": 180.0, "gravity": -4.0, "scale": Vector2(0.012, 0.03), "ball": 1.15, "align": true, "quad": Vector2(0.8, 2.2), "color": Color(0.95, 1.1, 1.15), "fade": Vector2(0.0, 0.6)}, false)
	(drops.process_material as ParticleProcessMaterial).orbit_velocity_min = 0.25
	(drops.process_material as ParticleProcessMaterial).orbit_velocity_max = 0.5
	effect.light = glow(CYAN, 0.0, 4.0)
	finish()


func _vortex() -> void:
	if not start("water_vortex", "vortex_effect"):
		return
	var effect := holder as VortexEffect
	# These grids are shaped by their shaders; only their UVs matter.
	var flat := func(u: float, v: float) -> Vector3: return Vector3(u, v, 0.0)
	var wall := surface("vortex_wall", 112, 22, flat)
	effect.walls = [piece("Outer", wall, "vortex_wall"), piece("Inner", wall, "vortex_wall")]
	effect.walls[1].set_instance_shader_parameter(&"layer", 1.0)
	var disc: Mesh = load(MESHES + "foam_disc.res")
	effect.sea = piece("Sea", disc, "vortex_sea")
	var box := BoxMesh.new()
	box.size = Vector3(25, 5, 25)
	box.subdivide_width = 5
	box.subdivide_depth = 5
	effect.ground = piece("Ground", box, "vortex_ground")
	effect.bodies = [
		piece("Ropes", surface("vortex_rope", 10, 72, flat, 8), "vortex_rope"),
		piece("Arms", surface("vortex_arm", 10, 60, flat, 5), "vortex_arm"),
	]
	var room := AABB(Vector3(-15, -28, -15), Vector3(30, 40, 30))
	for part: MeshInstance3D in effect.walls + effect.bodies + ([effect.sea, effect.ground] as Array[MeshInstance3D]):
		part.custom_aabb = room
	# In the air.
	var drops := stream("Drops", "spray_drop", {"amount": 260, "life": 1.6, "speed": Vector2(0.6, 3.4), "spread": 20.0, "gravity": -1.6, "ring": 8.5, "ring_height": 2.6, "scale": Vector2(0.03, 0.10), "align": true, "color": Color(0.9, 1.05, 1.1, 0.95), "quad": Vector2(0.8, 2.6), "fade": Vector2(0.08, 0.7), "at": Vector3(0, 1.4, 0)}, false)
	_whirl(drops, 0.42, -2.2)
	var spray := stream("Mist", "mist", {"amount": 15, "life": 2.0, "speed": Vector2(0.4, 1.6), "spread": 30.0, "ring": 9.6, "ring_height": 1.0, "scale": Vector2(2.0, 3.6), "color": Color(0.85, 0.96, 1.0, 0.30), "fade": Vector2(0.25, 0.5), "grow": Vector2(0.6, 1.5), "at": Vector3(0, 0.9, 0)}, false)
	_whirl(spray, 0.3, -0.4)
	var crest := stream("Crest", "spray_burst_far", {"amount": 13, "life": 0.8, "speed": Vector2(1.0, 3.0), "spread": 40.0, "ring": 10.4, "ring_height": 1.6, "scale": Vector2(1.8, 3.4), "color": Color(1.0, 1.15, 1.2, 0.38), "fade": Vector2(0.02, 0.5), "at": Vector3(0, 5.2, 0)}, false)
	_whirl(crest, 0.36, 0.5)
	var pulled := stream("Glints", "glow_streak", {"amount": 46, "life": 0.9, "ring": 9.0, "ring_height": 3.0, "speed": Vector2(0.2, 0.8), "quad": Vector2(0.035, 1.1), "align": true, "color": Color(0.35, 0.85, 1.0, 0.55), "fade": Vector2(0.3, 0.7), "at": Vector3(0, 1.8, 0)}, false)
	_whirl(pulled, 0.42, -4.5)
	var chips := stream("Flotsam", "flotsam", {"amount": 16, "life": 2.6, "speed": Vector2(0.4, 1.8), "spread": 25.0, "gravity": -0.5, "ring": 9.0, "ring_height": 1.6, "scale": Vector2(0.4, 1.0), "mesh": _shard_mesh(Vector3(0.05, 0.2, 0.03)), "at": Vector3(0, 1.2, 0)}, false)
	_whirl(chips, 0.34, -1.6)
	effect.in_air = [drops, spray, crest, pulled, chips]
	# Under water.
	var bubbles := stream("Bubbles", "bubble", {"amount": 260, "life": 1.9, "speed": Vector2(0.3, 1.6), "spread": 40.0, "gravity": 0.5, "ring": 8.5, "ring_height": 6.0, "scale": Vector2(0.03, 0.15), "color": Color(0.86, 0.97, 1.0, 0.85), "fade": Vector2(0.06, 0.7), "at": Vector3(0, 0.5, 0)}, false)
	_whirl(bubbles, 0.36, -2.6)
	var currents := stream("Currents", "glow_streak", {"amount": 70, "life": 1.1, "ring": 9.0, "ring_height": 7.0, "speed": Vector2(0.2, 0.6), "quad": Vector2(0.05, 1.9), "align": true, "color": Color(0.3, 0.8, 0.95, 0.32), "fade": Vector2(0.3, 0.7), "at": Vector3(0, 0.8, 0)}, false)
	_whirl(currents, 0.4, -3.6)
	var cloud := stream("Cloud", "mist", {"amount": 14, "life": 1.8, "speed": Vector2(0.1, 0.5), "spread": 180.0, "ring": 9.6, "ring_height": 6.0, "scale": Vector2(2.4, 4.0), "color": Color(0.7, 0.93, 1.0, 0.16), "fade": Vector2(0.3, 0.5), "grow": Vector2(0.7, 1.4), "at": Vector3(0, 0.6, 0)}, false)
	_whirl(cloud, 0.3, -0.5)
	effect.in_water = [bubbles, currents, cloud]
	# Water shoots up all round as it opens.
	effect.opening = [
		_once("Jets", "spray_column_far", {"amount": 14, "life": 1.0, "scale": Vector2(2.6, 4.2), "quad": Vector2(1, 1.9), "lift": 0.72, "ring": 8.8, "color": Color(0.95, 1.2, 1.3, 0.5), "fade": Vector2(0.0, 0.8), "explosive": 0.8, "vary": 0.2}),
		_once("JetDrops", "spray_drop", {"amount": 130, "life": 1.2, "speed": Vector2(4.0, 10.0), "spread": 14.0, "gravity": -9.8, "ring": 7.5, "scale": Vector2(0.03, 0.09), "align": true, "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6), "fade": Vector2(0.0, 0.7)}),
	]
	effect.bursting = [
		_once("BurstCrown", "spray_crown_far", {"amount": 12, "life": 1.2, "scale": Vector2(4.5, 7.0), "lift": 0.38, "ring": 7.0, "radial": Vector2(2.0, 5.0), "color": Color(1.0, 1.25, 1.35, 0.6), "fade": Vector2(0.0, 0.8), "vary": 0.15}),
		_once("BurstJets", "spray_column_far", {"amount": 10, "life": 1.1, "scale": Vector2(2.4, 4.0), "quad": Vector2(1, 1.9), "lift": 0.72, "ring": 4.5, "color": Color(1.0, 1.25, 1.35, 0.55), "fade": Vector2(0.0, 0.8), "vary": 0.2}),
		_once("Rain", "spray_drop", {"amount": 480, "life": 1.6, "speed": Vector2(5.0, 12.0), "spread": 40.0, "gravity": -9.8, "ring": 5.0, "scale": Vector2(0.025, 0.07), "align": true, "color": Color(0.95, 1.1, 1.15), "quad": Vector2(0.8, 2.6), "fade": Vector2(0.0, 0.8)}),
	]
	effect.bursting_in_water = [
		_once("BurstBubbles", "bubble", {"amount": 380, "life": 1.6, "speed": Vector2(4.0, 12.0), "spread": 180.0, "damping": 7.0, "gravity": 1.2, "ball": 1.5, "scale": Vector2(0.03, 0.16), "color": Color(0.88, 0.98, 1.0, 0.85), "turbulence": 0.6, "fade": Vector2(0.0, 0.6), "at": Vector3(0, 1, 0)}),
		_once("BurstStreaks", "glow_streak", {"amount": 60, "life": 0.5, "speed": Vector2(10.0, 20.0), "spread": 180.0, "damping": 20.0, "ball": 1.5, "quad": Vector2(0.05, 1.6), "align": true, "color": Color(0.35, 0.85, 1.0, 0.6), "fade": Vector2(0.0, 0.4), "at": Vector3(0, 1, 0)}),
	]
	effect.light = glow(CYAN, 0.0, 10.5)
	effect.light.position.y = 2.2
	effect.light.light_specular = 0.0
	finish()


func _once(node_name: String, material: String, o: Dictionary) -> GPUParticles3D:
	var particles := sprites(node_name, material, o)
	particles.visibility_aabb = AABB(Vector3(-16, -6, -16), Vector3(32, 24, 32))
	return particles


## Turns particles round the middle (turns a second) while drawing them inwards (m/s).
func _whirl(particles: GPUParticles3D, turns: float, inward: float) -> void:
	var process := particles.process_material as ParticleProcessMaterial
	process.orbit_velocity_min = turns * 0.7
	process.orbit_velocity_max = turns
	process.radial_velocity_min = inward
	process.radial_velocity_max = inward * 0.6
	particles.visibility_aabb = AABB(Vector3(-15, -8, -15), Vector3(30, 20, 30))


func _tendril() -> void:
	if not start("water_tendril", "tendril_effect"):
		return
	var effect := holder as TendrilEffect
	# Straight tubes; the shader bends them between the two ends.
	var tube := surface("tendril", 10, 72, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU) * 0.05, sin(u * TAU) * 0.05, -v), 7)
	effect.rope = piece("Rope", tube, "tendril")
	var grip := Node3D.new()
	grip.name = "Grip"
	_add(grip)
	effect.grip = grip
	var coil := surface("tendril_coil", 5, 40, func(u: float, v: float) -> Vector3:
		var turn := v * TAU * 1.15
		var wide := 0.46 + 0.05 * sin(turn * 2.0)
		return Vector3(cos(turn) * wide, (u - 0.5) * 0.16 + (v - 0.5) * 0.24, sin(turn) * wide))
	for i in 3:
		var loop := piece("Coil%d" % i, coil, "bolt_ribbon", grip)
		loop.rotation = Vector3(0.5 * i - 0.4, i * 2.1, 0.45 * (1 - i))
		loop.set_instance_shader_parameter(&"seed", i * 0.29)
	effect.splash = stream("GripSpray", "spray_burst_power", {"amount": 9, "life": 0.45, "speed": Vector2(0.3, 1.2), "spread": 180.0, "ball": 0.3, "scale": Vector2(0.6, 1.1), "color": Color(0.9, 1.05, 1.1, 0.45), "fade": Vector2(0.0, 0.4)})
	effect.splash.emitting = false
	effect.drops = stream("Drops", "spray_drop", {"amount": 70, "life": 0.6, "speed": Vector2(0.1, 0.7), "spread": 180.0, "gravity": -7.0, "ball": 0.1, "scale": Vector2(0.012, 0.034), "align": true, "quad": Vector2(0.8, 2.4), "color": Color(0.95, 1.1, 1.15), "fade": Vector2(0.0, 0.6)})
	(effect.drops.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	effect.drops.process_material.resource_local_to_scene = true
	effect.light = glow(CYAN, 0.0, 4.0)
	finish()


## A half-round shape along Z: place(t) gives its half width, its top and its bottom
## at t from the tip (0) to the root (1).
func _carve(name: String, long: float, place: Callable) -> Mesh:
	return surface(name, 28, 30, func(u: float, v: float) -> Vector3:
		var t := v * v * (3.0 - 2.0 * v)
		var shape: Vector3 = place.call(t)
		var angle := u * TAU
		var up := sin(angle)
		return Vector3(signf(cos(angle)) * pow(absf(cos(angle)), 0.8) * shape.x, up * (shape.y if up > 0.0 else shape.z), -long * (1.0 - t)))


func _serpent() -> void:
	if not start("leviathan_surge", "surge_effect"):
		return
	var effect := holder as SurgeEffect
	# The shader gives these their shape; only the grid matters.
	var trunk := surface("serpent_body", 24, 130, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU), sin(u * TAU), v * 17.0), 5)
	effect.body = [piece("Body", trunk, "serpent")]
	var head := Node3D.new()
	head.name = "Head"
	_add(head)
	effect.head = head
	var tip := func(t: float) -> float: return sqrt(clampf(t / 0.12, 0.0, 1.0) * (2.0 - clampf(t / 0.12, 0.0, 1.0)))
	piece("Skull", _carve("serpent_skull", 3.3, func(t: float) -> Vector3:
		var wide := lerpf(0.42, 0.98, smoothstep(0.1, 0.72, t)) - 0.36 * smoothstep(0.78, 1.0, t)
		var brow := 0.34 + 0.12 * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.1, 0.24, t)) + 0.52 * smoothstep(0.36, 0.66, t) - 0.12 * smoothstep(0.8, 1.0, t)
		return Vector3(wide, brow, 0.16 + 0.5 * smoothstep(0.66, 0.95, t)) * float(tip.call(t))), "serpent_head", head)
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	jaw.position = Vector3(0, -0.22, -0.55)
	head.add_child(jaw)
	jaw.owner = holder
	effect.jaw = jaw
	piece("Lower", _carve("serpent_jaw", 2.35, func(t: float) -> Vector3:
		return Vector3(lerpf(0.30, 0.74, smoothstep(0.0, 0.8, t)), 0.10, 0.20 + 0.22 * t) * float(tip.call(t))), "serpent_head", jaw)
	# A crown of swept horns, longest on top, and a frill behind the jaw.
	var horn := surface("serpent_horn", 10, 22, func(u: float, v: float) -> Vector3:
		var wide := 0.17 * pow(1.0 - v, 0.8)
		return Vector3(cos(u * TAU) * wide * 0.7, sin(u * TAU) * wide * 1.5 + v * v * 0.55, v * 2.3))
	for side: float in [-1.0, 1.0]:
		for entry: Array in [[Vector3(0.40, 0.72, -0.85), Vector3(0.34, 0.16, 0.0), 1.15], [Vector3(0.72, 0.42, -0.75), Vector3(0.10, 0.42, 0.5), 0.9], [Vector3(0.86, 0.0, -0.6), Vector3(-0.14, 0.62, 1.0), 0.72], [Vector3(0.66, -0.36, -0.6), Vector3(-0.42, 0.5, 1.5), 0.55]]:
			var spike := piece("Horn", horn, "serpent_head", head)
			spike.position = (entry[0] as Vector3) * Vector3(side, 1, 1)
			var lean := entry[1] as Vector3
			spike.rotation = Vector3(-lean.x, lean.y * side, -lean.z * side)
			spike.scale = Vector3.ONE * float(entry[2])
		for i in 3:
			var fang := piece("Fang", horn, "serpent_head", head)
			fang.position = Vector3(side * (0.34 + i * 0.12), -0.02, -3.0 + i * 0.5)
			fang.rotation = Vector3(PI * 0.5, 0, 0)
			fang.scale = Vector3.ONE * [0.26, 0.17, 0.14][i]
		var eye := piece("Eye", _ball(0.13, 16), "serpent_eye", head)
		eye.position = Vector3(side * 0.66, 0.42, -1.72)
		eye.scale = Vector3(0.7, 0.75, 1.5)
	# Water torn off by its speed.
	for entry: Array in [["Bubbles", "bubble", {"amount": 260, "life": 1.5, "ball": 1.3, "speed": Vector2(0.4, 2.4), "spread": 180.0, "gravity": 0.9, "scale": Vector2(0.03, 0.15), "color": Color(0.88, 0.98, 1.0, 0.85), "turbulence": 0.6, "fade": Vector2(0.03, 0.55)}],
		["Glints", "glow_streak", {"amount": 70, "life": 0.45, "ball": 1.5, "dir": Vector3.BACK, "speed": Vector2(4.0, 11.0), "spread": 16.0, "quad": Vector2(0.035, 0.9), "align": true, "color": Color(0.45, 0.9, 1.0, 0.8), "fade": Vector2(0.1, 0.4)}],
		["Mist", "mist", {"amount": 46, "life": 1.0, "ball": 1.0, "speed": Vector2(0.3, 1.5), "spread": 180.0, "scale": Vector2(1.0, 2.0), "color": Color(0.8, 0.95, 1.0, 0.16), "grow": Vector2(0.5, 1.6), "fade": Vector2(0.1, 0.5)}]]:
		var trail := stream(entry[0], entry[1], entry[2])
		trail.reparent(head)
		trail.owner = holder
		trail.position = Vector3(0, 0, -0.6)
		trail.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
		effect.streams.append(trail)
	var light := glow(CYAN, 2.5, 15.0)
	light.reparent(head)
	light.owner = holder
	effect.light = light
	finish()


func _surf() -> void:
	if not start("surf_wake", "surf_wake_effect"):
		return
	var effect := holder as SurfWakeEffect
	# Thrown from the edge of the board: UV.x runs back along it, UV.y outwards.
	var fin := surface("surf_fin", 30, 16, func(u: float, v: float) -> Vector3:
		var back := u * 2.3 + v * (0.5 + v * 0.9)
		var tall := (0.35 + 0.65 * sin(clampf(u * 1.1 + 0.08, 0.0, 1.0) * PI)) * 0.8
		var curl := v * 2.0
		return Vector3(0.16 + u * 0.22 + (1.0 - cos(curl)) * (0.42 + u * 0.3), tall * sin(curl), back - 0.45))
	# The tail leaves behind the feet, rises, and falls apart. Two lobes, so the hero shows between them.
	var tail := surface("surf_tail", 14, 30, func(u: float, v: float) -> Vector3:
		var across := u * 2.0 - 1.0
		var arch := sin(pow(v, 0.8) * PI * 0.86) * (1.0 - 0.55 * across * across)
		return Vector3(0.14 + 0.62 * v + across * (0.1 + 0.42 * v), 1.05 * arch - 0.03, 0.15 + v * 3.6))
	for i in 2:
		var side := ["Left", "Right"][i] as String
		var out := -1.0 if i == 0 else 1.0
		for part: Array in [["Fin", fin, "surf_fin", effect.fins], ["Tail", tail, "surf_tail", effect.tails]]:
			var view := piece(part[0] + side, part[1], part[2])
			view.set_instance_shader_parameter(&"seed", i * 0.43)
			(part[3] as Array).append(view)
		effect.sprays.append(stream("Spray" + side, "mist", {"amount": 26, "life": 0.6, "dir": Vector3(out * 0.8, 1.0, 0.7), "speed": Vector2(1.6, 4.0), "spread": 22.0, "gravity": -5.0, "damping": 1.0, "scale": Vector2(0.3, 0.7), "ball": 0.15, "color": Color(0.95, 1.0, 1.05, 0.34), "fade": Vector2(0.06, 0.25), "grow": Vector2(0.4, 1.7), "at": Vector3(out * 0.45, 0.1, 0.5)}))
		effect.sprays.append(stream("Plume" + side, "spray_burst", {"amount": 22, "life": 0.5, "dir": Vector3(out * 0.9, 1.1, -0.9), "speed": Vector2(2.4, 5.0), "spread": 18.0, "gravity": -6.0, "scale": Vector2(0.7, 1.5), "ball": 0.12, "color": Color(0.95, 1.06, 1.12, 0.6), "fade": Vector2(0.0, 0.4), "at": Vector3(out * 0.4, 0.1, 0.1)}))
	effect.tail_sprays = [
		stream("TailDrops", "spray_drop", {"amount": 150, "life": 0.85, "dir": Vector3(0, 1.0, -0.55), "speed": Vector2(4.0, 8.0), "spread": 20.0, "gravity": -9.8, "scale": Vector2(0.018, 0.05), "ball": 0.22, "align": true, "quad": Vector2(0.8, 2.6), "color": Color(1.05, 1.1, 1.15), "fade": Vector2(0.0, 0.7), "at": Vector3(0, 0.05, 0.5)}),
		stream("TailSpray", "spray_burst", {"amount": 20, "life": 0.6, "dir": Vector3(0, 1.0, -0.5), "speed": Vector2(2.5, 5.0), "spread": 20.0, "gravity": -7.0, "scale": Vector2(0.9, 1.8), "ball": 0.25, "color": Color(0.95, 1.06, 1.12, 0.5), "fade": Vector2(0.0, 0.4), "at": Vector3(0, 0.1, 0.9)}),
	]
	# Drops that jump up round the legs.
	effect.drops = stream("LegDrops", "spray_drop", {"amount": 110, "life": 0.6, "dir": Vector3(0, 1.0, 0.35), "speed": Vector2(1.6, 4.2), "spread": 32.0, "gravity": -9.8, "ring": 0.6, "scale": Vector2(0.012, 0.034), "align": true, "quad": Vector2(0.8, 2.6), "color": Color(1.05, 1.1, 1.15), "fade": Vector2(0.0, 0.7), "at": Vector3(0, 0.05, 0.2)}, false)
	# Water all round for a moment; it travels with the hero.
	effect.splashes = [
		stream("SplashCrown", "spray_crown", {"amount": 14, "life": 0.7, "scale": Vector2(1.5, 2.8), "lift": 0.38, "ring": 1.0, "color": Color(0.95, 1.06, 1.12, 0.6), "fade": Vector2(0.0, 0.8)}, false),
		stream("SplashDrops", "spray_drop", {"amount": 220, "life": 0.9, "speed": Vector2(3.0, 7.0), "spread": 34.0, "gravity": -9.8, "ring": 0.9, "radial": Vector2(0.5, 2.0), "scale": Vector2(0.018, 0.05), "align": true, "quad": Vector2(0.8, 2.6), "color": Color(1.05, 1.1, 1.15), "fade": Vector2(0.0, 0.75), "at": Vector3(0, 0.05, 0)}, false),
		stream("SplashSpray", "spray_burst", {"amount": 14, "life": 0.55, "speed": Vector2(1.5, 3.5), "spread": 40.0, "gravity": -5.0, "ring": 1.0, "scale": Vector2(1.0, 1.9), "color": Color(0.95, 1.06, 1.12, 0.45), "fade": Vector2(0.0, 0.4), "at": Vector3(0, 0.3, 0)}, false),
	]
	for particles in effect.sprays + effect.tail_sprays + effect.splashes + ([effect.drops] as Array[GPUParticles3D]):
		particles.emitting = false
	var wake := WaterWake.new()
	wake.name = "Wake"
	wake.width = 1.0
	wake.full_speed = 12.0
	_add(wake)
	effect.wake = wake
	finish()


func _swim() -> void:
	if not start("swim_trail", "swim_trail_effect"):
		return
	var effect := holder as SwimTrailEffect
	var strip := surface("swim_ribbon", 5, 26, func(u: float, v: float) -> Vector3:
		var turn := v * 3.4
		var half := (u - 0.5) * (0.16 + 0.2 * v)
		var from := Vector3(cos(turn), sin(turn), 0) * (0.1 + 0.16 * v)
		return from + Vector3(-sin(turn), cos(turn), 0) * half + Vector3(0, 0, v * 2.6))
	for i in 3:
		var ribbon := piece("Ribbon%d" % i, strip, "swim_ribbon")
		ribbon.position = Vector3(0, 0.95, 0.35)
		ribbon.rotation.z = TAU * i / 3.0
		ribbon.set_instance_shader_parameter(&"seed", i * 0.41)
		effect.ribbons.append(ribbon)
	effect.bubbles = [
		stream("Bubbles", "bubble", {"amount": 90, "life": 1.3, "speed": Vector2(0.1, 0.7), "spread": 180.0, "gravity": 0.9, "damping": 0.6, "scale": Vector2(0.02, 0.075), "ball": 0.28, "color": Color(0.86, 0.97, 1.0, 0.8), "turbulence": 0.5, "fade": Vector2(0.03, 0.6), "at": Vector3(0, 0.95, 0.5)}),
		stream("Fizz", "bubble", {"amount": 150, "life": 0.8, "speed": Vector2(0.1, 0.5), "spread": 180.0, "gravity": 0.5, "damping": 0.8, "scale": Vector2(0.008, 0.024), "ball": 0.22, "color": Color(0.9, 1.0, 1.0, 0.75), "fade": Vector2(0.0, 0.5), "at": Vector3(0, 0.95, 0.4)}),
		stream("Cloud", "mist", {"amount": 16, "life": 0.7, "speed": Vector2(0.05, 0.3), "spread": 180.0, "scale": Vector2(0.35, 0.6), "color": Color(0.75, 0.95, 1.0, 0.13), "fade": Vector2(0.15, 0.4), "grow": Vector2(0.6, 1.6), "at": Vector3(0, 0.95, 0.6)}),
	]
	finish()


func _footprints() -> void:
	if not start("footprints_wet", "wet_footprints"):
		return
	var effect := holder as WetFootprints
	effect.albedo = load("res://assets/textures/effects/footprint_albedo.png")
	effect.orm = load("res://assets/textures/effects/footprint_orm.png")
	finish()
