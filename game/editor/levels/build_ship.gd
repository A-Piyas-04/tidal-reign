extends RefCounted
## Builds scenes/levels/ship/ship.tscn. A storm at night: a run through the swell
## from a reef in the south (+Z), then the control ship Resolute, bow to the north.
## The hull's origin is amidships on the waterline; its main deck is at 6 m.

const COAST := "res://scenes/environment/coast/%s.tscn"
const REEF := "res://scenes/environment/reef/%s.tscn"
const PROPS := "res://scenes/environment/props/%s.tscn"
const KIT := "res://scenes/environment/industrial/%s.tscn"
const PERSISTENT := "res://scenes/effects/persistent/%s.tscn"
const FOLDER := "res://assets/levels/ship"
const OPERATIVE := "res://scenes/enemies/operative.tscn"
const SENTINEL := "res://scenes/enemies/sentinel_drone.tscn"
const HEALTH := "res://scenes/pickups/health_pickup.tscn"
const CANISTER := "res://scenes/gadgets/canister.tscn"
const CRATE := "res://scenes/gadgets/loose_crate.tscn"

const START := Vector2(0, 352)
const DECK := 6.0
const WARM := Color(1.0, 0.72, 0.42)
const COLD := Color(0.72, 0.88, 1.0)
const RED := Color(1.0, 0.25, 0.1)
const CYAN := Color(0.25, 0.9, 1.0)
const DEEP := Vector3(38, -34, -6)
const GATES: Array[Vector2] = [Vector2(4, 312), Vector2(24, 274), Vector2(6, 236), Vector2(-24, 198), Vector2(-6, 158), Vector2(20, 120), Vector2(4, 82)]

var level: LevelBuilder
var ground: HeightField
var hull: RockingPlatform
var rock := load("res://resources/materials/terrain_coast.tres") as Material


func build() -> void:
	var root := LevelRoot.new()
	root.name = "Ship"
	level = LevelBuilder.new(root, 23)
	root.ambience = &"amb_storm"
	root.music = &"mus_ship"
	_setting()
	_start_reef()
	_chase()
	_hull()
	_aft_deck()
	_mid_deck()
	_bridge()
	_disaster()
	_deep()
	level.navigation(AABB(Vector3(-8, 5, -20), Vector3(16, 3.4, 55)), FOLDER + "/navigation.res", hull)
	level.standard(&"ship", ground.on_ground(START.x, START.y, 0.1), 0.0)
	level.verify()
	level.save("res://scenes/levels/ship/ship.tscn")
	root.free()


# --- Sea ---

func _setting() -> void:
	level.scene("res://scenes/environment/lighting/storm_night.tscn", level.root, Vector3.ZERO, 0.0, 1.0, "Lighting")
	var sea := WaterRegion.new()
	sea.size = Vector2(1600, 1600)
	sea.depth = 70.0
	sea.sea_state = load("res://resources/environments/sea/storm.tres")
	sea.underwater_look = load("res://resources/environments/underwater/abyss.tres")
	sea.material = load("res://resources/materials/water_surface.tres")
	level.add(sea, level.root, "Water")
	level.blocker(level.root, Vector3(0, -66, 100), Vector3(1600, 4, 1600), 0, "rock", "SeaFloor")
	for entry: Array in [[Vector3(-190, 0, 150), Vector3(560, 80, 60), -90.0], [Vector3(190, 0, 150), Vector3(560, 80, 60), 90.0], [Vector3(0, 0, -150), Vector3(440, 80, 60), 180.0], [Vector3(0, 0, 420), Vector3(440, 80, 60), 0.0]]:
		var current := CurrentZone.new()
		current.position = entry[0]
		current.rotation.y = deg_to_rad(entry[2])
		current.strength = 60.0
		level.add(current, level.folder("Edges"), "Current")
		level.add(level.box_shape(entry[1]), current, "Shape")


func _start_reef() -> void:
	ground = HeightField.new(Rect2(-56, 312, 112, 96), -26.0)
	var noise := ground.noise
	ground.hill(START + Vector2(0, 8), 13, 2.6, 22, 0.35)
	ground.hill(START + Vector2(-20, 14), 7, 7, 16, 0.6)
	ground.hill(START + Vector2(21, 16), 8, 9, 16, 0.6)
	ground.path([Vector3(START.x, 2.4, START.y + 3), Vector3(START.x, 1.9, START.y - 6), Vector3(START.x + 1, -3.5, START.y - 26)], 5.0, 5.0)
	ground.rocky(START, 60)
	ground.sculpt(func(place: Vector2, height: float) -> float: return height + noise.get_noise_2dv(place * 5.0) * 0.35)
	ground.build(level, level.folder("Ground"), rock, FOLDER + "/ground", "rock")
	var rocks := level.folder("Rocks")
	for entry: Array in [["boulder_01", -11, 346, 200, 1.5], ["boulder_01", 11.5, 350, 10, 1.3], ["namaqualand_boulder_05", 9.5, 343, 80, 1.1],
			["namaqualand_boulder_02", -9, 339.5, 330, 1.1], ["boulder_01", 14, 359, 80, 1.6], ["namaqualand_boulder_04", 1.5, 364, 150, 1.5]]:
		level.scene(COAST % entry[0], rocks, ground.on_ground(entry[1], entry[2], -0.7), entry[3], entry[4])
	for entry: Array in [["sea_stack_a", -46, 338, 30, 1.0], ["sea_stack_b", 48, 328, 80, 1.1], ["sea_stack_c", 62, 250, 0, 1.0], ["sea_stack_b", -70, 236, 140, 1.2], ["sea_stack_a", -64, 120, 200, 0.9], ["sea_stack_c", 70, 160, 60, 1.2]]:
		level.scene(REEF % entry[0], rocks, Vector3(entry[1], 0, entry[2]), entry[3], entry[4])
	# What the storm has already washed up here.
	level.scene(KIT % "container_open", rocks, ground.on_ground(-6.5, 355.5, -0.5), 28, 1.0, "Washed", Vector3(0.12, 0, 0.16))
	level.scene(PROPS % "life_jacket", rocks, ground.on_ground(-2.6, 351, 0.05), 40, 1.0, "LifeJacket", Vector3(-1.5, 0, 0))
	level.scene(PROPS % "lifebuoy", rocks, ground.on_ground(3.2, 353, 0.05), 100, 1.0, "Lifebuoy", Vector3(-1.5, 0, 0))
	level.checkpoint(&"open_sea", 0, ground.on_ground(START.x, START.y, 0.1), 0)


func _chase() -> void:
	var run := GateCourse.new()
	level.add(run, level.folder("Sea"), "ChaseRun")
	for i in GATES.size():
		var before := GATES[i - 1] if i > 0 else START
		var after := GATES[i + 1] if i + 1 < GATES.size() else Vector2(0, 50)
		_buoy_gate(run, GATES[i], rad_to_deg(atan2(before.x - after.x, before.y - after.y)), 15.0, "Gate%d" % (i + 1))
	# Cargo torn from the ship: something to steer around on every leg.
	var cargo := level.folder("Sea/Cargo")
	for entry: Array in [["container_a", 13, 296, 30], ["container_b", 3, 288, 100], ["container_c", 26, 256, 60], ["container_a", 12, 250, 150], ["container_b", -8, 222, 20], ["container_c", -2, 214, 80],
			["container_a", -28, 180, 45], ["container_b", -12, 178, 120], ["container_c", 6, 142, 10], ["container_a", 16, 138, 95], ["container_b", 8, 104, 50], ["container_c", 20, 100, 160], ["container_a", -10, 92, 0]]:
		_adrift(cargo, KIT % entry[0], Vector2(entry[1], entry[2]), entry[3], 1.0, -1.5, 4.0)
	for i in 16:
		var at := Vector2(level.random.randf_range(-34, 36), level.random.randf_range(60, 318))
		if _off_course(at) > 5.0:
			_adrift(cargo, PROPS % ["wooden_crate_02", "barrel_01", "barrel_03", "plastic_crate_02", "wooden_crate_01"][i % 5], at, i * 47.0, 1.3, -0.45, 1.2)


func _off_course(at: Vector2) -> float:
	var best := INF
	for i in GATES.size():
		var before := GATES[i - 1] if i > 0 else START
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, before, GATES[i])))
	return best


func _adrift(parent: Node3D, path: String, at: Vector2, yaw: float, size: float, lift: float, reach: float) -> void:
	var float_node := FloatingProp.new()
	float_node.position = Vector3(at.x, lift, at.y)
	float_node.rotation.y = deg_to_rad(yaw)
	float_node.lift = lift
	float_node.reach = reach
	float_node.follow = 2.5
	float_node.active_distance = 130.0
	level.add(float_node, parent, "Adrift")
	level.scene(path, float_node, Vector3.ZERO, 0, size, "Model", Vector3(level.random.randf_range(-0.25, 0.25), 0, level.random.randf_range(-0.2, 0.2)))


func _buoy_gate(parent: Node3D, at: Vector2, yaw: float, wide: float, gate_name: String) -> void:
	var gate := MissionZone.new()
	gate.position = Vector3(at.x, 2.0, at.y)
	gate.rotation.y = deg_to_rad(yaw)
	level.add(gate, parent, gate_name)
	level.add(level.box_shape(Vector3(wide, 16, 3)), gate, "Shape")
	var glow := level.add(Node3D.new(), gate, "Active") as Node3D
	for side: float in [-0.5, 0.5]:
		var buoy := FloatingProp.new()
		buoy.position = Vector3(side * wide, -2.0, 0)
		buoy.lift = -0.7
		buoy.active_distance = 220.0
		level.add(buoy, gate, "Buoy")
		level.scene(PROPS % "ocean_buoy", buoy, Vector3.ZERO, level.random.randf() * 360.0, 1.7)
		var beam := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.18
		shape.bottom_radius = 0.18
		shape.height = 22.0
		shape.cap_top = false
		shape.cap_bottom = false
		beam.mesh = shape
		beam.material_override = load("res://resources/materials/marker_beam.tres")
		beam.position = Vector3(side * wide, 11.0, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add(beam, glow, "Beam")
		level.light(glow, Vector3(side * wide, 3.0, 0), CYAN, 4.0, 12.0).distance_fade_enabled = false


# --- The Resolute ---

func _hull() -> void:
	hull = RockingPlatform.new()
	hull.roll_degrees = 2.2
	hull.pitch_degrees = 0.45
	hull.heave = 0.3
	hull.period = 9.5
	hull.sink_depth = 34.0
	hull.sink_seconds = 30.0
	hull.set_meta(&"surface", "metal")
	level.add(hull, level.folder("Ship"), "Hull")
	_fit("ship_hull", Vector3.ZERO)
	# The boat ramp reaches below the waves, so that anyone who falls in can climb back.
	_fit("steel_ramp_4x6", Vector3(0, -1.98, 48.9))
	level.zone("Ship/Zones/Stern", Vector3(0, 8.6, 28), Vector3(15, 6, 15))
	level.checkpoint(&"stern", 1, Vector3(0, DECK + 0.9, 30.5), 0)
	level.checkpoint(&"mid_deck", 2, Vector3(0, DECK + 0.9, 16.4), 0)
	level.checkpoint(&"bridge", 3, Vector3(0, DECK + 0.9, 5.2), 0)


## Bolts a kit piece onto the hull. Its collision joins the hull's own body, so
## people are carried by whatever they stand on.
func _fit(piece: String, at: Vector3, yaw: float = 0.0, collides: bool = true, tilt: Vector3 = Vector3.ZERO, folder: String = KIT, size: float = 1.0) -> Node3D:
	var place := Transform3D(Basis.from_euler(Vector3(tilt.x, deg_to_rad(yaw), tilt.z)).scaled(Vector3.ONE * size), at)
	var source := (load(folder % piece) as PackedScene).instantiate() as Node3D
	var view := level.add(Node3D.new(), hull, piece.to_pascal_case()) as Node3D
	view.transform = place
	for child in source.get_children():
		if child is CollisionShape3D:
			if collides:
				var shape := CollisionShape3D.new()
				shape.shape = _resized((child as CollisionShape3D).shape, size)
				shape.transform = Transform3D(place.basis.orthonormalized(), at) * (child as CollisionShape3D).transform
				level.add(shape, hull, piece.to_pascal_case() + "Shape")
			continue
		source.remove_child(child)
		child.owner = null
		_disown(child)
		level.add(child, view)
	source.free()
	return view


func _disown(node: Node) -> void:
	for child in node.get_children():
		child.owner = null
		_disown(child)


static func _resized(shape: Shape3D, size: float) -> Shape3D:
	if is_equal_approx(size, 1.0):
		return shape
	var made := shape.duplicate() as Shape3D
	if made is ConvexPolygonShape3D:
		var points := (made as ConvexPolygonShape3D).points
		for i in points.size():
			points[i] *= size
		(made as ConvexPolygonShape3D).points = points
	elif made is BoxShape3D:
		(made as BoxShape3D).size *= size
	return made


## A light fixed to the ship.
func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	level.light(hull, at, color, energy, reach)


func _floodlight(at: Vector3, yaw: float, color: Color = COLD, shadow: bool = false) -> void:
	_fit("light_mast", at, yaw)
	var ahead := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD
	var spot := level.spot(hull, at + Vector3(0, 5.7, 0) + ahead * 0.4, color, 9.0, 24.0, 52.0, shadow, (ahead * 0.9 + Vector3.DOWN).normalized())
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 70.0
	spot.distance_fade_length = 20.0


## Two stacked containers either side of a barred gap that slides open.
func _barrier(z: float, gate_name: String, colours: Array[String]) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_fit(colours[i], Vector3(side * 4.95, DECK, z), 0 if i == 0 else 180)
		_fit(colours[i + 2], Vector3(side * 4.95, DECK + 2.6, z), 180 if i == 0 else 0)
	var gate := Gate.new()
	gate.sync_to_physics = false
	gate.position = Vector3(0, DECK, z + 1.42)
	gate.open_offset = Vector3(4.1, 0, 0)
	gate.seconds = 2.0
	gate.shake = 0.15
	gate.set_meta(&"surface", "metal")
	level.add(gate, hull, gate_name)
	var bars := (load(KIT % "bars_4x4") as PackedScene).instantiate() as Node3D
	var view := MeshInstance3D.new()
	view.mesh = (bars.get_node("Mesh") as MeshInstance3D).mesh
	bars.free()
	level.add(view, gate, "Bars")
	var shape := level.box_shape(Vector3(4.0, 4.0, 0.24))
	shape.position.y = 2.0
	level.add(shape, gate, "Shape")
	level.light(hull, Vector3(0, DECK + 5.2, z + 1.8), RED, 3.0, 8.0)


func _aft_deck() -> void:
	# Either side of the boat ramp.
	_fit("winch", Vector3(5.3, DECK, 40.5), 180)
	_fit("winch", Vector3(-5.3, DECK, 40.5), 180)
	for side: float in [-1.0, 1.0]:
		_fit("bollard", Vector3(side * 6.9, DECK, 44.4), 90)
		_fit("bollard", Vector3(side * 6.9, DECK, 36.4), 90)
		_fit("railing_4m", Vector3(side * 2.62, DECK, 43.8), 90)
		_fit("railing_4m", Vector3(side * 2.62, DECK, 39.8), 90)
	_fit("railing_4m", Vector3(5.2, DECK, 45.7), 0)
	_fit("railing_4m", Vector3(-5.2, DECK, 45.7), 0)
	_fit("ship_crane", Vector3(-5.6, DECK, 31.2), -14)
	_fit("lifeboat", Vector3(6.9, DECK, 26.0), -90)
	_fit("lifeboat", Vector3(-6.9, DECK, 20.0), 90)
	# Cover between the ramp and the first barrier.
	_fit("hatch", Vector3(0, DECK, 23.0), 90)
	_fit("container_c", Vector3(5.6, DECK, 19.4), 90)
	_fit("container_a", Vector3(-3.4, DECK, 27.4), 8)
	for entry: Array in [["old_military_crate", 2.9, 27.6, 20, 2.0], ["wooden_military_crate", 3.2, 18.0, 70, 2.0], ["wooden_crate_02", -1.6, 17.3, 15, 1.2], ["wooden_crate_01", -5.7, 24.6, 40, 1.2], ["barrel_01", -6.9, 25.4, 0, 1.0], ["barrel_03", -6.5, 26.1, 60, 1.0]]:
		_fit(entry[0], Vector3(entry[1], DECK, entry[2]), entry[3], true, Vector3.ZERO, PROPS, entry[4])
	_floodlight(Vector3(7.2, DECK, 33.2), 60, COLD, true)
	_floodlight(Vector3(-7.2, DECK, 15.6), -130, WARM)
	_barrier(13.0, "MidGate", ["container_a", "container_b", "container_c", "container_a"])
	level.encounter("Ship/AftDeck", Vector3(0, DECK, 24), [
		[[OPERATIVE, Vector3(-1.5, DECK + 0.9, 19.0), 0.0, 180], [OPERATIVE, Vector3(5.6, DECK + 0.9, 23.6), 0.6, 180], [OPERATIVE, Vector3(-5.8, DECK + 0.9, 17.0), 1.2, 180]],
		[[OPERATIVE, Vector3(2.4, DECK + 0.9, 16.0), 0.4, 180], [OPERATIVE, Vector3(-3.6, DECK + 0.9, 16.0), 1.0, 180], [SENTINEL, Vector3(0, DECK + 5, 14.0), 1.8, 180]]])
	_supply(HEALTH, Vector3(-6.4, DECK + 1.0, 36.6), "HealthA")
	_supply(HEALTH, Vector3(6.6, DECK + 1.0, 15.4), "HealthB")
	_loose(CANISTER, Vector3(1.6, DECK + 0.7, 20.0))
	_loose(CANISTER, Vector3(-4.2, DECK + 0.7, 18.6))
	_loose(CRATE, Vector3(-6.2, DECK + 0.7, 29.0))


## Two ways round the stacks: open on the right, winding on the left.
func _mid_deck() -> void:
	_fit("container_b", Vector3(-0.4, DECK, 6.6), 90)
	_fit("container_c", Vector3(-0.4, DECK + 2.6, 6.2), 90)
	_fit("container_a", Vector3(1.0, DECK, -1.6), 90)
	_fit("container_open", Vector3(-4.6, DECK, 0.6), 0)
	_fit("container_b", Vector3(-4.8, DECK + 2.6, 0.4), 4)
	_fit("container_c", Vector3(6.4, DECK, 7.2), 90)
	_fit("hatch", Vector3(5.0, DECK, -0.6), 90)
	for entry: Array in [["wooden_military_crate", -5.4, 8.4, 10, 2.0], ["old_military_crate", 3.4, 3.4, 50, 2.0], ["wooden_crate_02", -3.0, -4.4, 25, 1.2], ["wooden_crate_01", 5.8, -5.2, 5, 1.2], ["barrel_02", 7.0, -7.6, 0, 1.0], ["barrel_01", 6.4, -7.2, 0, 1.0], ["portable_generator", -6.6, -5.4, 90, 1.0]]:
		_fit(entry[0], Vector3(entry[1], DECK, entry[2]), entry[3], true, Vector3.ZERO, PROPS, entry[4])
	# Steps up to the top of the stacks, and to the crystal over the bridge gate.
	for entry: Array in [[4.7, 1.0], [0.7, 2.6], [-0.7, 2.6], [-0.7, 3.485]]:
		_fit("wooden_military_crate", Vector3(entry[0], DECK + entry[1], -1.6), 90, true, Vector3.ZERO, PROPS, 1.9)
	_floodlight(Vector3(7.2, DECK, 10.6), 120, COLD)
	_floodlight(Vector3(-7.2, DECK, -7.0), -60, WARM)
	_barrier(-9.0, "BridgeGate", ["container_c", "container_a", "container_b", "container_c"])
	level.encounter("Ship/MidDeck", Vector3(0, DECK, 2), [
		[[OPERATIVE, Vector3(3.6, DECK + 0.9, 0.6), 0.0, 180], [OPERATIVE, Vector3(-3.4, DECK + 0.9, 4.0), 0.5, 180], [OPERATIVE, Vector3(3.2, DECK + 0.9, -5.4), 1.2, 180], [OPERATIVE, Vector3(-1.4, DECK + 0.9, -4.6), 1.6, 180]],
		[[OPERATIVE, Vector3(-5.6, DECK + 0.9, -4.0), 0.3, 180], [OPERATIVE, Vector3(4.2, DECK + 0.9, -6.4), 0.8, 180], [SENTINEL, Vector3(5, DECK + 6, -8), 1.2, 180], [SENTINEL, Vector3(-5, DECK + 6, -8), 2.4, 180]]])
	_supply(HEALTH, Vector3(-6.6, DECK + 1.0, 10.8), "HealthC")
	_supply(HEALTH, Vector3(6.8, DECK + 1.0, -7.0), "HealthD")
	_supply("res://scenes/pickups/stamina_pickup.tscn", Vector3(-6.7, DECK + 1.0, 4.4), "StaminaA")
	for at: Vector3 in [Vector3(3.2, 0.7, 8.6), Vector3(4.0, 0.7, -3.2), Vector3(-2.6, 0.7, -5.8), Vector3(-3.4, 0.7, 6.4)]:
		_loose(CANISTER, at + Vector3.UP * DECK)


## The mast with the Crown's relay, the bridge behind it, and the bow.
func _bridge() -> void:
	# Its platform's rails are left without collision, so shots pass between the bars.
	var mast_at := Vector3(2.6, DECK, -14.2)
	_fit("ship_mast", mast_at, 0, false)
	for part: Array in [[Vector3(2.6, 9.0, 2.6), 4.4], [Vector3(5.0, 0.25, 5.0), 8.88], [Vector3(1.6, 9.0, 1.6), 13.5]]:
		var shape := level.box_shape(part[0])
		shape.position = mast_at + Vector3.UP * (part[1] as float)
		level.add(shape, hull, "MastShape")
	_fit("ship_bridge", Vector3(0, DECK, -25.6))
	var target := BreakableTarget.new()
	target.hits_health = 60.0
	target.armored = true
	target.enabled = false
	target.break_effect = &"explosion_large"
	target.break_sound = &"explosion"
	target.aim_offset = Vector3(0, 1.7, 0)
	target.position = mast_at + Vector3(0, 9.0, 1.5)
	target.set_meta(&"surface", "metal")
	level.add(target, hull, "Transmitter")
	var source := (load(KIT % "transmitter") as PackedScene).instantiate() as Node3D
	for child in source.get_children():
		source.remove_child(child)
		child.owner = null
		level.add(child, target)
	source.free()
	target.intact = target.get_node("Intact")
	target.broken = target.get_node("Broken")
	var beacon := target.get_node("Light") as OmniLight3D
	beacon.distance_fade_begin = 260.0
	beacon.distance_fade_length = 40.0
	# The signal it sends, seen from far across the water.
	var signal_beam := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 1.4
	column.bottom_radius = 0.35
	column.height = 90.0
	column.cap_top = false
	column.cap_bottom = false
	signal_beam.mesh = column
	signal_beam.material_override = load("res://resources/materials/signal_beam.tres")
	signal_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	signal_beam.position = Vector3(0, 47.5, 0)
	level.add(signal_beam, target.intact, "Signal")
	level.encounter("Ship/MastGuard", Vector3(0, DECK, -10), [[[SENTINEL, Vector3(-6, DECK + 8, -12), 1.5, 180], [SENTINEL, Vector3(7, DECK + 9, -8), 3.0, 180]]])
	for entry: Array in [["wooden_military_crate", -6.4, -11.4, 80, 2.0], ["barrel_02", -6.8, -13.4, 0, 1.0]]:
		_fit(entry[0], Vector3(entry[1], DECK, entry[2]), entry[3], true, Vector3.ZERO, PROPS, entry[4])
	_supply(HEALTH, Vector3(-3.6, DECK + 1.0, -11.8), "HealthE")
	_lamp(Vector3(-4, DECK + 4.5, -15), WARM, 3.0, 10.0)
	# The quiet end of the ship, for those who look round the bridge.
	for side: float in [-1.0, 1.0]:
		_fit("bollard", Vector3(side * 3.0, DECK, -37.4), 90)
	_fit("winch", Vector3(0, DECK, -35.6), 0)
	_lamp(Vector3(0, DECK + 3.0, -39), RED, 2.0, 9.0)
	_collectible(&"ship_1", Vector3(0, DECK + 1.2, -41), hull)
	_collectible(&"ship_2", Vector3(-4.6, DECK + 5.2 + 1.2, -9.0), hull)


## Things that lie loose on the deck. They follow it by their own weight.
func _loose(path: String, at: Vector3) -> void:
	level.scene(path, level.folder("Ship/Loose"), at, level.random.randf() * 360.0)


func _supply(path: String, at: Vector3, id: String) -> void:
	level.scene(path, hull, at, 0, 1, id)


func _collectible(id: StringName, at: Vector3, parent: Node3D) -> void:
	var made := level.scene("res://scenes/pickups/collectible.tscn", parent, at, 0, 1, String(id).to_pascal_case())
	made.set("collectible_id", id)


# --- The end of the ship ---

func _disaster() -> void:
	var smoke := _effect("smoke_column", hull, Vector3(1.2, DECK + 10.6, -21.8))
	if smoke:
		smoke.name = "FunnelSmoke"
	var disaster := level.add(Node3D.new(), hull, "Disaster") as Node3D
	hull.disaster = disaster
	for at: Vector3 in [Vector3(4.4, DECK, 5.0), Vector3(-5.6, DECK, 3.6), Vector3(2.6, DECK + 9.0, -14.2), Vector3(-3.0, DECK, -6.6), Vector3(5.2, DECK, 22.4), Vector3(-2.0, DECK + 9.1, -24.0)]:
		_effect("deck_fire", disaster, at)
	for at: Vector3 in [Vector3(2.6, DECK + 6.0, -12.8), Vector3(-6.2, DECK + 4.0, -19.6), Vector3(7.0, DECK + 5.4, 10.4)]:
		_effect("spark_burst_loop", disaster, at)
	_effect("smoke_column", disaster, Vector3(3.0, DECK, 2.0))
	for z: float in [30.0, 2.0, -26.0]:
		var foam := _effect("sinking_foam", disaster, Vector3(0, 0, z))
		foam.set("radius", 17.0)
	level.light(disaster, Vector3(0, DECK + 7.0, 2.0), Color(1.0, 0.45, 0.15), 6.0, 26.0)


func _effect(id: String, parent: Node3D, at: Vector3) -> Node3D:
	if not ResourceLoader.exists(PERSISTENT % id):
		print("no effect yet: ", id)
		return null
	return level.scene(PERSISTENT % id, parent, at)


## Where the light leads: a shaft of cyan rising from far below, clear of the wreck.
func _deep() -> void:
	level.zone("Zones/Deep", DEEP, Vector3(26, 14, 26))
	var light := level.folder("DeepLight")
	light.position = DEEP
	var beam := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 3.0
	shape.bottom_radius = 7.0
	shape.height = 58.0
	shape.cap_top = false
	shape.cap_bottom = false
	beam.mesh = shape
	beam.material_override = load("res://resources/materials/deep_beam.tres")
	beam.position.y = 2.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add(beam, light, "Beam")
	for entry: Array in [[-6.0, 8.0, 34.0], [12.0, 5.0, 26.0], [26.0, 4.0, 22.0]]:
		level.light(light, Vector3(0, entry[0], 0), CYAN, entry[1], entry[2]).distance_fade_enabled = false
	level.scene(REEF % "reef_mound_b", light, Vector3(0, -33.0, 0), 40, 3.4, "Mound")
	for i in 9:
		var angle := TAU * i / 9.0
		level.scene(REEF % "crystal_large", light, Vector3(cos(angle) * 9.0, -29.0 + level.random.randf() * 2.0, sin(angle) * 9.0), i * 50.0, level.random.randf_range(1.6, 3.0), "Crystal")
