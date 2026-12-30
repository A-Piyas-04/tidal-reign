extends RefCounted
## Builds scenes/levels/island/island.tscn. North is -Z, the sea is at 0.

const COAST := "res://scenes/environment/coast/%s.tscn"
const REEF := "res://scenes/environment/reef/%s.tscn"
const PROPS := "res://scenes/environment/props/%s.tscn"
const INDUSTRIAL := "res://scenes/environment/industrial/%s.tscn"
const FOLDER := "res://assets/levels/island"
const RAZORFIN := "res://scenes/enemies/razorfin.tscn"
const OPERATIVE := "res://scenes/enemies/operative.tscn"

const WAKE := Vector2(-46, 118)
const LIFEBOAT := Vector2(-27, 94)
const HEADLAND := Vector2(20, 60)
const STACK_A := Vector2(62, -60)
const STACK_B := Vector2(-40, -100)
const STACK_C := Vector2(-110, -40)
const SHRINE := Vector2(-62, -150)
const ARENA := Vector2(-28, -160)

var level: LevelBuilder
var ground: HeightField
## Where the cave meets the slopes at either end.
var mouth: float
var way_out: float
var rock := load("res://resources/materials/terrain_coast.tres") as Material
var cave_rock := load("res://resources/materials/cliff_rock.tres") as Material


func build() -> void:
	var root := LevelRoot.new()
	root.name = "Island"
	level = LevelBuilder.new(root)
	_sculpt()
	print("ground triangles ", ground.build(level, level.folder("Ground"), rock, FOLDER + "/ground"))
	_sky_and_sea()
	_cave()
	_beach()
	_climb()
	_open_water()
	_reef()
	_outpost()
	_plants()
	_edges()
	var start := ground.on_ground(WAKE.x, WAKE.y, 0.1)
	level.standard(&"island", start, _yaw(WAKE, LIFEBOAT))
	level.verify()
	level.save("res://scenes/levels/island/island.tscn")
	root.free()


static func _yaw(from: Vector2, to: Vector2) -> float:
	return rad_to_deg(atan2(from.x - to.x, from.y - to.y))


# --- Ground ---

func _sculpt() -> void:
	ground = HeightField.new(Rect2(-210, -240, 420, 430), -24.0)
	var noise := ground.noise
	ground.sculpt(func(place: Vector2, _height: float) -> float:
		return -23.0 + noise.get_noise_2dv(place * 0.7) * 9.0)
	# The island: a high wooded mass behind the beach, falling into the sea.
	ground.hill(Vector2(95, 118), 78, 21, 26, 0.5, Vector2(1.0, 0.72), 0.15)
	ground.hill(Vector2(28, 150), 34, 16, 26, 0.5)
	ground.hill(Vector2(120, 70), 34, 26, 24, 0.5)
	# The beach faces west and curls round to the south.
	ground.sculpt(func(place: Vector2, height: float) -> float:
		var shore := -52.0 + 16.0 * pow((place.y - 104.0) / 36.0, 2.0) + noise.get_noise_2dv(place * 1.5) * 5.0
		var inland := place.x - shore
		var slope := inland * 0.085 if inland > 0.0 else inland * 0.16
		slope = minf(slope, 3.4) + noise.get_noise_2dv(place * 3.0) * 0.5
		var along := 1.0 - smoothstep(34.0, 52.0, absf(place.y - 106.0))
		var across := 1.0 - smoothstep(2.0, 20.0, place.x)
		return lerpf(height, maxf(slope, height if inland < -40.0 else -30.0), along * across),
		Rect2(-150, 50, 190, 112))
	# Headland and its lower shoulders.
	ground.hill(HEADLAND, 10, 14, 17, 0.45)
	ground.hill(Vector2(-6, 73), 9, 6, 13, 0.4)
	# Shelf that carries the shore path over the tide pools.
	ground.hill(Vector2(-22, 76), 6, 2.3, 7, 0.25, Vector2(1.0, 2.6))
	ground.path([Vector3(-24, 1.6, 93), Vector3(-24, 2.0, 84), Vector3(-23, 2.4, 70), Vector3(-18, 3.2, 64), Vector3(-4, 7.2, 63), Vector3(8, 11.4, 64), Vector3(20, 14, 60)], 2.8, 4.0, true)
	# Tide pools: gaps to jump, open to the sea at their west end.
	_gap(Vector2(-24, 87), 1.0)
	_gap(Vector2(-24, 80), 1.5)
	_gap(Vector2(-24, 72.5), 2.0)
	ground.hill(HEADLAND + Vector2(1, -1), 8, 14, 6, 0.05)
	# The long run down to the sea.
	ground.path([Vector3(22, 14, 53), Vector3(25, 11.5, 44), Vector3(34, -2.4, 6)], 4.5, 5.0, true)
	# Sea stacks: rock mounds that carry shelves.
	ground.hill(STACK_A, 7.5, 0.9, 9, 0.12)
	ground.hill(STACK_B, 7.0, 2.8, 4.5, 0.12)
	ground.path([Vector3(-40, 2.8, -104), Vector3(-41, 2.4, -108), Vector3(-44, -3.0, -120)], 2.0, 4.0)
	ground.hill(STACK_C, 17, 9, 8, 0.45)
	ground.basin(STACK_C, 8.5, -9.0, 4.0)
	ground.path([Vector3(-110, -9.0, -40), Vector3(-96, -9.5, -48), Vector3(-80, -12.0, -57)], 2.7, 2.2)
	ground.hill(STACK_C + Vector2(-5, 4), 3.2, 0.7, 2.6, 0.05)
	# The reef bowl, with mounds that break up the view.
	ground.basin(Vector2(-78, -152), 44, -20, 26)
	ground.basin(ARENA, 17, -19, 8)
	for mound: Array in [[-104, -132, 9, -11], [-92, -166, 10, -10], [-60, -184, 12, -9], [-46, -128, 8, -12], [-118, -160, 11, -8]]:
		ground.hill(Vector2(mound[0], mound[1]), mound[2], mound[3], 9, 0.5)
	# The wall between reef and lagoon, wrapped right round the lagoon.
	ground.hill(Vector2(18, -158), 9, 24, 12, 0.6, Vector2(1.0, 5.0))
	ground.hill(Vector2(78, -224), 10, 23, 12, 0.6, Vector2(6.0, 1.0))
	ground.hill(Vector2(147, -158), 13, 28, 13, 0.6, Vector2(1.0, 5.0))
	ground.hill(Vector2(84, -98), 7, 21, 11, 0.6, Vector2(8.0, 1.0))
	ground.basin(Vector2(60, -158), 24, -7.5, 12)
	ground.basin(Vector2(62, -182), 16, -7.0, 10)
	# The outpost stands on levelled ground beside the lagoon.
	ground.sculpt(func(place: Vector2, height: float) -> float:
		var offset := Vector2(maxf(absf(place.x - 104.0) - 19.0, 0.0), maxf(absf(place.y + 158.0) - 27.0, 0.0))
		return lerpf(height, 1.6, 1.0 - smoothstep(0.0, 6.0, offset.length())))
	# The channel the outpost guards, straight through to the sea gate.
	ground.path([Vector3(74, -6.5, -158), Vector3(140, -6.5, -158)], 3.2, 0.9)
	mouth = -14.0
	while ground.height_at(Vector2(mouth, -160)) < -14.5:
		mouth += 0.5
	way_out = 60.0
	while ground.height_at(Vector2(way_out, -152)) < -4.0:
		way_out -= 0.5
	ground.tunnel(Vector3(mouth - 6, -16.6, -160), Vector3(mouth + 7, -16.6, -160), 4.0)
	ground.tunnel(Vector3(way_out - 7, -7, -152), Vector3(way_out + 7, -5.6, -152), 4.0)


## A steep-sided cut across the shore path, running west into the sea.
func _gap(center: Vector2, half_width: float) -> void:
	ground.sculpt(func(place: Vector2, height: float) -> float:
		var run := center.x - place.x
		# The landward end slopes back up, so nobody is stuck.
		var bottom := lerpf(-1.3, 2.0, smoothstep(-3.5, -9.0, run))
		var blend := 1.0 - smoothstep(half_width, half_width + 1.0, absf(place.y - center.y))
		return minf(height, lerpf(height, bottom, blend)),
		Rect2(center.x - 24, center.y - 5, 33, 10))


# --- Setting ---

func _sky_and_sea() -> void:
	var light := level.scene("res://scenes/environment/lighting/sunrise_clearing.tscn", level.root, Vector3.ZERO, 0.0, 1.0, "Lighting") as LevelLighting
	light.sun_heading = 152.0
	light.sun_elevation = 15.0
	var lagoon := WaterRegion.new()
	lagoon.size = Vector2(104, 112)
	lagoon.depth = 26.0
	lagoon.position = Vector3(82, 0, -160)
	lagoon.endless = true
	lagoon.sea_state = load("res://resources/environments/sea/calm.tres")
	var sea := WaterRegion.new()
	sea.size = Vector2(1600, 1600)
	sea.depth = 60.0
	sea.sea_state = load("res://resources/environments/sea/swell.tres")
	sea.underwater_look = load("res://resources/environments/underwater/reef.tres")
	sea.material = load("res://resources/materials/water_surface.tres")
	level.add(sea, level.root, "Water")
	lagoon.free()


func _cave() -> void:
	var cave := level.folder("Cave")
	level.scene(REEF % "cave_tunnel", cave, Vector3(mouth - 1.5, -16.6, -160), 90, 1.0, "Mouth")
	level.scene(REEF % "cave_tunnel", cave, Vector3(way_out + 1.0, -5.9, -152), -90, 1.0, "WayOut")
	print("cave mouth x %.1f, way out x %.1f" % [mouth, way_out])
	var wall := level.cave(cave, [
		[Vector3(mouth - 2.0, -16.6, -160), 3.9], [Vector3(mouth + 3.0, -16.6, -160), 3.5], [Vector3(6, -16.0, -161), 3.4],
		[Vector3(15, -14.8, -166), 3.7], [Vector3(20, -13.4, -164), 4.6], [Vector3(23, -12.2, -157), 3.6],
		[Vector3(30, -9.6, -153), 3.4], [Vector3(way_out - 3.0, -7.0, -152), 3.6], [Vector3(way_out + 2.0, -5.6, -152), 4.0]],
		cave_rock, FOLDER + "/cave.res")
	var glow := load("res://resources/materials/rune_glow.tres") as Material
	for spot: Array in [[Vector3(-3, -15.5, -160.5), 1.0], [Vector3(9, -15.4, -162), 0.8], [Vector3(18.5, -13.0, -165), 1.4], [Vector3(26, -10.6, -155), 0.9], [Vector3(36, -7.4, -152), 1.0]]:
		level.light(cave, spot[0], Color(0.25, 0.95, 0.85), 2.2 * spot[1], 9.0)
	# Glowing growths in clusters on the walls.
	var places: Array[Transform3D] = []
	for cluster in 34:
		var center := wall[level.random.randi() % wall.size()]
		for i in 9:
			var near := wall[level.random.randi() % wall.size()]
			for attempt in 60:
				if near.distance_to(center) < 1.6:
					break
				near = wall[level.random.randi() % wall.size()]
			if near.distance_to(center) >= 1.6:
				continue
			var size := level.random.randf_range(0.03, 0.1)
			var jitter := Vector3(level.random.randf_range(-0.4, 0.4), level.random.randf_range(-0.2, 0.2), level.random.randf_range(-0.4, 0.4))
			places.append(Transform3D(Basis().scaled(Vector3.ONE * size), near + jitter))
	var blob := SphereMesh.new()
	blob.radius = 1.0
	blob.height = 2.0
	blob.radial_segments = 10
	blob.rings = 5
	level.scatter(cave, blob, load("res://resources/materials/algae_glow.tres"), places, "Algae", 60.0)


func _beach() -> void:
	var beach := level.folder("Beach")
	var boat := ground.on_ground(LIFEBOAT.x - 3, LIFEBOAT.y + 1)
	_wreck_boat(beach, boat)
	for entry: Array in [
		["wooden_crate_02", -30, 96, 40, 1.4], ["wooden_crate_01", -33, 93, -20, 1.6], ["barrel_03", -25, 95, 10, 1.0],
		["lifebuoy", -28, 94.5, 60, 1.0], ["life_jacket", -31, 97, 100, 1.0], ["wooden_barrels_01", -38, 106, 70, 1.0],
		["wooden_crate_02", -43, 112, 100, 1.4], ["plastic_crate_02", -40, 113.5, 15, 1.3], ["barrel_01", -47, 108, 30, 1.0]]:
		var tilt := Vector3(level.random.randf_range(-0.25, 0.25), 0, level.random.randf_range(-0.25, 0.25))
		level.scene(PROPS % entry[0], beach, ground.on_ground(entry[1], entry[2], -0.08), entry[3], entry[4], "", tilt)
	for entry: Array in [["dead_tree_trunk_02", -39, 121, 30, 1.5], ["dead_tree_trunk", -34, 111, 100, 1.6], ["dead_quiver_trunk", -44, 101, 0, 1.4], ["dead_tree_trunk_02", -22, 104, 80, 1.3]]:
		level.scene(COAST % entry[0], beach, ground.on_ground(entry[1], entry[2], -0.12), entry[3], entry[4])
	# Low rocks where the sand meets the water, and at the foot of the cliffs.
	for entry: Array in [["coast_land_rocks_02", -50, 88, 20, 1.0], ["coast_rocks_05", -44, 92, 60, 1.2], ["coast_land_rocks_03", -46, 135, 10, 1.1], ["coast_rocks_03", -58, 142, 40, 1.0], ["coast_rocks_05", -37, 128, 160, 1.4],
			["sand_rocks_small_01", -40, 100, 0, 1.0], ["sand_rocks_small_01", -30, 116, 90, 1.0], ["rock_moss_set_01_a", -8, 100, 30, 1.8], ["rock_moss_set_01_b", -5, 108, 80, 1.7], ["rock_moss_set_01_d", -4, 118, 200, 2.0], ["boulder_01", -10, 122, 10, 1.6]]:
		level.scene(COAST % entry[0], beach, ground.on_ground(entry[1], entry[2], -0.25), entry[3], entry[4])
	for entry: Array in [["namaqualand_cliff_02", 5, 96, -84, 1.25], ["coastal_cliff_02", 7, 116, -90, 1.0], ["namaqualand_cliff_02", 0, 138, -60, 1.3], ["namaqualand_cliff_01", -14, 146, -30, 1.6]]:
		level.scene(COAST % entry[0], beach, ground.on_ground(entry[1], entry[2], -2.0), entry[3], entry[4])
	level.zone("Zones/Lifeboat", ground.on_ground(LIFEBOAT.x, LIFEBOAT.y, 1.5), Vector3(14, 6, 12), 35)
	level.checkpoint(&"beach", 0, ground.on_ground(WAKE.x, WAKE.y, 0.1), _yaw(WAKE, LIFEBOAT))
	_collectible(&"island_1", ground.on_ground(-26, 134, 1.0))


## The lifeboat lies on its side, half buried.
func _wreck_boat(parent: Node3D, at: Vector3) -> void:
	if ResourceLoader.exists(INDUSTRIAL % "lifeboat"):
		level.scene(INDUSTRIAL % "lifeboat", parent, at + Vector3(0, 0.5, 0), 25, 1.0, "Lifeboat", Vector3(0, 0, 1.0))


func _climb() -> void:
	var climb := level.folder("Climb")
	for entry: Array in [["rock_moss_set_01_a", -30, 84, 0, 1.2], ["rock_moss_set_01_d", -18, 84, 70, 1.4], ["rock_moss_set_01_b", -18, 76, 140, 1.4], ["rock_moss_set_01_e", -29, 76, 20, 1.2], ["rock_moss_set_01_c", -27, 65, 0, 1.4], ["rock_moss_set_01_f", -13, 68, 50, 1.5], ["rock_moss_set_01_a", -3, 58, 100, 1.4], ["rock_moss_set_01_d", 8, 69, 10, 1.3], ["rock_moss_set_01_b", 27, 66, 60, 1.3], ["rock_moss_set_01_e", 12, 55, 40, 1.0]]:
		level.scene(COAST % entry[0], climb, ground.on_ground(entry[1], entry[2], -0.45), entry[3], entry[4])
	# The wrecked radio mast on the headland.
	var props := level.folder("Props")
	var spot := ground.on_ground(17.5, 57)
	var radio := Interactable.new()
	radio.prompt = "Answer the radio"
	radio.enabled = false
	radio.position = spot
	radio.rotation.y = deg_to_rad(140)
	level.add(radio, props, "Radio")
	level.scene(PROPS % "old_military_crate", radio, Vector3(0, 0, 0), 0, 1.0, "Crate")
	level.scene(INDUSTRIAL % "radio_set", radio, Vector3(0, 0.34, 0), 0, 1.0, "Set")
	var lamp := level.light(radio, Vector3(0, 1.0, 0), Color(0.3, 0.95, 1.0), 1.6, 5.0)
	lamp.name = "Glow"
	level.scene(PROPS % "portable_generator", props, ground.on_ground(15.5, 58.5), 30, 1.2)
	level.scene(PROPS % "propane_tank", props, ground.on_ground(14.8, 57), 0)
	if ResourceLoader.exists(INDUSTRIAL % "light_mast"):
		level.scene(INDUSTRIAL % "light_mast", props, ground.on_ground(13.5, 60, -0.2), 20, 1.0, "Mast", Vector3(0.12, 0, 0.08))
	level.zone("Zones/Headland", ground.on_ground(HEADLAND.x, HEADLAND.y, 2), Vector3(14, 6, 14))
	level.checkpoint(&"headland", 1, ground.on_ground(HEADLAND.x, HEADLAND.y + 1, 0.1), _yaw(HEADLAND, Vector2(30, 20)))
	level.checkpoint(&"shore", 2, ground.on_ground(23, 50, 0.1), _yaw(Vector2(23, 50), Vector2(34, 6)))


func _open_water() -> void:
	var stacks := level.folder("Stacks")
	# Tall rock around the shelves; the beacons stay visible from the headland.
	for entry: Array in [["sea_stack_a", 75, -67, 20, 1.0], ["sea_stack_b", 68, -76, 120, 0.95], ["sea_stack_c", 82, -52, 60, 0.8],
			["sea_stack_b", -55, -99, 0, 1.0], ["sea_stack_a", -30, -112, 80, 0.85], ["sea_stack_c", -58, -112, 30, 0.8],
			["sea_stack_a", -131, -34, 10, 1.1], ["sea_stack_c", -118, -66, 45, 1.0], ["sea_stack_b", -122, -14, 200, 1.05],
			["sea_stack_a", 122, -28, 0, 1.2], ["sea_stack_b", 138, 6, 70, 1.3], ["sea_stack_c", -150, 20, 10, 1.3], ["sea_stack_a", -162, 48, 150, 1.4],
			["sea_stack_b", -8, 34, 40, 0.7]]:
		level.scene(REEF % entry[0], stacks, Vector3(entry[1], 0, entry[2]), entry[3], entry[4])
	# The arch closes the notch in the grotto's ring above water.
	level.scene(REEF % "sea_arch", stacks, Vector3(-95, -2.5, -48.5), 60, 0.8, "GrottoArch")
	for entry: Array in [["namaqualand_cliff_01", Vector3(-95.5, -3.6, -47.8), 60, 1.6]]:
		level.scene(COAST % entry[0], stacks, entry[1], entry[2], entry[3], "GrottoLintel")
	var run := GateCourse.new()
	level.add(run, level.folder("Sea"), "BuoyRun")
	var gates: Array[Vector2] = [Vector2(33, -14), Vector2(12, -30), Vector2(-10, -46), Vector2(2, -70), Vector2(28, -78), Vector2(49, -66)]
	for i in gates.size():
		var before := gates[i - 1] if i > 0 else Vector2(34, 6)
		var after := gates[i + 1] if i + 1 < gates.size() else STACK_A
		_buoy_gate(run, gates[i], rad_to_deg(atan2(before.x - after.x, before.y - after.y)), 14.0, "Gate%d" % (i + 1))
	_beacon("A", ground.on_ground(STACK_A.x + 1, STACK_A.y - 1), 90)
	_beacon("B", ground.on_ground(STACK_B.x - 1, STACK_B.y), 0)
	_beacon("C", ground.on_ground(STACK_C.x - 5, STACK_C.y + 4), -60)
	level.checkpoint(&"stack_a", 3, ground.on_ground(STACK_A.x - 4, STACK_A.y - 2, 0.1), _yaw(STACK_A, STACK_B))
	level.checkpoint(&"stack_b", 4, ground.on_ground(STACK_B.x + 1, STACK_B.y + 3, 0.1), _yaw(STACK_B, STACK_C))
	level.checkpoint(&"stack_c", 5, ground.on_ground(STACK_C.x - 3.5, STACK_C.y + 3.2, 0.1), _yaw(STACK_C, SHRINE))
	_collectible(&"island_2", Vector3(-30, 1.6, 22))
	level.scene(COAST % "coast_rocks_05", stacks, Vector3(-30, -0.5, 22), 30, 1.5)


func _buoy_gate(parent: Node3D, at: Vector2, yaw: float, wide: float, gate_name: String) -> void:
	var gate := MissionZone.new()
	gate.position = Vector3(at.x, 1.0, at.y)
	gate.rotation.y = deg_to_rad(yaw)
	level.add(gate, parent, gate_name)
	level.add(level.box_shape(Vector3(wide, 12, 3)), gate, "Shape")
	var glow := level.add(Node3D.new(), gate, "Active") as Node3D
	for side: float in [-0.5, 0.5]:
		var buoy := FloatingProp.new()
		buoy.position = Vector3(side * wide, -1.0, 0)
		buoy.lift = -0.7
		level.add(buoy, gate, "Buoy")
		level.scene(PROPS % "ocean_buoy", buoy, Vector3.ZERO, level.random.randf() * 360.0, 1.7)
		var beam := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.16
		shape.bottom_radius = 0.16
		shape.height = 16.0
		shape.cap_top = false
		shape.cap_bottom = false
		beam.mesh = shape
		beam.material_override = load("res://resources/materials/marker_beam.tres")
		beam.position = Vector3(side * wide, 10.0, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add(beam, glow, "Beam")
		var lamp := level.light(glow, Vector3(side * wide, 3.0, 0), Color(0.3, 0.95, 1.0), 4.0, 10.0)
		lamp.distance_fade_enabled = false


func _beacon(id: String, at: Vector3, yaw: float) -> void:
	var beacon := Beacon.new()
	beacon.prompt = "Shut down the beacon"
	beacon.enabled = false
	beacon.reach = 3.2
	beacon.position = at
	beacon.rotation.y = deg_to_rad(yaw)
	level.add(beacon, level.folder("Beacons"), id)
	var model := level.scene(INDUSTRIAL % "resonance_beacon", beacon, Vector3.ZERO, 0, 1.0, "Model")
	beacon.model = model
	beacon.spinner = model.get_node("Spinner")
	var glow := level.add(Node3D.new(), beacon, "Glow") as Node3D
	var beam := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.5
	shape.bottom_radius = 0.22
	shape.height = 70.0
	shape.cap_top = false
	shape.cap_bottom = false
	beam.mesh = shape
	beam.material_override = load("res://resources/materials/beacon_beam.tres")
	beam.position.y = 37.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add(beam, glow, "Beam")
	var lamp := level.light(beacon, Vector3(0, 2.6, 0), Color(1.0, 0.42, 0.16), 6.0, 14.0)
	lamp.distance_fade_enabled = false
	beacon.light = lamp
	beacon.glow = glow


func _reef() -> void:
	var reef := level.folder("Reef")
	var stone := level.folder("Reef/Stones")
	# The way in, seen from the grotto side: an old arch on the sill.
	level.scene(REEF % "ruin_arch", stone, ground.on_ground(-97, -108, -0.4), 10, 1.2)
	level.scene(REEF % "ruin_column_broken_a", stone, ground.on_ground(-106, -112, -0.3), 0, 1.1)
	level.scene(REEF % "ruin_column_fallen", stone, ground.on_ground(-89, -112, -0.2), 60, 1.1)
	level.zone("Zones/ReefEntrance", ground.on_ground(-96, -112, 6), Vector3(40, 18, 10))
	_shipwreck(reef, Vector3(-88, ground.height_at(Vector2(-88, -138)) + 0.6, -138), 60)
	level.zone("Zones/WreckExit", Vector3(-78, -14, -145), Vector3(16, 14, 5), 60)
	# The shrine ring.
	var shrine_at := ground.on_ground(SHRINE.x, SHRINE.y)
	var shrine := AbilityShrine.new()
	shrine.prompt = "Touch the shrine"
	shrine.enabled = false
	shrine.ability = &"hydro_shot"
	shrine.reach = 4.5
	shrine.position = shrine_at + Vector3(0, 1.6, 0)
	level.add(shrine, reef, "Shrine")
	level.scene(REEF % "resonance_shrine_base", shrine, Vector3(0, -1.6, 0), 20, 1.0, "Base")
	var core := level.add(Node3D.new(), shrine, "Core") as Node3D
	core.position.y = 0.9
	level.scene(REEF % "crystal_medium", core, Vector3(0, -0.4, 0), 0, 1.1)
	level.light(core, Vector3(0, 0.4, 0), Color(0.35, 0.95, 1.0), 5.0, 14.0)
	shrine.glow = core
	for i in 9:
		var angle := TAU * i / 9.0 + 0.2
		var place := SHRINE + Vector2.from_angle(angle) * 10.5
		var kind: String = ["ruin_column", "ruin_column_broken_a", "ruin_column", "ruin_column_broken_b", "ruin_arch_broken"][i % 5]
		level.scene(REEF % kind, stone, ground.on_ground(place.x, place.y, -0.4), -rad_to_deg(angle) + 90.0, 0.9)
	level.checkpoint(&"reef", 6, shrine_at + Vector3(-6, 3.0, 5), _yaw(SHRINE + Vector2(-6, 5), SHRINE))
	# Three crystals at different depths around it.
	for entry: Array in [["One", Vector3(-77, -8, -160)], ["Two", Vector3(-50, -13, -140)], ["Three", Vector3(-66, -18.2, -133)]]:
		_crystal(entry[0], entry[1])
	level.encounter("Reef/Razorfins", Vector3(ARENA.x, -13, ARENA.y), [
		[[RAZORFIN, Vector3(-22, -12, -172), 0.0, 120.0], [RAZORFIN, Vector3(-16, -14, -152), 0.4, 60.0]],
		[[RAZORFIN, Vector3(-28, -9, -176), 0.0, 160.0], [RAZORFIN, Vector3(-14, -12, -164), 0.5, 90.0], [RAZORFIN, Vector3(-34, -14, -143), 1.0, 20.0]]],
		&"mus_combat", &"mus_underwater")
	level.checkpoint(&"reef_fight", 7, Vector3(-46, -14, -154), _yaw(Vector2(-46, -154), ARENA))
	var gate := Gate.new()
	gate.open_offset = Vector3(0, -8.5, 0)
	gate.seconds = 3.5
	gate.shake = 0.5
	gate.position = Vector3(mouth - 1.0, -16.6, -160)
	gate.rotation.y = PI * 0.5
	level.add(gate, reef, "CaveGate")
	level.scene(REEF % "ruin_wall", gate, Vector3(0, -4.4, 0), 0, 1.5, "Lower")
	level.scene(REEF % "ruin_wall", gate, Vector3(0.6, 0.4, 0.3), 180, 1.4, "Upper")
	level.add(level.box_shape(Vector3(10, 10, 1.2)), gate, "Shape")
	level.scene("res://scenes/pickups/health_pickup.tscn", reef, Vector3(-52, -15, -160), 0, 1, "HealthA")
	level.scene("res://scenes/pickups/health_pickup.tscn", reef, Vector3(20, -13, -164), 0, 1, "HealthB")
	level.scene("res://scenes/pickups/stamina_pickup.tscn", reef, Vector3(-84, -14, -140), 0, 1, "StaminaA")
	_collectible(&"island_3", ground.on_ground(-112, -176, 1.6))


func _crystal(id: String, at: Vector3) -> void:
	var crystal := BreakableTarget.new()
	crystal.position = at
	crystal.aim_offset = Vector3(0, 0.8, 0)
	level.add(crystal, level.folder("Reef/Crystals"), id)
	var intact := level.add(Node3D.new(), crystal, "Intact") as Node3D
	level.scene(REEF % "crystal_large", intact, Vector3.ZERO, level.random.randf() * 360.0, 1.3)
	level.light(intact, Vector3(0, 1.0, 0), Color(0.4, 0.95, 1.0), 3.5, 9.0)
	crystal.intact = intact
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.1
	shape.shape = ball
	shape.position.y = 0.8
	level.add(shape, crystal, "Shape")
	# A pillar of reef holds it at its depth.
	var bed := ground.height_at(Vector2(at.x, at.z))
	var gap := at.y - bed
	if gap > 1.0:
		var piece := level.scene(REEF % "reef_mound_b", crystal.get_parent().get_parent(), Vector3(at.x, bed - 0.5, at.z), level.random.randf() * 360.0, 1.0, "Pedestal" + id)
		piece.scale = Vector3(0.7, (gap + 0.7) / 4.9, 0.8)


## An old wooden ship broken in two, with room to swim between and through the halves.
func _shipwreck(parent: Node3D, at: Vector3, yaw: float) -> void:
	var source := (load(PROPS % "ship_pinnace") as PackedScene).instantiate()
	var view := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var wreck := level.add(Node3D.new(), parent, "Wreck") as Node3D
	wreck.position = at
	wreck.rotation.y = deg_to_rad(yaw)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.35
	for half: int in [-1, 1]:
		var mesh := ArrayMesh.new()
		for s in view.mesh.get_surface_count():
			var arrays := view.mesh.surface_get_arrays(s)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for t in range(0, old.size(), 3):
				var middle := (vertices[old[t]] + vertices[old[t + 1]] + vertices[old[t + 2]]) / 3.0
				var cut := 1.5 * half + noise.get_noise_3dv(middle) * 3.0
				# The masts and the top of the stern rotted away long ago.
				if (middle.z - cut) * half > 0.0 and middle.y < 9.6 + noise.get_noise_3dv(middle * 2.0) * 2.0:
					kept.append_array([old[t], old[t + 1], old[t + 2]])
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, view.get_active_material(s))
		level.save_resource(mesh, "%s/wreck_%s.res" % [FOLDER, "bow" if half > 0 else "stern"])
		var body := StaticBody3D.new()
		body.set_meta(&"surface", "wood")
		body.position = Vector3(1.5 * half, -1.8, 5.0 * half)
		body.rotation = Vector3(0.10 * half, 0.22 * half, 0.42 if half > 0 else -0.3)
		level.add(body, wreck, "Bow" if half > 0 else "Stern")
		var part := MeshInstance3D.new()
		part.mesh = mesh
		level.add(part, body, "Mesh")
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		var collision := CollisionShape3D.new()
		collision.shape = level.save_resource(shape, "%s/wreck_%s_shape.res" % [FOLDER, "bow" if half > 0 else "stern"])
		level.add(collision, body, "Collision")
	source.free()


# --- Outpost ---

func _outpost() -> void:
	level.zone("Zones/Lagoon", Vector3(45, -4, -151), Vector3(8, 12, 12))
	level.checkpoint(&"lagoon", 8, Vector3(50, -1.0, -151), _yaw(Vector2(50, -151), Vector2(80, -150)))
	_build_outpost()


const YARD := 1.62


func _build_outpost() -> void:
	var post := level.folder("Outpost")
	_pier(post)
	_sea_gate(post)
	# Decks over the channel.
	for x: float in [93.0, 111.0]:
		for i in 3:
			level.scene(INDUSTRIAL % "steel_deck_4x4", post, Vector3(x, YARD + 0.06, -154.0 - i * 4.0), 0, 1.0, "Bridge")
		for side: float in [-1.95, 1.95]:
			for i in 3:
				level.scene(INDUSTRIAL % "railing_4m", post, Vector3(x + side, YARD + 0.06, -154.0 - i * 4.0), 90, 1.0, "Rail")
	# Railings beside the water, broken by gaps to climb out through.
	for x: float in [87.5, 99.0, 103.0, 117.0]:
		level.scene(INDUSTRIAL % "railing_4m", post, Vector3(x, YARD, -153.2), 0, 1.0, "Rail")
	for x: float in [87.5, 99.0, 117.0]:
		level.scene(INDUSTRIAL % "railing_4m", post, Vector3(x, YARD, -162.8), 0, 1.0, "Rail")
	# Containers: walls of cover, two high at the back.
	for entry: Array in [
		["container_a", 91, -139, 0, 0], ["container_b", 98, -137, 90, 0], ["container_c", 91.4, -136, 4, 0], ["container_a", 91.2, -137.6, 2, 1],
		["container_c", 106, -142, 25, 0], ["container_b", 117, -137, 90, 0], ["container_a", 117.2, -138, 88, 1], ["container_a", 113, -134, 0, 0],
		["container_b", 90, -170, 90, 0], ["container_a", 90, -177, 92, 0], ["container_c", 90.2, -172.5, 90, 1],
		["container_c", 100, -168, 0, 0], ["container_a", 104, -179, 0, 0], ["container_b", 104.3, -181.6, 3, 0], ["container_c", 104, -180.4, 1, 1],
		["container_b", 119, -176, 90, 0]]:
		level.scene(INDUSTRIAL % entry[0], post, Vector3(entry[1], YARD - 0.03 + entry[4] * 2.6, entry[2]), entry[3])
	var office := level.scene(INDUSTRIAL % "container_open", post, Vector3(113.5, YARD - 0.03, -180.5), -110, 1.0, "Office")
	var inside := office.transform
	level.scene(PROPS % "metal_office_desk", post, inside * Vector3(-1.6, 0.14, 0), rad_to_deg(office.rotation.y) + 90.0, 1.0, "Desk")
	var card := Interactable.new()
	card.prompt = "Take the keycard"
	card.enabled = false
	card.reach = 3.0
	card.position = inside * Vector3(-1.5, 0.97, 0.3)
	level.add(card, post, "Keycard")
	level.scene(INDUSTRIAL % "keycard", card, Vector3.ZERO, 30, 1.6, "Card")
	level.light(card, Vector3(0, 0.35, 0), Color(0.3, 0.95, 1.0), 1.4, 2.4)
	card.taken = card
	# A gantry over the north yard, reached by stairs.
	for i in 3:
		level.scene(INDUSTRIAL % "gantry_leg", post, Vector3(96.0 + i * 8.0, YARD, -173.5), 90, 1.0)
	for i in 5:
		level.scene(INDUSTRIAL % "steel_deck_4x4", post, Vector3(96.0 + i * 4.0, YARD + 4.0, -173.5), 0, 1.0, "Gantry")
		level.scene(INDUSTRIAL % "railing_4m", post, Vector3(96.0 + i * 4.0, YARD + 4.0, -171.6), 0, 1.0, "Rail")
	level.scene(PROPS % "overhead_crane", post, Vector3(105, YARD + 4.0, -147), 90, 1.0, "Crane").position.y = YARD
	# Small cover and clutter.
	for entry: Array in [["wooden_military_crate", 96, -146, 20, 1.6], ["wooden_military_crate", 96.3, -147.4, 80, 1.6], ["old_military_crate", 102, -149, 40, 1.4], ["barrel_01", 100, -141, 0, 1.1], ["barrel_02", 100.8, -140.6, 0, 1.1], ["barrel_03", 112, -148, 0, 1.1],
			["utility_box_01", 88, -148, 90, 1.2], ["portable_generator", 88.4, -145, 60, 1.3], ["metal_tool_chest", 114, -141, 0, 1.2], ["wooden_crate_01", 109, -168, 30, 1.6], ["wooden_crate_02", 110, -167, 70, 1.6], ["barrel_01", 97, -176, 0, 1.1], ["barrel_01", 97.8, -176.6, 0, 1.1],
			["plastic_crate_02", 114, -170, 10, 1.4], ["plastic_crate_02", 114.1, -170, 40, 1.4], ["steel_frame_shelves_01", 87, -184, 0, 0.18], ["power_box_01", 119, -149, 0, 1.2]]:
		level.scene(PROPS % entry[0], post, Vector3(entry[1], YARD, entry[2]), entry[3], entry[4])
	# Waist-high steel cover that marines and hero both use.
	for entry: Array in [[101, -145, 0], [109, -148, 90], [106, -166, 0], [97, -171, 90], [112, -175, 20]]:
		level.scene(PROPS % "wooden_military_crate", post, Vector3(entry[0], YARD, entry[1]), entry[2], 2.0)
	for at: Vector3 in [Vector3(103, YARD + 0.56, -139), Vector3(115.5, YARD + 0.56, -145), Vector3(103, YARD + 0.56, -170), Vector3(94, YARD + 0.56, -167), Vector3(108, YARD + 0.56, -177)]:
		level.scene("res://scenes/gadgets/canister.tscn", post, at)
	for entry: Array in [[86.5, -150, 90], [122, -145, -90], [88, -165, 90], [121, -169, -90]]:
		level.scene(INDUSTRIAL % "light_mast", post, Vector3(entry[0], YARD, entry[1]), entry[2])
	level.scene(PROPS % "flood_lights", post, Vector3(108, YARD, -133), 180, 1.0)
	level.zone("Zones/Pier", Vector3(72, 3, -146), Vector3(8, 6, 6))
	level.checkpoint(&"pier", 9, Vector3(80, YARD + 0.15, -146), -90)
	level.checkpoint(&"yard", 10, Vector3(106, YARD + 0.05, -150.5), _yaw(Vector2(106, -150), Vector2(113, -180)))
	level.encounter("Outpost/Patrol", Vector3(97, YARD, -145), [
		[[OPERATIVE, Vector3(94, YARD, -143.5), 0.0, 90.0], [OPERATIVE, Vector3(99, YARD, -150), 0.5, 90.0]],
		[[OPERATIVE, Vector3(104, YARD, -137.5), 0.3, 60.0]]], &"mus_combat", &"mus_explore")
	level.encounter("Outpost/Yard", Vector3(107, YARD, -168), [
		[[OPERATIVE, Vector3(109, YARD, -145), 0.0, 90.0], [OPERATIVE, Vector3(114, YARD, -150), 0.4, 90.0], [OPERATIVE, Vector3(103, YARD + 4.05, -173.5), 0.8, 180.0]],
		[[OPERATIVE, Vector3(107, YARD, -164), 0.0, 180.0], [OPERATIVE, Vector3(96, YARD, -165.5), 0.5, 180.0], [OPERATIVE, Vector3(116, YARD, -166), 1.0, 180.0]],
		[[OPERATIVE, Vector3(109, YARD, -172), 0.0, 180.0], [OPERATIVE, Vector3(100, YARD, -176), 0.6, 180.0]]], &"mus_combat", &"mus_explore")
	for entry: Array in [["HealthPier", 84, -143], ["HealthYard", 112, -138], ["HealthNorth", 94, -180], ["HealthGate", 120, -152]]:
		level.scene("res://scenes/pickups/health_pickup.tscn", level.folder("Pickups"), Vector3(entry[1], YARD + 1.0, entry[2]), 0, 1, entry[0])
	level.navigation(AABB(Vector3(66, 0.8, -186), Vector3(60, 7, 56)), FOLDER + "/navigation.res")


func _pier(post: Node3D) -> void:
	for i in 5:
		var x := 69.0 + i * 4.0
		level.scene(INDUSTRIAL % "steel_deck_4x4", post, Vector3(x, YARD + 0.05, -146), 0, 1.0, "Pier")
		for side: float in [-1.75, 1.75]:
			for down in 2:
				level.scene(INDUSTRIAL % "steel_post_4m", post, Vector3(x + 1.7, YARD - 4.15 - down * 4.0, -146 + side), 0, 1.0, "Post")
		if i > 0:
			level.scene(INDUSTRIAL % "railing_4m", post, Vector3(x, YARD + 0.05, -147.95), 0, 1.0, "Rail")
			level.scene(INDUSTRIAL % "railing_4m", post, Vector3(x, YARD + 0.05, -144.05), 0, 1.0, "Rail")
	# Its ramp leads straight out of the water.
	level.scene(INDUSTRIAL % "steel_ramp_4x6", post, Vector3(64.0, YARD + 0.05 - 2.5, -146), -90, 1.0, "Ramp")
	level.scene(INDUSTRIAL % "light_mast", post, Vector3(71.2, YARD + 0.05, -147.6), 90)
	level.scene(PROPS % "lifebuoy", post, Vector3(75, YARD + 0.6, -147.8), 0)
	level.scene(PROPS % "barrel_02", post, Vector3(79, YARD + 0.05, -147.4), 0, 1.1)


func _sea_gate(post: Node3D) -> void:
	level.scene(INDUSTRIAL % "sea_gate_frame", post, Vector3(123.5, -6.6, -158), 90, 1.0, "GateFrame")
	var gate := Gate.new()
	gate.position = Vector3(123.5, -6.6, -158)
	gate.rotation.y = PI * 0.5
	gate.open_offset = Vector3(0, 6.6, 0)
	gate.seconds = 5.0
	gate.shake = 0.6
	level.add(gate, post, "SeaGate")
	level.scene(INDUSTRIAL % "sea_gate_door", gate, Vector3.ZERO, 0, 1.0, "Door")
	level.add(level.box_shape(Vector3(6.2, 14.0, 0.5)), gate, "Shape").position.y = 3.5
	var console := Interactable.new()
	console.prompt = "Open the sea gate"
	console.enabled = false
	console.sound = &"console_beep"
	console.reach = 3.0
	console.position = Vector3(119, YARD, -151.5)
	console.rotation.y = deg_to_rad(180)
	level.add(console, post, "GateConsole")
	level.scene(INDUSTRIAL % "gate_console", console, Vector3.ZERO, 0, 1.0, "Model")
	# The intake: a dark round mouth in the rock behind the gate.
	level.scene(REEF % "cave_tunnel", post, Vector3(139, -4.2, -158), 90, 1.0, "IntakeMouth")
	level.light(post, Vector3(133, -3, -158), Color(1.0, 0.45, 0.2), 4.0, 14.0)
	level.zone("Zones/Intake", Vector3(136, -4, -158), Vector3(6, 8, 7))
	var pull := CurrentZone.new()
	pull.position = Vector3(130, -4, -158)
	pull.rotation.y = -PI * 0.5
	pull.strength = 7.0
	level.add(pull, post, "Pull")
	level.add(level.box_shape(Vector3(6, 7, 11)), pull, "Shape")


# --- Growth ---

func _mesh_of(path: String) -> Mesh:
	var node := (load(path) as PackedScene).instantiate()
	var mesh := (node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	node.free()
	return mesh


## Random spots in [param area] that [param accept] likes (place, height, slope).
func _spots(count: int, area: Rect2, accept: Callable, sizes: Vector2, sink: float = 0.05, lean: float = 0.3) -> Array[Transform3D]:
	var made: Array[Transform3D] = []
	var tries := 0
	while made.size() < count and tries < count * 30:
		tries += 1
		var place := area.position + Vector2(level.random.randf(), level.random.randf()) * area.size
		var normal := ground.normal_at(place)
		var height := ground.height_at(place)
		if not accept.call(place, height, 1.0 - normal.y):
			continue
		var up := Vector3.UP.lerp(normal, lean).normalized()
		var size := level.random.randf_range(sizes.x, sizes.y)
		var turned := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, level.random.randf() * TAU)
		made.append(Transform3D(turned.scaled_local(Vector3.ONE * size), Vector3(place.x, height - sink * size, place.y)))
	return made


func _plants() -> void:
	var green := level.folder("Plants")
	var clumps := FastNoiseLite.new()
	clumps.seed = 8
	clumps.frequency = 0.045
	var land := Rect2(-60, 40, 260, 145)
	var grassy := func(place: Vector2, height: float, slope: float) -> bool:
		return height > 4.4 and slope < 0.2 and clumps.get_noise_2dv(place * 2.0) + clumps.get_noise_2dv(place * 9.0) * 0.8 > level.random.randf_range(-0.2, 0.15) and ground.paint_at(place).b < 0.3
	for piece: String in ["grass_medium_02_c", "grass_medium_02_d", "grass_medium_02_e"]:
		level.scatter(green, _mesh_of(COAST % piece), null, _spots(4200, Rect2(-10, 44, 60, 42), grassy, Vector2(1.0, 2.6)), "Grass", 45.0, false, 18.0)
	var shrubby := func(place: Vector2, height: float, slope: float) -> bool:
		return height > 5.0 and slope < 0.3 and ground.paint_at(place).b < 0.1 and clumps.get_noise_2dv(place + Vector2(80, 0)) > 0.05 and place.distance_to(HEADLAND) > 9.0 and not Rect2(20, 0, 20, 54).has_point(place)
	for piece: String in ["shrub_02_a", "shrub_02_b", "shrub_02_c", "shrub_02_d"]:
		level.scatter(green, _mesh_of(COAST % piece), null, _spots(170, land, shrubby, Vector2(0.9, 1.7)), "Shrub", 110.0, true)
	for piece: String in ["fern_02_b", "fern_02_c"]:
		level.scatter(green, _mesh_of(COAST % piece), null, _spots(350, Rect2(-10, 44, 80, 90), shrubby, Vector2(0.9, 1.6)), "Fern", 60.0)
	var wooded := func(place: Vector2, height: float, slope: float) -> bool:
		return height > 11.0 and slope < 0.28 and clumps.get_noise_2dv(place * 0.7) > -0.1 and place.distance_to(HEADLAND) > 13.0
	for piece: String in ["island_tree_01", "island_tree_02"]:
		level.scatter(green, _mesh_of(COAST % piece), null, _spots(60, land, wooded, Vector2(1.0, 1.9), 0.1, 0.0), "Tree", 400.0, true, 60.0)
	# Lagoon rim.
	var rim := func(_place: Vector2, height: float, slope: float) -> bool: return height > 12.0 and slope < 0.4
	level.scatter(green, _mesh_of(COAST % "island_tree_02"), null, _spots(45, Rect2(0, -235, 170, 150), rim, Vector2(1.0, 1.8), 0.1, 0.0), "Tree", 400.0, true, 60.0)
	_grow_reef()


func _grow_reef() -> void:
	var growth := level.folder("Reef/Growth")
	var area := Rect2(-140, -205, 130, 112)
	var patches := FastNoiseLite.new()
	patches.seed = 21
	patches.frequency = 0.05
	var clear := func(place: Vector2) -> bool:
		return place.distance_to(SHRINE) > 7.0 and place.distance_to(Vector2(-88, -138)) > 7.0
	var coral := func(place: Vector2, height: float, slope: float) -> bool:
		return height < -5.0 and slope < 0.6 and patches.get_noise_2dv(place) > 0.02 and place.distance_to(ARENA) > 13.0 and clear.call(place)
	for entry: Array in [["coral_brain_a", 70], ["coral_brain_b", 70], ["coral_elkhorn", 130], ["coral_fingers", 130], ["coral_lettuce", 70], ["coral_staghorn_a", 130], ["coral_staghorn_b", 160], ["coral_table_a", 80], ["coral_table_b", 80], ["sea_fan_a", 90], ["sea_fan_b", 110], ["sponge_barrel", 40], ["sponge_tubes", 90], ["anemone", 90]]:
		level.scatter(growth, _mesh_of(REEF % entry[0]), null, _spots(entry[1], area, coral, Vector2(0.9, 2.1), 0.05, 0.7), "Coral", 55.0, false, 22.0)
	var kelp := func(place: Vector2, height: float, slope: float) -> bool:
		return height < -9.0 and slope < 0.3 and patches.get_noise_2dv(place + Vector2(200, 60)) > 0.18 and place.distance_to(ARENA) > 17.0 and clear.call(place)
	for entry: Array in [["kelp_tall", 190, 1.6], ["kelp_medium", 170, 1.7], ["kelp_short", 150, 1.5]]:
		level.scatter(growth, _mesh_of(REEF % entry[0]), null, _spots(entry[1], area, kelp, Vector2(0.9, entry[2]), 0.05, 0.0), "Kelp", 75.0, false, 24.0)
	var grass := func(place: Vector2, height: float, slope: float) -> bool:
		return height < -3.0 and slope < 0.2 and patches.get_noise_2dv(place * 1.4 + Vector2(-90, 0)) > 0.0
	level.scatter(growth, _mesh_of(REEF % "seagrass_a"), null, _spots(2600, area, grass, Vector2(0.8, 1.7)), "Seagrass", 32.0, false, 16.0)
	level.scatter(growth, _mesh_of(REEF % "seagrass_b"), null, _spots(1600, Rect2(38, -200, 50, 80), grass, Vector2(0.8, 1.7)), "Seagrass", 32.0, false, 16.0)
	level.scatter(growth, _mesh_of(REEF % "seagrass_a"), null, _spots(1100, Rect2(-80, 60, 60, 90), grass, Vector2(0.8, 1.5)), "Seagrass", 32.0, false, 16.0)
	# Big reef rocks with collision.
	var solid := level.folder("Reef/Stones")
	for i in 26:
		var spot := _spots(1, area, func(place: Vector2, height: float, slope: float) -> bool: return height < -12.0 and slope < 0.35 and place.distance_to(ARENA) > 19.0 and place.distance_to(SHRINE) > 15.0 and place.distance_to(Vector2(-88, -138)) > 20.0, Vector2(0.9, 1.6))
		if not spot.is_empty():
			var kind: String = ["reef_mound_a", "reef_mound_b", "reef_mound_c", "reef_overhang"][i % 4]
			level.scene(REEF % kind, solid, spot[0].origin, level.random.randf() * 360.0, level.random.randf_range(0.9, 1.6))


# --- Edges ---

func _edges() -> void:
	# Far islands on the horizon.
	var far := level.folder("Horizon")
	for entry: Array in [["cliff_wall_a", -520, -640, 20, 9.0], ["cliff_wall_b", -600, -560, 60, 8.0], ["sea_stack_c", 480, -760, 0, 7.0], ["sea_stack_a", 560, -700, 0, 5.0], ["cliff_wall_a", 40, -900, 0, 8.0], ["sea_stack_b", -760, 120, 0, 6.0], ["cliff_wall_b", -800, 220, 90, 9.0]]:
		var piece := level.scene(REEF % entry[0], far, Vector3(entry[1], -6, entry[2]), entry[3], 1.0)
		piece.scale = Vector3(entry[4], entry[4] * 0.55, entry[4])
	# A tide that always leads home.
	for entry: Array in [[Vector3(-225, -10, -20), Vector3(60, 60, 560), -90.0], [Vector3(225, -10, -20), Vector3(60, 60, 560), 90.0], [Vector3(0, -10, -262), Vector3(560, 60, 60), 180.0], [Vector3(0, -10, 215), Vector3(560, 60, 60), 0.0]]:
		var current := CurrentZone.new()
		current.position = entry[0]
		current.rotation.y = deg_to_rad(entry[2])
		current.strength = 60.0
		level.add(current, level.folder("Edges"), "Current")
		var size: Vector3 = entry[1]
		if absf(entry[2]) == 90.0:
			size = Vector3(size.z, size.y, size.x)
		level.add(level.box_shape(size), current, "Shape")


func _collectible(id: StringName, at: Vector3) -> void:
	var made := level.scene("res://scenes/pickups/collectible.tscn", level.folder("Pickups"), at, 0, 1, String(id).to_pascal_case())
	made.set("collectible_id", id)
