extends RefCounted
## Builds scenes/levels/facility/facility.tscn. North is -Z. Rooms from south to
## north: flooded intake, pump hall, laboratory ring, containment, outflow.

const KIT := "res://scenes/environment/industrial/%s.tscn"
const PROPS := "res://scenes/environment/props/%s.tscn"
const FOLDER := "res://assets/levels/facility"
const MATERIAL := "res://resources/materials/%s.tres"
const DRONE := "res://scenes/enemies/sentinel_drone.tscn"
const OPERATIVE := "res://scenes/enemies/operative.tscn"
const HEALTH := "res://scenes/pickups/health_pickup.tscn"
const STAMINA := "res://scenes/pickups/stamina_pickup.tscn"

const WHITE := Color(0.86, 0.95, 1.0)
const CYAN := Color(0.3, 0.9, 1.0)
const ORANGE := Color(1.0, 0.45, 0.18)

const HALL := Vector3(0, 0, 10)
const POOL_LEVEL := -0.35
const TUNNEL_Y := -4.6
const LAB := Vector3(0, 0, -35.1)
const LAB_WALL := 19.1
const CELL := Vector3(0, 0, -77.5)
const CELL_WALL := 15.3

var level: LevelBuilder


func build() -> void:
	var root := LevelRoot.new()
	root.name = "Facility"
	root.fall_limit = -40.0
	root.music = &"mus_facility"
	root.ambience = &"amb_facility_flooded"
	level = LevelBuilder.new(root, 5)
	level.scene("res://scenes/environment/lighting/interior_facility.tscn", root, Vector3.ZERO, 0, 1, "Lighting")
	_intake()
	_pump_hall()
	_lab()
	_containment()
	_outflow()
	level.standard(&"facility", Vector3(0, TUNNEL_Y, 70), 0)
	level.navigation(AABB(Vector3(-24, -1, -94), Vector3(48, 6, 124)), FOLDER + "/navigation.res")
	level.verify()
	level.save("res://scenes/levels/facility/facility.tscn")
	root.free()


func _material(id: String) -> Material:
	return load(MATERIAL % id)


func _water(parent: Node, at: Vector3, size: Vector2, depth: float, node_name: String) -> WaterRegion:
	var water := WaterRegion.new()
	water.position = at
	water.size = size
	water.depth = depth
	water.endless = false
	water.sea_state = load("res://resources/environments/sea/pool.tres")
	water.underwater_look = load("res://resources/environments/underwater/facility_flooded.tres")
	water.material = _material("water_surface")
	level.add(water, parent, node_name)
	return water


# --- Flooded intake ---

func _intake() -> void:
	var intake := level.folder("Intake")
	for i in 7:
		if i != 3:
			level.scene(KIT % "tunnel_round_8m", intake, Vector3(0, TUNNEL_Y, 24 + i * 8), 0, 1.0, "Tunnel")
			level.light(intake, Vector3(0, TUNNEL_Y + 2.0, 24 + i * 8), CYAN if i < 3 else WHITE, 1.6, 9.0)
	level.scene(KIT % "bars_4x4", intake, Vector3(0, TUNNEL_Y - 3.4, 76), 0, 1.7, "Grate")
	level.blocker(intake, Vector3(0, TUNNEL_Y, 76.4), Vector3(8, 8, 0.6), 0, "metal")
	# A flooded junction halfway, with something left behind in its side bay.
	var bottom := TUNNEL_Y - 4.0
	var tiles := level.tiles(intake, "Junction")
	for x in [-4.0, 0.0, 4.0, 8.0]:
		for z in [46.0, 50.0]:
			tiles.put(KIT % "floor_4x4", Vector3(x, bottom, z))
			tiles.put(KIT % "ceiling_4x4", Vector3(x, bottom + 8.0, z))
	for story in 2:
		for z in [46.0, 50.0]:
			tiles.put(KIT % ("wall_4x4_pipes" if story else "wall_4x4"), Vector3(-6, bottom + story * 4.0, z), -90)
			tiles.put(KIT % "wall_4x4", Vector3(10, bottom + story * 4.0, z), 90)
		tiles.put(KIT % "wall_4x4", Vector3(8, bottom + story * 4.0, 52), 0)
		tiles.put(KIT % ("wall_4x4_window" if story else "wall_4x4_pipes"), Vector3(8, bottom + story * 4.0, 44), 180)
	tiles.finish()
	for side: float in [44.0, 52.0]:
		level.plate(intake, Vector3(0, TUNNEL_Y, side), Vector2(12, 8), 3.1, _material("concrete"), "%s/junction_%d.res" % [FOLDER, int(side)], 0.0 if side < 48 else 180.0)
	level.scene(KIT % "breaker_box", intake, Vector3(-5.5, bottom + 1.6, 47), -90)
	level.scene(PROPS % "metal_tool_chest", intake, Vector3(8.6, bottom, 45.2), 200, 1.3)
	level.scene(PROPS % "life_jacket", intake, Vector3(7.4, bottom + 0.1, 50.6), 40, 1.0, "LifeJacket", Vector3(-1.5, 0, 0))
	level.scene(PROPS % "barrel_02", intake, Vector3(9.2, bottom, 50.8), 0, 1.1, "", Vector3(0.3, 0, 0.2))
	level.light(intake, Vector3(7.5, TUNNEL_Y + 2.6, 48), CYAN, 3.0, 9.0)
	level.light(intake, Vector3(-3, TUNNEL_Y + 2.6, 48), WHITE, 2.0, 9.0)
	_collectible(&"facility_1", Vector3(8.6, bottom + 1.2, 48))
	level.scene(STAMINA, level.folder("Pickups"), Vector3(0, TUNNEL_Y - 1.5, 36), 0, 1, "Stamina")
	_water(intake, Vector3(2, POOL_LEVEL, 48.4), Vector2(17, 56.6), 9.0, "Water")
	var push := CurrentZone.new()
	push.position = Vector3(0, TUNNEL_Y, 30)
	push.strength = 5.0
	level.add(push, intake, "Current")
	level.add(level.box_shape(Vector3(6, 6, 18)), push, "Shape")
	level.checkpoint(&"intake", 0, Vector3(0, TUNNEL_Y - 0.8, 70), 0)
	level.zone("Zones/IntakeEnd", Vector3(0, -3.2, 14.5), Vector3(18, 8, 8))


# --- Pump hall ---

## 44 x 36 m and 16 m high, around a 20 m pool with the pump core in it.
func _pump_hall() -> void:
	var hall := level.folder("PumpHall")
	var tiles := level.tiles(hall, "Shell")
	for ix in range(-5, 6):
		for iz in range(-4, 5):
			var at := HALL + Vector3(ix * 4.0, 0, iz * 4.0)
			var pool := absi(ix) <= 2 and absi(iz) <= 2
			if not pool:
				var edge := absi(ix) <= 3 and absi(iz) <= 3
				tiles.put(KIT % ("floor_4x4_grate" if edge and (ix + iz) % 2 == 0 else "floor_4x4"), at)
			tiles.put(KIT % ("ceiling_4x4_lit" if ix % 2 == 0 and iz % 2 == 0 else "ceiling_4x4"), at + Vector3.UP * 16.0)
	var kinds: Array[String] = ["wall_4x4", "wall_4x4_pipes", "wall_4x4", "wall_4x4_window"]
	for story in 4:
		for ix in range(-5, 6):
			for side in [-1, 1]:
				if story == 0 and ix == 0 and side == -1:
					continue
				var kind: String = kinds[(ix * 3 + story * 2 + 11) % 4] if story < 3 else "wall_4x4"
				tiles.put(KIT % kind, HALL + Vector3(ix * 4.0, story * 4.0, side * 18.0), 0.0 if side > 0 else 180.0)
		for iz in range(-4, 5):
			for side in [-1, 1]:
				var kind: String = kinds[(iz * 3 + story + 13) % 4] if story < 3 else "wall_4x4"
				tiles.put(KIT % kind, HALL + Vector3(side * 22.0, story * 4.0, iz * 4.0), 90.0 * side)
		for x: float in [-21.75, 21.75]:
			for z: float in [-7.75, 27.75]:
				tiles.put(KIT % "wall_corner", Vector3(x, story * 4.0, z))
	tiles.put(KIT % "doorway_4x4", Vector3(0, 0, -8), 180)
	# Columns carry the roof.
	for x: float in [-14.0, 14.0]:
		for z: float in [-4.0, 10.0, 24.0]:
			for story in 4:
				tiles.put(KIT % "column_4m", Vector3(x, story * 4.0, z))
	# The pool, 8 m deep.
	for story in 2:
		var y := -8.2 + story * 4.0
		for i in range(-2, 3):
			tiles.put(KIT % "wall_4x4_pipes" if i % 2 else KIT % "wall_4x4", HALL + Vector3(i * 4.0, y, -10.4), 180)
			tiles.put(KIT % "wall_4x4", HALL + Vector3(-10.4, y, i * 4.0), -90)
			tiles.put(KIT % "wall_4x4", HALL + Vector3(10.4, y, i * 4.0), 90)
	for ix in range(-2, 3):
		for iz in range(-2, 3):
			tiles.put(KIT % "floor_4x4", HALL + Vector3(ix * 4.0, -8.2, iz * 4.0))
	# The walkway: west, south and east sides, 3 m up, with a bridge to the core.
	var deck := KIT % "steel_deck_4x4"
	for side in [-1, 1]:
		for iz in range(-2, 5):
			tiles.put(deck, HALL + Vector3(side * 19.6, 3.0, iz * 4.0))
			tiles.put(KIT % "steel_post_4m", HALL + Vector3(side * 17.9, -1.15, iz * 4.0 + 1.8))
			if iz != 0 and iz != 4:
				tiles.put(KIT % "railing_4m", HALL + Vector3(side * 17.7, 3.0, iz * 4.0), 90)
		tiles.put(KIT % "steel_stairs_3m", HALL + Vector3(side * 19.6, 0, -12.1), 180, Vector3(1.5, 1, 1))
		for x: float in [15.7, 11.7, 7.7, 5.2]:
			tiles.put(deck, HALL + Vector3(side * x, 2.99 if x < 6.0 else 3.0, 0))
			if x > 6.0:
				tiles.put(KIT % "railing_4m", HALL + Vector3(side * x, 3.0, 1.9))
				tiles.put(KIT % "railing_4m", HALL + Vector3(side * x, 3.0, -1.9))
		tiles.put(KIT % "steel_post_4m", HALL + Vector3(side * 13.0, -1.15, 1.7))
		tiles.put(KIT % "steel_post_4m", HALL + Vector3(side * 13.0, -1.15, -1.7))
	for ix in range(-4, 5):
		tiles.put(deck, HALL + Vector3(ix * 4.0, 3.0, 16.0))
		if absi(ix) != 4:
			tiles.put(KIT % "railing_4m", HALL + Vector3(ix * 4.0, 3.0, 14.1))
			tiles.put(KIT % "steel_post_4m", HALL + Vector3(ix * 4.0 + 1.8, -1.15, 14.2))
	# Two ways to walk out of the water.
	for x: float in [-8.0, 8.0]:
		tiles.put(KIT % "steel_ramp_4x6", Vector3(x, -2.48, 3.0))
	tiles.finish()
	level.plate(hall, Vector3(0, -4.2, 20.05), Vector2(20, 8), 3.1, _material("concrete"), FOLDER + "/pool_wall.res", 180.0, Vector2(0, TUNNEL_Y + 4.2))
	var core := level.scene(KIT % "pump_core", hall, HALL + Vector3(0, -3.6, 0), 0, 1.25, "CoreMachine")
	level.add(_machine(core), hall, "CoreMotion")
	level.column(hall, HALL + Vector3(0, -6.0, 0), 3.4, 4.8, _material("concrete"))
	var touch := Interactable.new()
	touch.prompt = "Touch the pump core"
	touch.enabled = false
	touch.reach = 5.5
	touch.position = HALL + Vector3(-3.0, 4.2, 0)
	level.add(touch, hall, "Core")
	_water(hall, HALL + Vector3(0, POOL_LEVEL, 0), Vector2(20.4, 20.4), 8.2, "Water")
	# Cover and clutter around the floor.
	for entry: Array in [["wooden_military_crate", -13, 23.5, 10, 2.0], ["wooden_military_crate", 13.4, -3.5, 90, 2.0], ["old_military_crate", 16, 22, 30, 1.6], ["utility_box_01", -21, 2, -90, 1.4], ["utility_box_01", -21, 3, -90, 1.4], ["power_box_01", 20.9, 6, 90, 1.5],
			["portable_generator", 17, 1.5, 100, 1.4], ["metal_tool_chest", -15, -5, 200, 1.3], ["barrel_01", 15.4, 16.5, 0, 1.1], ["barrel_02", 16.2, 17.1, 0, 1.1], ["barrel_01", -16, 15, 0, 1.1], ["metal_office_desk", -17.5, 25.5, 180, 1.0]]:
		level.scene(PROPS % entry[0], hall, Vector3(entry[1], 0, entry[2]), entry[3], entry[4])
	level.scene(KIT % "gate_console", hall, Vector3(9, 0, -6.4), 180)
	for at: Vector3 in [Vector3(-12, 0.56, 18), Vector3(12.5, 0.56, 3), Vector3(-12.5, 0.56, -2)]:
		level.scene("res://scenes/gadgets/canister.tscn", hall, at)
	level.scene(PROPS % "overhead_crane", hall, HALL + Vector3(0, 10.6, -9), 0, 1.6, "Crane")
	for at: Vector3 in [Vector3(-13, 11, 0), Vector3(13, 11, 0), Vector3(-13, 11, 20), Vector3(13, 11, 20)]:
		var lamp := level.spot(hall, at, WHITE, 26.0, 18.0, 52.0)
		lamp.name = "Lamp"
	level.light(hall, HALL + Vector3(0, 3.6, 0), CYAN, 7.0, 17.0)
	level.light(hall, HALL + Vector3(0, -5.0, 6), CYAN, 3.0, 12.0)
	for side in [-1, 1]:
		level.light(hall, Vector3(side * 19.0, 2.2, 10), ORANGE, 1.6, 9.0)
	level.light(hall, Vector3(0, 3.4, -5.5), CYAN, 2.5, 8.0)
	_door(hall, "LabDoor", Vector3(0, 0, -8.05), 180)
	level.encounter("PumpHall/Sentinels", HALL, [
		[[DRONE, Vector3(-10, 5, 0), 0.0, 180.0], [DRONE, Vector3(10, 5.5, 2), 0.6, 180.0]],
		[[DRONE, Vector3(-16, 6, 14), 0.0, 180.0], [DRONE, Vector3(0, 8, -4), 0.5, 180.0], [DRONE, Vector3(16, 6, 14), 1.0, 180.0]]], &"mus_combat", &"mus_facility")
	level.encounter("PumpHall/Swarm", HALL, [
		[[DRONE, Vector3(-9, 6, 0), 0.0, 180.0], [DRONE, Vector3(-6, 7, -3), 0.2, 180.0], [DRONE, Vector3(9, 6, 0), 0.4, 180.0], [DRONE, Vector3(6, 7, -3), 0.6, 180.0]],
		[[DRONE, Vector3(-14, 6, 22), 0.0, 0.0], [DRONE, Vector3(14, 6, 22), 0.2, 0.0], [OPERATIVE, Vector3(-4, 0, -5), 0.0, 180.0], [OPERATIVE, Vector3(4, 0, -5), 0.4, 180.0]]], &"mus_combat", &"mus_facility")
	level.checkpoint(&"pump_hall", 1, Vector3(0, 0.05, 24), 0)
	level.checkpoint(&"core", 2, HALL + Vector3(-9, 3.05, 0), -90)
	var pickups := level.folder("Pickups")
	for entry: Array in [["HallA", Vector3(-18, 1, 22)], ["HallB", Vector3(18, 4, 24)], ["HallC", Vector3(17, 1, -4)], ["HallD", Vector3(-17, 4, 4)]]:
		level.scene(HEALTH, pickups, entry[1], 0, 1, entry[0])
	_collectible(&"facility_2", HALL + Vector3(0, -7.0, -8))


func _door(parent: Node, id: String, at: Vector3, yaw: float, starts_open: bool = false) -> Gate:
	var gate := Gate.new()
	gate.position = at
	gate.rotation.y = deg_to_rad(yaw)
	gate.open_offset = Vector3(0, 2.75, 0)
	gate.seconds = 1.3
	gate.starts_open = starts_open
	level.add(gate, parent, id)
	level.scene(KIT % "door_leaf", gate, Vector3.ZERO, 0, 1.0, "Leaf")
	level.add(level.box_shape(Vector3(2.4, 2.95, 0.3)), gate, "Shape").position.y = 1.47
	return gate


# --- Laboratory ring ---

func _around(center: Vector3, radius: float, degrees: float, y: float = 0.0) -> Vector3:
	# 0 is south, 90 is east, 180 is north.
	var angle := deg_to_rad(degrees)
	return center + Vector3(sin(angle) * radius, y, cos(angle) * radius)


## A corridor 6 m wide around a round tank, 24 m across.
func _lab() -> void:
	var lab := level.folder("Lab")
	for z: float in [-10.0, -14.0]:
		level.scene(KIT % "corridor_4x4x4", lab, Vector3(0, 0, z), 0, 1.0, "Entry")
	var tiles := level.tiles(lab, "Ring")
	for i in 30:
		var degrees := i * 12
		if degrees == 0:
			tiles.put(KIT % "doorway_4x4", _around(LAB, LAB_WALL, 0), 180)
		elif degrees == 180:
			tiles.put(KIT % "doorway_4x4", _around(LAB, LAB_WALL, 180), 0)
		elif degrees == 72 or degrees == 108:
			_alcove(lab, degrees, "Breaker1" if degrees == 72 else "Breaker2")
		else:
			tiles.put(KIT % ["wall_4x4", "wall_4x4_pipes", "wall_4x4", "wall_4x4_window", "wall_4x4"][i % 5], _around(LAB, LAB_WALL, degrees), degrees)
	for i in 12:
		tiles.put(KIT % "tank_wall_30", LAB, i * 30.0 + 15.0)
	tiles.finish()
	level.ring(lab, LAB, 11.8, 19.6, false, _material("floor_rubber"), FOLDER + "/lab_floor.res")
	level.ring(lab, LAB + Vector3.UP * 4.0, 11.8, 19.6, true, _material("panel_dark"), FOLDER + "/lab_ceiling.res")
	for i in 10:
		var degrees := i * 36.0 + 18.0
		var lamp := level.light(lab, _around(LAB, 15.6, degrees, 3.5), WHITE if i % 2 else CYAN, 1.7, 8.5)
		lamp.name = "Lamp"
		var strip := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.8, 0.06, 0.25)
		strip.mesh = box
		strip.material_override = _material("light_white" if i % 2 else "light_cyan")
		strip.position = _around(LAB, 15.6, degrees, 3.95)
		strip.rotation.y = deg_to_rad(degrees)
		level.add(strip, lab, "Strip")
	_tank(lab)
	for entry: Array in [[1, 300.0], [2, 228.0]]:
		var spot := _around(LAB, 17.3, entry[1])
		level.scene(PROPS % "metal_office_desk", lab, spot, float(entry[1]), 1.0, "Desk")
		var recorder := Interactable.new()
		recorder.prompt = "Play the recording"
		recorder.enabled = false
		recorder.sound = &"console_beep"
		recorder.position = spot + Vector3(0, 0.8, 0)
		recorder.rotation.y = deg_to_rad(entry[1])
		level.add(recorder, lab, "Recorder%d" % entry[0])
		level.scene(KIT % "recorder", recorder, Vector3.ZERO, 0, 1.3, "Model")
		level.light(recorder, Vector3(0, 0.7, 0), CYAN, 1.8, 4.0)
	for entry: Array in [["steel_frame_shelves_01", 276.0, 0.12], ["power_box_01", 324.0, 1.5], ["metal_tool_chest", 204.0, 1.3], ["utility_box_01", 48.0, 1.4], ["utility_box_01", 132.0, 1.4], ["plastic_crate_02", 156.0, 1.8], ["wooden_military_crate", 36.0, 1.8]]:
		level.scene(PROPS % entry[0], lab, _around(LAB, 17.9, entry[1]), entry[1], entry[2])
	for degrees: float in [84.0, 90.0, 96.0]:
		level.scene("res://scenes/gadgets/canister.tscn", lab, _around(LAB, 18.0, degrees, 0.56))
	for degrees: float in [140.0, 212.0]:
		level.scene("res://scenes/gadgets/loose_crate.tscn", lab, _around(LAB, 17.4, degrees, 0.35), degrees)
	_door(lab, "ContainmentDoor", _around(LAB, LAB_WALL + 0.05, 180), 0)
	level.zone("Zones/Lab", Vector3(0, 1.6, -14.5), Vector3(4, 4, 3))
	level.encounter("Lab/Guard", LAB, [
		[[OPERATIVE, _around(LAB, 15.5, 160), 0.0, 160.0], [OPERATIVE, _around(LAB, 16.0, 196), 0.4, 200.0]],
		[[OPERATIVE, _around(LAB, 15.0, 170), 0.0, 170.0], [DRONE, _around(LAB, 15.5, 200, 2.0), 0.6, 200.0], [OPERATIVE, _around(LAB, 16.0, 215), 0.9, 215.0]]], &"mus_combat", &"mus_facility")
	level.checkpoint(&"lab", 3, Vector3(0, 0.05, -13.5), 0)
	level.checkpoint(&"breakers", 4, _around(LAB, 15.2, 90, 0.05), -90)
	level.checkpoint(&"lab_guard", 5, _around(LAB, 15.2, 100, 0.05), -10)
	var pickups := level.folder("Pickups")
	level.scene(HEALTH, pickups, _around(LAB, 14.5, 60, 1), 0, 1, "LabA")
	level.scene(HEALTH, pickups, _around(LAB, 14.5, 240, 1), 0, 1, "LabB")


## A locked recess: the lever inside can only be reached with water.
func _alcove(lab: Node3D, degrees: float, id: String) -> void:
	var out := (_around(Vector3.ZERO, 1.0, degrees)).normalized()
	var side := out.cross(Vector3.UP)
	var mouth := _around(LAB, LAB_WALL, degrees)
	var tiles := level.tiles(lab, "Alcove")
	var bars := level.scene(KIT % "bars_4x4", lab, mouth, degrees)
	bars.set_meta(&"see_through", true)
	for i in 2:
		var at := mouth + out * (2.0 + i * 4.0)
		tiles.put(KIT % "floor_4x4_grate", at, degrees)
		tiles.put(KIT % "ceiling_4x4", at + Vector3.UP * 4.0, degrees)
		tiles.put(KIT % "wall_4x4_pipes", at + side * 2.0, degrees - 90.0)
		tiles.put(KIT % "wall_4x4", at - side * 2.0, degrees + 90.0)
	tiles.put(KIT % "wall_4x4", mouth + out * 8.0, degrees)
	tiles.finish()
	var lever := GraspLever.new()
	lever.enabled = false
	lever.position = mouth + out * 7.5 + Vector3(0, 1.1, 0)
	lever.rotation.y = deg_to_rad(degrees)
	level.add(lever, lab, id)
	var model := level.scene(KIT % "wall_lever", lever, Vector3.ZERO, 0, 1.6, "Model")
	lever.arm = model.get_node("Arm")
	level.scene(KIT % "breaker_box", lab, mouth + out * 7.6 + side * 1.2 + Vector3(0, 0.6, 0), degrees)
	level.light(lab, mouth + out * 6.0 + Vector3(0, 3.2, 0), CYAN, 3.0, 7.0)


## Dark water behind the glass, lit from within so that whatever swims there is a shape.
func _tank(lab: Node3D) -> void:
	var tank := level.add(Node3D.new(), lab, "Tank") as Node3D
	tank.position = LAB
	var water := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 11.7
	shape.bottom_radius = 11.7
	shape.height = 14.0
	shape.radial_segments = 72
	water.mesh = shape
	water.material_override = _material("tank_water")
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add(water, tank, "Water")
	var shadow := TankShadow.new()
	level.add(shadow, tank, "Prisoner")
	level.scene("res://scenes/enemies/boss/sovereign_visual.tscn", shadow, Vector3.ZERO, 0, 0.42, "Shape")


# --- Containment ---

## A round chamber 30 m across and 16 m high that floods.
func _containment() -> void:
	var room := level.folder("Containment")
	for z: float in [-56.2, -60.2]:
		level.scene(KIT % "corridor_4x4x4", room, Vector3(0, 0, z), 0, 1.0, "Entry")
	var tiles := level.tiles(room, "Shell")
	for i in 24:
		var degrees := i * 15
		for story in 4:
			var at := _around(CELL, CELL_WALL, degrees, story * 4.0)
			if degrees == 0 and story == 0:
				tiles.put(KIT % "doorway_4x4", at, 0)
			elif degrees == 180 and story == 1:
				continue
			else:
				tiles.put(KIT % (["wall_4x4_pipes", "wall_4x4", "wall_4x4"][(i + story) % 3] if story != 2 else ("wall_4x4_window" if i % 2 else "wall_4x4")), at, degrees)
	# A ledge along the west side carries the third valve.
	for degrees: float in [225.0, 240.0, 255.0, 270.0]:
		tiles.put(KIT % "steel_deck_4x4", _around(CELL, 13.0, degrees, 3.0), degrees)
		tiles.put(KIT % "railing_4m", _around(CELL, 11.1, degrees, 3.0), degrees, Vector3(0.75, 1, 1))
		tiles.put(KIT % "steel_post_4m", _around(CELL, 11.4, degrees, -1.15), degrees)
	tiles.put(KIT % "steel_stairs_3m", _around(CELL, 12.9, 287.5), 197.5, Vector3(1.5, 1, 1))
	tiles.finish()
	level.ring(room, CELL, 0.0, 16.0, false, _material("floor_concrete"), FOLDER + "/cell_floor.res")
	level.ring(room, CELL + Vector3.UP * 16.0, 0.0, 16.0, true, _material("panel_dark"), FOLDER + "/cell_ceiling.res")
	level.add(_machine(level.scene(KIT % "pump_core", room, CELL, 30, 1.0, "Machine")), room, "MachineMotion")
	for entry: Array in [["container_b", 9.0, 60.0, 20.0], ["container_a", 9.5, 145.0, 60.0]]:
		level.scene(KIT % entry[0], room, _around(CELL, entry[1], entry[2]), entry[3])
	for entry: Array in [["wooden_military_crate", 7.5, 20, 100, 2.0], ["wooden_military_crate", 7.0, 330, 40, 2.0], ["wooden_military_crate", 8.0, 215, 120, 2.0], ["portable_generator", 13.0, 95, 90, 1.5], ["utility_box_01", 14.2, 45, 45, 1.4], ["utility_box_01", 14.2, 165, 165, 1.4], ["barrel_01", 13.0, 340, 0, 1.1], ["barrel_02", 12.6, 344, 0, 1.1]]:
		level.scene(PROPS % entry[0], room, _around(CELL, entry[1], entry[2]), entry[3], entry[4])
	for entry: Array in [[6.0, 100.0], [12.0, 200.0], [11.0, 20.0], [6.5, 280.0]]:
		level.scene("res://scenes/gadgets/canister.tscn", room, _around(CELL, entry[0], entry[1], 0.56))
	for entry: Array in [["Valve1", 120.0, 0.0], ["Valve2", 0.0 + 30.0, 0.0], ["Valve3", 240.0, 3.0]]:
		var valve := TurningControl.new()
		valve.prompt = "Open the valve"
		valve.enabled = false
		valve.sound = &"valve_turn"
		valve.reach = 3.0 if entry[2] == 0.0 else 2.1
		valve.position = _around(CELL, 13.9, entry[1], entry[2])
		valve.rotation.y = deg_to_rad(entry[1])
		level.add(valve, room, entry[0])
		var model := level.scene(KIT % "valve_wheel", valve, Vector3.ZERO, 0, 1.15, "Model")
		valve.wheel = model.get_node("Wheel")
		level.light(valve, Vector3(0, 2.2, -0.8), ORANGE, 2.6, 6.0)
	for i in 4:
		level.spot(room, _around(CELL, 9.0, i * 90.0 + 45.0, 13.0), WHITE, 24.0, 17.0, 50.0)
	level.light(room, CELL + Vector3(0, 5.0, 0), CYAN, 5.0, 14.0)
	level.light(room, _around(CELL, 12.5, 180, 6.0), Color(0.4, 1.0, 0.8), 3.5, 8.0)
	_door(room, "EntryGate", _around(CELL, CELL_WALL + 0.05, 0), 0, true)
	var escape := Gate.new()
	escape.position = _around(CELL, CELL_WALL, 180, 4.0)
	escape.open_offset = Vector3(0, 4.1, 0)
	escape.seconds = 3.0
	level.add(escape, room, "EscapeGate")
	level.scene(KIT % "bars_4x4", escape, Vector3.ZERO, 0, 1.0, "Bars")
	level.add(level.box_shape(Vector3(4, 4, 0.3)), escape, "Shape").position.y = 2.0
	var flood := RisingWater.new()
	flood.target_height = 11.0
	flood.seconds = 22.0
	flood.water = _water(room, CELL + Vector3(0, -2, 0), Vector2(31.6, 31.6), 2.0, "Water")
	level.add(flood, room, "Flood")
	level.encounter("Containment/Defenders", CELL, [
		[[OPERATIVE, _around(CELL, 11, 160), 0.0, 160.0], [OPERATIVE, _around(CELL, 11, 100), 0.4, 100.0], [DRONE, _around(CELL, 8, 180, 5.0), 0.8, 180.0]],
		[[OPERATIVE, _around(CELL, 12, 330), 0.0, 330.0], [DRONE, _around(CELL, 9, 270, 6.0), 0.3, 270.0], [DRONE, _around(CELL, 9, 90, 6.0), 0.6, 90.0]],
		[[OPERATIVE, _around(CELL, 12, 190), 0.0, 190.0], [OPERATIVE, _around(CELL, 12, 60), 0.5, 60.0], [DRONE, _around(CELL, 6, 200, 7.0), 1.0, 200.0]]], &"mus_combat", &"mus_facility")
	level.checkpoint(&"containment", 6, Vector3(0, 0.05, -58), 0)
	level.checkpoint(&"valves", 7, _around(CELL, 12.5, 6, 0.05), 0)
	level.checkpoint(&"flood", 8, _around(CELL, 11.0, 350, 0.05), 0)
	var pickups := level.folder("Pickups")
	for entry: Array in [["CellA", _around(CELL, 13.0, 75, 1)], ["CellB", _around(CELL, 13.0, 190, 1)], ["CellC", _around(CELL, 13.0, 262, 4)], ["CellD", _around(CELL, 13.0, 315, 1)]]:
		level.scene(HEALTH, pickups, entry[1], 0, 1, entry[0])


# --- Outflow ---

func _outflow() -> void:
	var out := level.folder("Outflow")
	var start := CELL.z - CELL_WALL - 0.4
	for i in 6:
		level.scene(KIT % "tunnel_round_8m", out, Vector3(0, 6.0, start - 4.0 - i * 8.0), 0, 1.0, "Tunnel")
	_water(out, Vector3(0, 11.0, start - 26.0), Vector2(8, 52), 9.0, "Water")
	var pull := CurrentZone.new()
	pull.position = Vector3(0, 6, start - 22.0)
	pull.strength = 10.0
	level.add(pull, out, "Current")
	level.add(level.box_shape(Vector3(7, 7, 46)), pull, "Shape")
	# Daylight, or what the storm leaves of it.
	var glow := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2(7, 7)
	glow.mesh = disc
	glow.position = Vector3(0, 6, start - 48.2)
	glow.material_override = _material("outflow_light")
	level.add(glow, out, "Daylight")
	level.spot(out, Vector3(0, 6, start - 47.0), Color(0.65, 0.9, 1.0), 30.0, 34.0, 40.0, false, Vector3(0, 0, 1))
	level.blocker(out, Vector3(0, 6, start - 48.4), Vector3(8, 8, 0.4), 0, "metal")
	level.zone("Zones/Outflow", Vector3(0, 6, start - 43.0), Vector3(7, 7, 5))


func _collectible(id: StringName, at: Vector3) -> void:
	var made := level.scene("res://scenes/pickups/collectible.tscn", level.folder("Pickups"), at, 0, 1, String(id).to_pascal_case())
	made.set("collectible_id", id)


func _machine(model: Node3D) -> RunningMachine:
	var made := RunningMachine.new()
	made.position = model.position
	made.wheel = model.get_node("Impeller")
	return made
