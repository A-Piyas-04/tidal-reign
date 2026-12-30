extends "../environment/fx/build_effects.gd"
## Writes the effects of the Sovereign fight, with the building blocks of the other
## effects: two one-shot effects in scenes/effects/, and the lasting parts of its
## attacks in scenes/enemies/boss/effects/.
##
##   python tools/gd.py headless --script <project>/tools/art/effects/build_boss_effects.gd

const LASTING := "res://scenes/enemies/boss/effects/"
const RESONANCE := Color(1.0, 0.34, 0.42)
const EMBER := Color(1.0, 0.45, 0.14)

var stage: Node3D


func _make_materials() -> void:
	pass


func _make_all() -> void:
	DirAccess.make_dir_recursive_absolute(LASTING)
	if begin("resonance_burst", 1.6):
		shock("Shock", "pressure_ring", 3.2, 0.5)
		sprites("Heart", "glow_dot", {"amount": 1, "life": 0.18, "scale": Vector2(2.6, 2.6), "color": Color(1.0, 0.7, 0.68, 0.8), "fade": Vector2(0.0, 0.2), "vary": 0.0})
		sprites("Rays", "glow_streak", {"amount": 34, "life": 0.4, "speed": Vector2(5.0, 11.0), "spread": 180.0, "damping": 13.0, "scale": Vector2(0.6, 1.2), "quad": Vector2(0.05, 0.8), "align": true, "color": RESONANCE, "fade": Vector2(0.0, 0.3)})
		sprites("Motes", "glow_dot", {"amount": 40, "life": 1.2, "speed": Vector2(0.8, 3.4), "spread": 180.0, "damping": 3.0, "scale": Vector2(0.05, 0.14), "ball": 0.4, "color": Color(1.0, 0.4, 0.5), "late": Color(0.5, 0.25, 1.0), "turbulence": 0.8, "fade": Vector2(0.0, 0.3)})
		sprites("Bubbles", "bubble", {"amount": 50, "life": 1.4, "speed": Vector2(0.8, 3.2), "spread": 180.0, "damping": 3.0, "gravity": 1.9, "scale": Vector2(0.03, 0.1), "ball": 0.4, "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.02, 0.7)})
		flash(RESONANCE, 9.0, 10.0, 0.35, Vector3.ZERO)
		finish()
	if begin("debris_impact", 3.2):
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
	_view("Core", _quad(3.4), "resonance_core")
	var ball := SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 48
	ball.rings = 24
	_view("Skin", ball, "resonance_orb")
	_stream("Trail", "glow_dot", {"amount": 60, "life": 0.9, "speed": Vector2(0.1, 0.4), "spread": 180.0, "scale": Vector2(0.08, 0.22), "ball": 0.3, "grow": Vector2(1.0, 0.15), "color": Color(0.7, 0.12, 0.2), "late": Color(0.22, 0.06, 0.6), "turbulence": 0.5, "fade": Vector2(0.03, 0.4)})
	_stream("Bubbles", "bubble", {"amount": 26, "life": 1.3, "speed": Vector2(0.1, 0.6), "spread": 180.0, "gravity": 1.2, "scale": Vector2(0.025, 0.08), "ball": 0.5, "color": Color(0.9, 0.95, 1.0, 0.7), "fade": Vector2(0.05, 0.7)})
	_lamp(RESONANCE, 2.6, 8.0)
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
	root.mesh = _tube(0.42, 1.0, 20, 60)
	root.material_override = load(MATERIALS + "resonance_beam_core.tres")
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.basis = sideways
	_view("Shell", _tube(1.0, 1.0, 28, 80), "resonance_beam")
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
	_view("Glow", _quad(5.5), "resonance_core")
	_stream("Sparks", "glow_streak", {"amount": 60, "life": 0.45, "speed": Vector2(4.0, 10.0), "spread": 80.0, "dir": Vector3.BACK, "damping": 9.0, "scale": Vector2(0.5, 1.2), "quad": Vector2(0.05, 0.8), "align": true, "color": Color(1.0, 0.5, 0.45), "fade": Vector2(0.0, 0.3)})
	_stream("Bubbles", "bubble", {"amount": 80, "life": 1.3, "speed": Vector2(1.0, 4.0), "spread": 85.0, "dir": Vector3.BACK, "damping": 2.5, "gravity": 2.5, "scale": Vector2(0.04, 0.14), "ball": 0.5, "color": Color(0.9, 0.95, 1.0, 0.8), "fade": Vector2(0.03, 0.6)})
	_stream("Silt", "mist", {"amount": 18, "life": 1.6, "speed": Vector2(1.0, 3.0), "spread": 80.0, "dir": Vector3.BACK, "damping": 1.5, "scale": Vector2(1.0, 2.0), "color": Color(0.45, 0.3, 0.34, 0.4), "fade": Vector2(0.08, 0.4), "grow": Vector2(0.6, 1.6)})
	_lamp(RESONANCE, 6.0, 14.0).position.z = 0.8
	_close()
	# And where it leaves the mouth.
	_open(Node3D.new(), "beam_mouth")
	_view("Glow", _quad(6.0), "resonance_core")
	_stream("Gather", "glow_dot", {"amount": 40, "life": 0.6, "speed": Vector2.ZERO, "radial": Vector2(-3.4, -2.4), "scale": Vector2(0.08, 0.2), "ball": 2.0, "color": RESONANCE, "fade": Vector2(0.3, 0.8), "spread": 180.0})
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
