extends "../environment/fx/build_effects.gd"
## Writes the effects of the boss fights, with the building blocks of the other
## effects: one-shot effects in scenes/effects/, and the lasting parts of the
## attacks in scenes/enemies/boss/effects/.
##
##   python tools/gd.py headless --script <project>/tools/art/effects/build_boss_effects.gd

const LASTING := "res://scenes/enemies/boss/effects/"
const RESONANCE := Color(1.0, 0.34, 0.42)
const EMBER := Color(1.0, 0.45, 0.14)
## The colour of attacks that were sent back.
const TURNED := Color(0.12, 0.66, 1.0)

var stage: Node3D


func _make_materials() -> void:
	const NOISE := "res://assets/textures/water/foam.png"
	_shader_material("plasma_orb", "plasma_orb", {"noise_texture": NOISE})
	_shader_material("plasma_halo", "plasma_halo", {"noise_texture": NOISE}, 1)
	_shader_material("plasma_mouth", "plasma_halo", {"noise_texture": NOISE, "skin": 0.3, "energy": 2.6}, 1)
	_shader_material("plasma_tail", "plasma_tail", {"noise_texture": NOISE})
	_shader_material("plasma_beam", "plasma_beam", {"noise_texture": NOISE})
	_shader_material("plasma_core", "plasma_core", {}, 1)
	_shader_material("boil_tube", "boil_tube", {"noise_texture": NOISE}, -1)
	_shader_material("pressure_ring_turned", "pressure_ring", {"noise_texture": NOISE, "color": TURNED, "energy": 2.2})
	_shader_material("shock_deep", "shock", {"strength": 0.085, "glow": 0.10, "cover": 3.0, "tint": Color(0.55, 0.8, 1.0)})


func _make_all() -> void:
	DirAccess.make_dir_recursive_absolute(LASTING)
	if begin("resonance_burst", 1.9):
		shock("Bend", "shock_deep", 4.6, 0.55)
		shock("Shock", "pressure_ring", 3.4, 0.45)
		sprites("Heart", "glow_dot", {"amount": 1, "life": 0.16, "scale": Vector2(3.0, 3.0), "color": Color(1.0, 0.62, 0.55, 0.9), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		sprites("Rays", "glow_streak", {"amount": 46, "life": 0.42, "speed": Vector2(6.0, 17.0), "spread": 180.0, "damping": 20.0, "scale": Vector2(0.6, 1.5), "quad": Vector2(0.05, 0.9), "align": true, "color": RESONANCE, "fade": Vector2(0.0, 0.3)})
		sprites("Motes", "glow_dot", {"amount": 60, "life": 1.3, "speed": Vector2(1.0, 5.0), "spread": 180.0, "damping": 4.0, "scale": Vector2(0.05, 0.13), "ball": 0.4, "color": Color(1.0, 0.3, 0.36), "late": Color(0.45, 0.1, 0.8), "turbulence": 1.2, "fade": Vector2(0.0, 0.3)})
		sprites("Bubbles", "bubble", {"amount": 90, "life": 1.6, "speed": Vector2(1.5, 6.5), "spread": 180.0, "damping": 5.0, "gravity": 2.2, "scale": Vector2(0.03, 0.12), "ball": 0.4, "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.02, 0.7)})
		sprites("Silt", "mist", {"amount": 9, "life": 1.5, "speed": Vector2(0.6, 2.2), "spread": 180.0, "damping": 2.0, "scale": Vector2(0.9, 1.7), "color": Color(0.5, 0.28, 0.36, 0.3), "fade": Vector2(0.06, 0.3), "grow": Vector2(0.4, 1.6)})
		flash(RESONANCE, 14.0, 13.0, 0.4, Vector3.ZERO)
		finish()
	# Water and light are drawn into its mouth before it spits.
	if begin("orb_gather", 0.95):
		sprites("Pull", "glow_streak", {"amount": 60, "life": 0.45, "speed": Vector2.ZERO, "radial": Vector2(-9.0, -6.0), "ball": 4.0, "scale": Vector2(0.5, 1.0), "quad": Vector2(0.035, 0.9), "align": true, "color": Color(1.0, 0.3, 0.36), "fade": Vector2(0.3, 0.85), "explosive": 0.1})
		sprites("Bubbles", "bubble", {"amount": 70, "life": 0.6, "speed": Vector2.ZERO, "radial": Vector2(-7.0, -4.5), "ball": 4.2, "scale": Vector2(0.03, 0.09), "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.2, 0.85), "explosive": 0.1})
		sprites("Heart", "glow_dot", {"amount": 1, "life": 0.85, "scale": Vector2(2.4, 2.4), "color": Color(1.0, 0.34, 0.36, 0.8), "fade": Vector2(0.75, 0.9), "vary": 0.0, "grow": Vector2(0.1, 1.2)})
		finish()
	# An attack that was sent back: where it was struck, and where it lands.
	if begin("orb_return", 1.3):
		shock("Bend", "shock_strong", 3.6, 0.35)
		shock("Shock", "pressure_ring_turned", 2.8, 0.35)
		sprites("Heart", "glow_dot", {"amount": 1, "life": 0.13, "scale": Vector2(3.4, 3.4), "color": Color(0.7, 0.95, 1.0, 0.9), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		sprites("Rays", "glow_streak", {"amount": 44, "life": 0.35, "speed": Vector2(9.0, 24.0), "spread": 42.0, "damping": 24.0, "scale": Vector2(0.7, 1.6), "quad": Vector2(0.05, 1.0), "align": true, "color": TURNED, "fade": Vector2(0.0, 0.3)})
		sprites("Spray", "spray_burst_power", {"amount": 4, "life": 0.4, "scale": Vector2(1.6, 2.6), "color": Color(0.72, 0.95, 1.0), "fade": Vector2(0.0, 0.85), "vary": 0.2})
		sprites("Bubbles", "bubble", {"amount": 60, "life": 1.1, "speed": Vector2(2.0, 8.0), "spread": 60.0, "damping": 5.0, "gravity": 2.0, "scale": Vector2(0.03, 0.1), "ball": 0.3, "color": Color(0.85, 0.97, 1.0, 0.85), "fade": Vector2(0.0, 0.7)})
		flash(TURNED, 14.0, 12.0, 0.3, Vector3.ZERO)
		finish()
	if begin("counter_burst", 2.0):
		shock("Bend", "shock_deep", 8.0, 0.6)
		shock("Shock", "pressure_ring_turned", 5.5, 0.5)
		sprites("Heart", "glow_dot", {"amount": 1, "life": 0.18, "scale": Vector2(6.0, 6.0), "color": Color(0.6, 0.9, 1.0, 0.9), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		sprites("Rays", "glow_streak", {"amount": 80, "life": 0.5, "speed": Vector2(8.0, 24.0), "spread": 180.0, "damping": 20.0, "scale": Vector2(0.9, 2.0), "quad": Vector2(0.06, 1.1), "align": true, "color": TURNED, "fade": Vector2(0.0, 0.3)})
		sprites("Bubbles", "bubble", {"amount": 160, "life": 1.8, "speed": Vector2(2.0, 10.0), "spread": 180.0, "damping": 4.0, "gravity": 2.2, "scale": Vector2(0.05, 0.2), "ball": 1.0, "color": Color(0.88, 0.97, 1.0, 0.85), "fade": Vector2(0.0, 0.7)})
		flash(TURNED, 20.0, 22.0, 0.45, Vector3.ZERO)
		finish()
	# The push of something enormous: a roar, a bite, a wall that breaks.
	if begin("pressure_wave", 1.8):
		shock("Bend", "shock_deep", 9.0, 0.7)
		shock("Ring", "pressure_ring_cold", 7.5, 0.6)
		sprites("Bubbles", "bubble", {"amount": 110, "life": 1.5, "speed": Vector2(5.0, 13.0), "spread": 180.0, "damping": 7.0, "gravity": 1.6, "scale": Vector2(0.04, 0.15), "ball": 1.0, "color": Color(0.85, 0.95, 1.0, 0.7), "fade": Vector2(0.02, 0.6)})
		finish()
	# Water torn open behind a body that shoots forwards. Up is where it came from.
	if begin("lunge_wave", 1.7):
		shock("Bend", "shock_deep", 8.0, 0.5)
		sprites("Streaks", "glow_streak", {"amount": 40, "life": 0.5, "speed": Vector2(6.0, 18.0), "spread": 24.0, "damping": 12.0, "ball": 2.4, "scale": Vector2(0.8, 2.0), "quad": Vector2(0.04, 1.3), "align": true, "color": Color(0.35, 0.6, 0.8, 0.5), "fade": Vector2(0.05, 0.4)})
		sprites("Bubbles", "bubble", {"amount": 150, "life": 1.5, "speed": Vector2(3.0, 12.0), "spread": 35.0, "damping": 4.0, "gravity": 1.6, "ball": 2.4, "scale": Vector2(0.05, 0.2), "turbulence": 1.0, "color": Color(0.85, 0.95, 1.0, 0.8), "fade": Vector2(0.02, 0.6)})
		finish()
	if begin("tail_wave", 1.9):
		shock("Bend", "shock_deep", 13.0, 0.6)
		sprites("Sweep", "bubble", {"amount": 200, "life": 1.3, "speed": Vector2(0.4, 1.2), "gravity": 1.6, "damping": 2.0, "ring": 7.0, "ring_height": 1.6, "radial": Vector2(6.0, 13.0), "orbit": 14.0, "scale": Vector2(0.05, 0.2), "color": Color(0.85, 0.95, 1.0, 0.8), "fade": Vector2(0.05, 0.6)})
		sprites("Silt", "mist", {"amount": 24, "life": 1.8, "speed": Vector2(0.2, 0.8), "ring": 7.0, "ring_height": 1.0, "radial": Vector2(5.0, 9.0), "damping": 3.0, "scale": Vector2(1.6, 3.0), "color": Color(0.4, 0.55, 0.64, 0.3), "fade": Vector2(0.08, 0.35), "grow": Vector2(0.5, 1.7)})
		finish()
	if begin("rock_crash", 3.4):
		shock("Bend", "shock_deep", 9.0, 0.55)
		sprites("Dust", "smoke_puff", {"amount": 26, "life": 3.0, "speed": Vector2(1.5, 6.5), "spread": 75.0, "damping": 2.6, "scale": Vector2(2.0, 4.0), "ball": 1.2, "color": Color(0.2, 0.27, 0.32, 0.65), "fade": Vector2(0.04, 0.35), "grow": Vector2(0.4, 1.8)})
		sprites("Rocks", "metal_shard", {"amount": 34, "life": 2.0, "speed": Vector2(4.0, 13.0), "spread": 65.0, "damping": 2.2, "gravity": -5.0, "scale": Vector2(0.4, 1.7), "mesh": _shard_mesh(Vector3(0.5, 0.4, 0.42)), "fade": Vector2(0.0, 0.9)})
		sprites("Bubbles", "bubble", {"amount": 120, "life": 2.0, "speed": Vector2(2.0, 8.0), "spread": 80.0, "damping": 3.0, "gravity": 2.4, "ball": 1.2, "scale": Vector2(0.05, 0.2), "color": Color(0.85, 0.95, 1.0, 0.8), "fade": Vector2(0.02, 0.7)})
		finish()
	# Up is the way the beam goes.
	if begin("beam_strike", 1.2):
		shock("Bend", "shock_deep", 7.0, 0.45)
		shock("Shock", "pressure_ring", 4.0, 0.35)
		sprites("Heart", "glow_dot", {"amount": 1, "life": 0.14, "scale": Vector2(5.0, 5.0), "color": Color(1.0, 0.55, 0.45, 0.9), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		sprites("Rays", "glow_streak", {"amount": 40, "life": 0.35, "speed": Vector2(8.0, 26.0), "spread": 38.0, "damping": 22.0, "scale": Vector2(0.8, 1.8), "quad": Vector2(0.05, 1.1), "align": true, "color": RESONANCE, "fade": Vector2(0.0, 0.3)})
		flash(RESONANCE, 16.0, 20.0, 0.3, Vector3.ZERO)
		finish()
	if begin("debris_impact", 3.2):
		shock("Bend", "shock_deep", 6.0, 0.5, Vector3(0, 0.6, 0))
		shock("Shock", "pressure_ring_cold", 4.0, 0.5, Vector3(0, 0.6, 0))
		sprites("Silt", "mist", {"amount": 26, "life": 2.8, "speed": Vector2(0.6, 1.6), "spread": 60.0, "damping": 1.0, "gravity": 0.15, "scale": Vector2(1.4, 2.6), "ring": 1.1, "radial": Vector2(2.0, 4.5), "color": Color(0.26, 0.34, 0.4, 0.55), "fade": Vector2(0.06, 0.35), "grow": Vector2(0.5, 1.7)})
		sprites("Shards", "metal_shard", {"amount": 16, "life": 1.3, "speed": Vector2(2.5, 6.0), "spread": 62.0, "damping": 1.6, "gravity": -5.0, "scale": Vector2(0.5, 1.4), "mesh": _plate(Vector3(0.26, 0.17, 0.02)), "fade": Vector2(0.0, 0.9)})
		sprites("Bubbles", "bubble", {"amount": 60, "life": 2.2, "speed": Vector2(0.8, 3.0), "spread": 80.0, "damping": 1.8, "gravity": 2.2, "scale": Vector2(0.04, 0.14), "ball": 0.8, "turbulence": 0.6, "color": Color(0.85, 0.95, 1.0, 0.8), "fade": Vector2(0.02, 0.7)})
		finish()
	_orb()
	_debris()
	_beam()
	_cable()
	_maelstrom()


## Turns a one-shot into a steady stream.
func _stream(node_name: String, material: String, o: Dictionary) -> GPUParticles3D:
	o.merge({"explosive": 0.0})
	var particles := sprites(node_name, material, o)
	particles.one_shot = false
	particles.emitting = true
	particles.randomness = 0.6
	particles.visibility_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	return particles


func _open(root: Node3D, id: String) -> void:
	holder = null
	stage = root
	stage.name = id.to_pascal_case()
	effect_id = id


func _close() -> void:
	var packed := PackedScene.new()
	packed.pack(stage)
	ResourceSaver.save(packed, LASTING + effect_id + ".tscn")
	stage.free()
	stage = null
	print("lasting effect ", effect_id)


func _add(node: Node) -> void:
	if stage == null:
		super(node)
		return
	stage.add_child(node)
	node.owner = stage


func _view(node_name: String, mesh: Mesh, material: String) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = node_name
	view.mesh = mesh
	view.material_override = load(material if material.begins_with("res://") else MATERIALS + material + ".tres")
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(view)
	return view


func _quad(size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	return quad


func _tube(radius: float, length: float, sides: int = 24, rings: int = 1) -> CylinderMesh:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = length
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = sides
	tube.rings = rings
	return tube


func _lamp(color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	_add(light)
	return light


func _plate(size: Vector3) -> BoxMesh:
	var plate := BoxMesh.new()
	plate.size = size
	return plate


func _orb() -> void:
	_open(Node3D.new(), "orb_look")
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	strip.center_offset = Vector3(0, 0, 0.5)
	strip.subdivide_depth = 24
	var tail := _view("Tail", strip, "plasma_tail")
	tail.scale = Vector3(1.7, 1.7, 5.5)
	tail.custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	var ball := SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 48
	ball.rings = 24
	_view("Skin", ball, "plasma_orb")
	_view("Halo", _quad(3.7), "plasma_halo")
	_stream("Trail", "glow_dot", {"amount": 70, "life": 1.0, "speed": Vector2(0.1, 0.6), "spread": 180.0, "scale": Vector2(0.04, 0.13), "ball": 0.5, "grow": Vector2(1.0, 0.1), "color": Color(0.95, 0.2, 0.26), "late": Color(0.3, 0.05, 0.6), "turbulence": 0.9, "fade": Vector2(0.03, 0.4)})
	_stream("Bubbles", "bubble", {"amount": 46, "life": 1.3, "speed": Vector2(0.1, 0.8), "spread": 180.0, "gravity": 1.4, "scale": Vector2(0.025, 0.09), "ball": 0.6, "color": Color(0.9, 0.95, 1.0, 0.7), "fade": Vector2(0.05, 0.7)})
	_lamp(RESONANCE, 3.4, 10.0)
	_close()


func _debris() -> void:
	_open(Node3D.new(), "debris_look")
	for letter: String in ["a", "b", "c"]:
		var piece := Node3D.new()
		piece.name = "Piece" + letter.to_upper()
		_add(piece)
		var view := MeshInstance3D.new()
		view.name = "Mesh"
		view.mesh = load("res://assets/environments/abyss/hull_shard_%s.res" % letter)
		piece.add_child(view)
		view.owner = stage
	_stream("Bubbles", "bubble", {"amount": 60, "life": 1.6, "speed": Vector2(0.2, 1.0), "spread": 180.0, "gravity": 1.5, "scale": Vector2(0.05, 0.16), "ball": 1.0, "turbulence": 0.5, "color": Color(0.85, 0.95, 1.0, 0.75), "fade": Vector2(0.05, 0.6)})
	_stream("Silt", "mist", {"amount": 14, "life": 1.5, "speed": Vector2(0.1, 0.5), "spread": 180.0, "scale": Vector2(0.9, 1.7), "ball": 0.8, "color": Color(0.3, 0.42, 0.5, 0.35), "fade": Vector2(0.1, 0.4), "grow": Vector2(0.6, 1.6)})
	_close()
	_open(Node3D.new(), "debris_marker")
	var plane := PlaneMesh.new()
	# The shader draws the edge of the danger at 1 / 1.18 of the half size.
	plane.size = Vector2.ONE * 1.7 * 2.0 * 1.18
	_view("Ring", plane, "fall_marker")
	var shaft := _view("Shaft", _tube(1.55, 27.0, 32), "fall_shaft")
	shaft.position.y = 13.5
	_close()


## The tubes are one metre long and stretched to the length of the beam.
func _beam() -> void:
	var sideways := Basis(Vector3.RIGHT, PI * 0.5)
	_open(MeshInstance3D.new(), "beam_ray")
	var root := stage as MeshInstance3D
	root.mesh = _tube(0.2, 1.0, 16, 160)
	root.material_override = load(MATERIALS + "plasma_core.tres")
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.basis = sideways
	_view("Shell", _tube(0.8, 1.0, 32, 160), "plasma_beam")
	_view("Boil", _tube(1.7, 1.0, 28, 60), "boil_tube")
	_close()
	_open(Node3D.new(), "beam_wake")
	var boil := _stream("Bubbles", "bubble", {"amount": 420, "life": 1.1, "speed": Vector2(0.4, 2.6), "spread": 180.0, "damping": 1.5, "gravity": 2.6, "scale": Vector2(0.03, 0.13), "turbulence": 0.8, "color": Color(1.0, 0.86, 0.88, 0.75), "fade": Vector2(0.05, 0.6)})
	(boil.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	(boil.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.7, 0.7, 20.0)
	boil.process_material.resource_local_to_scene = true
	boil.emitting = false
	boil.visibility_aabb = AABB(Vector3(-6, -6, -70), Vector3(12, 16, 140))
	for i in 5:
		var lamp := _lamp(RESONANCE, 0.0, 12.0)
		lamp.name = "Light%d" % (i + 1)
		lamp.visible = false
	_close()
	_open(MeshInstance3D.new(), "beam_warning")
	root = stage as MeshInstance3D
	root.mesh = _tube(0.09, 1.0, 10)
	root.material_override = load(MATERIALS + "resonance_warning.tres")
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.basis = sideways
	_close()
	# Where it strikes the rock.
	_open(Node3D.new(), "beam_end")
	_view("Glow", _quad(6.0), "plasma_mouth")
	_stream("Sparks", "glow_streak", {"amount": 60, "life": 0.45, "speed": Vector2(4.0, 10.0), "spread": 80.0, "dir": Vector3.BACK, "damping": 9.0, "scale": Vector2(0.5, 1.2), "quad": Vector2(0.05, 0.8), "align": true, "color": Color(1.0, 0.5, 0.45), "fade": Vector2(0.0, 0.3)})
	_stream("Bubbles", "bubble", {"amount": 80, "life": 1.3, "speed": Vector2(1.0, 4.0), "spread": 85.0, "dir": Vector3.BACK, "damping": 2.5, "gravity": 2.5, "scale": Vector2(0.04, 0.14), "ball": 0.5, "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.03, 0.6)})
	_stream("Silt", "mist", {"amount": 18, "life": 1.6, "speed": Vector2(1.0, 3.0), "spread": 80.0, "dir": Vector3.BACK, "damping": 1.5, "scale": Vector2(1.0, 2.0), "color": Color(0.45, 0.3, 0.34, 0.4), "fade": Vector2(0.08, 0.4), "grow": Vector2(0.6, 1.6)})
	_lamp(RESONANCE, 6.0, 14.0).position.z = 0.8
	_close()
	# And where it leaves the mouth.
	_open(Node3D.new(), "beam_mouth")
	_view("Glow", _quad(6.0), "plasma_mouth")
	var ball := SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 48
	ball.rings = 24
	_view("Heart", ball, "plasma_orb")
	_stream("Gather", "glow_streak", {"amount": 70, "life": 0.5, "speed": Vector2.ZERO, "radial": Vector2(-8.5, -6.0), "scale": Vector2(0.5, 1.1), "quad": Vector2(0.035, 0.9), "align": true, "ball": 4.0, "color": RESONANCE, "fade": Vector2(0.3, 0.85), "spread": 180.0})
	_stream("Bubbles", "bubble", {"amount": 50, "life": 0.7, "speed": Vector2.ZERO, "radial": Vector2(-6.0, -4.0), "scale": Vector2(0.03, 0.1), "ball": 4.0, "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.2, 0.85), "spread": 180.0})
	_lamp(RESONANCE, 4.0, 12.0)
	_close()


func _cable() -> void:
	_open(Node3D.new(), "cable_look")
	var cable := _view("Cable", load("res://assets/environments/abyss/crown_cable.res"), "res://resources/materials/creatures/whip_cable.tres")
	# Its root sits in the harness; the free end thrashes past the point to grasp.
	cable.position = Vector3(0, -1.75, -0.3)
	cable.rotation.x = 0.35
	cable.extra_cull_margin = 2.0
	_view("Glow", _quad(2.6), "ember_glow_strong").position = Vector3(0, 0.6, 0.5)
	_stream("Sparks", "glow_streak", {"amount": 34, "life": 0.5, "speed": Vector2(2.0, 6.5), "spread": 180.0, "damping": 6.0, "gravity": -3.0, "scale": Vector2(0.35, 0.8), "quad": Vector2(0.05, 0.7), "align": true, "ball": 0.7, "color": Color(1.0, 0.66, 0.3), "fade": Vector2(0.0, 0.35), "at": Vector3(0, 0.8, 0.5)})
	_stream("Bubbles", "bubble", {"amount": 26, "life": 1.3, "speed": Vector2(0.3, 1.2), "spread": 180.0, "gravity": 2.0, "scale": Vector2(0.03, 0.1), "ball": 0.6, "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.03, 0.7), "at": Vector3(0, 0.8, 0.5)})
	_lamp(EMBER, 3.5, 9.0).position = Vector3(0, 0.9, 0.5)
	_close()


func _maelstrom() -> void:
	_open(Node3D.new(), "maelstrom")
	for i in 3:
		var sheet_view := _view("Sheet%d" % (i + 1), _tube_mesh(), "maelstrom")
		sheet_view.set_instance_shader_parameter(&"seed", i * 0.5)
		sheet_view.custom_aabb = AABB(Vector3(-24, 0, -24), Vector3(48, 32, 48))
	var foam := _stream("Bubbles", "bubble", {"amount": 260, "life": 3.0, "speed": Vector2(0.4, 1.0), "gravity": 1.6, "scale": Vector2(0.06, 0.22), "ring": 9.0, "ring_height": 14.0, "orbit": 9.0, "color": Color(0.85, 0.95, 1.0, 0.8), "fade": Vector2(0.1, 0.7), "at": Vector3(0, 8, 0)})
	foam.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 50, 60))
	_close()
