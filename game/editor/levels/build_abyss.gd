extends RefCounted
## Builds scenes/levels/abyss/abyss.tscn: a trench that winds down from +Z into the
## bowl where the Sovereign is chained. The bowl's near edge is at z 47; it reaches
## away from the trench from there.

const ABYSS := "res://scenes/environment/abyss/%s.tscn"
const INDUSTRIAL := "res://scenes/environment/industrial/%s.tscn"
const LOOKS := "res://resources/environments/underwater/%s.tres"
const FOLDER := "res://assets/levels/abyss"

const FLOOR := -120.0
const BOSS_HEIGHT := 9.0
## The bowl from above: its middle, and how far out its walls begin.
const MIDDLE := Vector2(0, -17)
const BOWL := 64.0
const PILLAR_RING := 26.0
## The way down, as points on the trench floor.
const ROUTE: Array[Vector3] = [
	Vector3(0, -40, 196), Vector3(2, -42, 180), Vector3(12, -54, 152), Vector3(-8, -70, 120), Vector3(-6, -84, 92),
	Vector3(0, -95, 66), Vector3(0, -97, 50)]
## A side pocket in the west wall.
const POCKET: Array[Vector3] = [Vector3(-8, -76, 108), Vector3(-34, -75, 116)]
const GLOW := Color(0.25, 0.9, 1.0)

var level: LevelBuilder
var ground: HeightField
var rock := load("res://resources/materials/terrain_abyss.tres") as Material


func build() -> void:
	var root := LevelRoot.new()
	root.name = "Abyss"
	level = LevelBuilder.new(root, 23)
	_sculpt()
	print("ground triangles ", ground.build(level, level.folder("Ground"), rock, FOLDER + "/ground", "rock"))
	_water_and_light()
	_trench()
	_wreck()
	_vents()
	_bones()
	_gate()
	_shrine()
	_bowl()
	_pillars()
	_boss()
	_currents()
	_growth()
	level.standard(&"abyss", Vector3(0, -30, 186), 0.0)
	root.music = &"mus_underwater"
	root.ambience = &"amb_abyss"
	root.fall_limit = -400.0
	level.verify()
	level.save("res://scenes/levels/abyss/abyss.tscn")
	root.free()


static func _yaw(from: Vector2, to: Vector2) -> float:
	return rad_to_deg(atan2(from.x - to.x, from.y - to.y))


## Nearest place on a way: x is the distance to it, y its floor height.
static func _along(way: Array[Vector3], place: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i in way.size() - 1:
		var a := Vector2(way[i].x, way[i].z)
		var b := Vector2(way[i + 1].x, way[i + 1].z)
		var t := clampf((place - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var distance := place.distance_to(a.lerp(b, t))
		if distance < best.x:
			best = Vector2(distance, lerpf(way[i].y, way[i + 1].y, t))
	return best


## The middle of the trench at a given z.
static func _route_at(z: float) -> Vector3:
	for i in ROUTE.size() - 1:
		if z <= ROUTE[i].z and z >= ROUTE[i + 1].z:
			return ROUTE[i].lerp(ROUTE[i + 1], (ROUTE[i].z - z) / (ROUTE[i].z - ROUTE[i + 1].z))
	return ROUTE[0] if z > ROUTE[0].z else ROUTE[-1]


## A place in the bowl: an angle from the entrance, and how far out.
static func _round(angle: float, out: float) -> Vector2:
	return MIDDLE + Vector2(sin(angle), cos(angle)) * out


static func _above(place: Vector2, height: float) -> Vector3:
	return Vector3(place.x, height, place.y)


# --- Ground ---

func _sculpt() -> void:
	ground = HeightField.new(Rect2(-102, -119, 204, 347), -8.0, 31)
	var noise := ground.noise
	ground.sculpt(func(place: Vector2, _height: float) -> float:
		var wander := noise.get_noise_2dv(place * 2.4)
		var ledges := noise.get_noise_2dv(place * 5.0 + Vector2(70, 0))
		var bumps := noise.get_noise_2dv(place * 3.5 + Vector2(0, 90)) * 1.6
		var way := _along(ROUTE, place)
		var trench := way.y + bumps + _wall(way.x + wander * 6.0, 14.0, 10.0, 46.0, ledges)
		var side := _along(POCKET, place)
		trench = minf(trench, side.y + bumps * 0.6 + _wall(side.x + wander * 3.0, 5.5, 9.0, 46.0, ledges))
		var out := place.distance_to(MIDDLE)
		var rim := out + wander * 4.0 * smoothstep(BOWL - 9.0, BOWL + 1.0, out)
		var bowl := FLOOR + bumps * 0.35 * smoothstep(14.0, 55.0, out) + _wall(rim, BOWL, 6.0, 22.0, ledges) + _wall(rim, BOWL + 13.0, 7.0, 32.0, ledges)
		bowl += maxf(out - BOWL - 15.0, 0.0) * 1.3
		# Bare rock shows through the silt in patches.
		ground.paint[ground._index(place)].r = 0.8 * smoothstep(0.05, 0.3, noise.get_noise_2dv(place * 4.0 + Vector2(500, 0)))
		return minf(_blend_lower(trench, bowl, 7.0), -4.0))


## The lower of two heights, with the ridge between them rounded off.
static func _blend_lower(a: float, b: float, reach: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / reach, 0.0, 1.0)
	return lerpf(b, a, h) - reach * h * (1.0 - h)


## Height of a rough, terraced wall that begins at [param start].
static func _wall(distance: float, start: float, run: float, top: float, ledges: float) -> float:
	var t := clampf((distance - start) / run, 0.0, 1.0)
	var steps := 4.0
	var terraced := (floorf(t * steps) + smoothstep(0.25, 0.85, fposmod(t * steps, 1.0))) / steps if t < 1.0 else 1.0
	return lerpf(t, terraced, clampf(0.55 + ledges, 0.0, 0.9)) * top


# --- Setting ---

func _water_and_light() -> void:
	var light := level.scene("res://scenes/environment/lighting/abyss.tscn", level.root, Vector3.ZERO, 0.0, 1.0, "Lighting") as LevelLighting
	light.sun_heading = 24.0
	light.sun_elevation = 68.0
	var sea := WaterRegion.new()
	sea.size = Vector2(900, 900)
	sea.depth = 420.0
	sea.sea_state = load("res://resources/environments/sea/swell.tres")
	sea.underwater_look = load(LOOKS % "abyss")
	sea.material = load("res://resources/materials/water_surface.tres")
	level.add(sea, level.root, "Water")
	var deep := UnderwaterZone.new()
	deep.position = Vector3(0, -98, -21)
	deep.size = Vector3(190, 60, 160)
	deep.look = load(LOOKS % "abyss_arena")
	level.add(deep, level.folder("Arena"), "Look")


func _trench() -> void:
	var walls := level.folder("Descent/Walls")
	var number := 0
	for z: float in [192.0, 168.0, 144.0, 120.0, 98.0, 76.0]:
		var middle := _route_at(z)
		for side: float in [-1.0, 1.0]:
			number += 1
			var away := 20.5 + level.random.randf_range(-1.0, 2.0)
			var place := Vector2(middle.x + side * away, z + side * 5.0)
			if _along(POCKET, place).x < 20.0:
				continue
			_large(level.scene(ABYSS % "trench_wall", walls, Vector3(place.x, middle.y - 7.0, place.y), _yaw(place, Vector2(middle.x, z)) + level.random.randf_range(-9, 9), level.random.randf_range(0.92, 1.12)), 130.0)
	_large(level.scene(ABYSS % "trench_wall", walls, Vector3(2, -47, 214), 0, 1.0), 130.0)
	# Loose rock along both sides of the floor.
	for i in 34:
		var z := level.random.randf_range(60, 196)
		var middle := _route_at(z)
		var side := -1.0 if i % 2 else 1.0
		var x := middle.x + side * level.random.randf_range(10.5, 14.5)
		var kind := "abyss_boulder" if i % 3 == 0 else "rubble_drift"
		_large(level.scene(ABYSS % kind, walls, ground.on_ground(x, z, -0.5), level.random.randf() * 360.0, level.random.randf_range(0.7, 1.5)), 80.0, true)


## The bow of the Resolute, wedged across the trench. The way on leads under it.
func _wreck() -> void:
	var wreck := level.folder("Descent/Wreck")
	level.scene(INDUSTRIAL % "ship_bow_wreck", wreck, Vector3(20, -46, 156), 62, 1.0, "Bow", Vector3(-0.22, 0, 0.30))
	for entry: Array in [["hull_shard_a", 4, 162, 30, 2.4], ["hull_shard_b", 9, 143, 100, 2.0], ["hull_shard_c", 0, 150, 200, 1.8], ["hull_shard_b", 2, 131, 20, 1.5], ["hull_shard_a", -4, 172, 140, 1.4], ["hull_shard_c", 12, 134, 300, 2.3], ["hull_shard_a", -12, 126, 250, 1.6]]:
		level.scene(ABYSS % entry[0], wreck, ground.on_ground(entry[1], entry[2], 0.35), entry[3], entry[4], "", Vector3(level.random.randf_range(-0.4, 0.4), 0, level.random.randf_range(-0.4, 0.4)) + Vector3(-PI * 0.5, 0, 0))
	for entry: Array in [["container_a", -5, 159, 25, 0.35], ["container_c", 1, 137, 110, -0.25]]:
		level.scene(INDUSTRIAL % entry[0], wreck, ground.on_ground(entry[1], entry[2], -0.5), entry[3], 1.0, "", Vector3(0.15, 0, entry[4]))
	# The ship's last lamps still burn.
	level.light(wreck, Vector3(12, -48, 148), Color(1.0, 0.62, 0.3), 5.0, 16.0)
	level.light(wreck, Vector3(2, -44, 160), GLOW, 2.5, 18.0)


func _vents() -> void:
	var vents := level.folder("Descent/Vents")
	for entry: Array in [["a", -15, 134, 1.5], ["b", -11, 130.5, 1.4], ["a", -18, 127, 1.1], ["b", 2.5, 113, 1.5], ["a", 5.5, 109, 1.6], ["b", 7, 115, 1.1], ["a", -13, 84, 1.3], ["b", 6, 80, 1.4]]:
		level.scene(ABYSS % ("vent_chimney_" + entry[0]), vents, ground.on_ground(entry[1], entry[2], -0.4), level.random.randf() * 360.0, entry[3])


## A leviathan that died here long ago. The way down runs through its ribs.
func _bones() -> void:
	var bones := level.folder("Descent/Bones")
	for i in 7:
		var z := 101.0 - i * 4.0
		var middle := _route_at(z)
		var size: float = [1.15, 1.4, 1.55, 1.6, 1.5, 1.35, 1.1][i]
		for side: float in [-1.0, 1.0]:
			if i == 4 and side > 0.0:
				continue
			var at := Vector3(middle.x + side * 5.6 * size, ground.height_at(Vector2(middle.x + side * 5.6 * size, z)) - 0.8, z)
			level.scene(ABYSS % ("giant_rib_a" if i % 2 else "giant_rib_b"), bones, at, (0.0 if side < 0.0 else 180.0) + level.random.randf_range(-7, 7), size, "", Vector3(0, 0, side * level.random.randf_range(-0.05, 0.08)))
		if i % 2 == 0:
			level.scene(ABYSS % "giant_vertebra", bones, ground.on_ground(middle.x + level.random.randf_range(-1.5, 1.5), z, -0.5), level.random.randf_range(-25, 25), 1.3)
	level.scene(ABYSS % "giant_skull", bones, ground.on_ground(-13.5, 106, -0.4), 200, 1.7)


## Two old columns mark the edge; from between them the Crown is in view.
func _gate() -> void:
	var gate := level.folder("Descent/Gate")
	for side: float in [-1.0, 1.0]:
		level.scene(ABYSS % "ancient_column", gate, ground.on_ground(side * 10.0, 60, -0.9), 20 * side, 1.0, "", Vector3(0, 0, side * 0.05))
		level.light(gate, ground.on_ground(side * 8.0, 61, 3.4), GLOW, 3.0, 11.0)
	level.scene(ABYSS % "ancient_column_broken", gate, ground.on_ground(-10.5, 69, -0.6), 40)
	level.scene(ABYSS % "ancient_column_broken", gate, ground.on_ground(10.5, 70, -0.8), 100, 0.9)
	level.zone("Zones/ArenaEdge", Vector3(0, -88, 62), Vector3(44, 34, 10))
	level.checkpoint(&"descent", 0, Vector3(0, -30, 186), 0.0)
	level.checkpoint(&"arena", 1, Vector3(0, -90, 66), 0.0)
	level.checkpoint(&"boss", 2, Vector3(0, FLOOR + 9.0, 36), 0.0)
	var pickups := level.folder("Pickups")
	level.scene("res://scenes/pickups/health_pickup.tscn", pickups, ground.on_ground(-4, 70, 1.6), 0, 1, "HealthGate")
	level.scene("res://scenes/pickups/stamina_pickup.tscn", pickups, ground.on_ground(4, 70, 1.6), 0, 1, "StaminaGate")
	level.scene("res://scenes/pickups/health_pickup.tscn", pickups, ground.on_ground(-4, 121, 2.0), 0, 1, "HealthVents")
	_collectible(&"abyss_1", ground.on_ground(14, 160, 1.6))
	_collectible(&"abyss_2", ground.on_ground(POCKET[1].x, POCKET[1].z, 1.8))


func _collectible(id: StringName, at: Vector3) -> void:
	var made := level.scene("res://scenes/pickups/collectible.tscn", level.folder("Pickups"), at, 0, 1, String(id).to_pascal_case())
	made.set("collectible_id", id)


# --- Arena ---

## The oldest of the shrines, just inside the bowl. It holds the last ability.
func _shrine() -> void:
	const REEF := "res://scenes/environment/reef/%s.tscn"
	var place := Vector2(0, 33)
	var shrine := AbilityShrine.new()
	shrine.prompt = "Touch the shrine"
	shrine.enabled = false
	shrine.ability = &"leviathan_surge"
	shrine.reach = 5.0
	shrine.position = ground.on_ground(place.x, place.y, 1.6)
	level.add(shrine, level.folder("Arena"), "Shrine")
	level.scene(REEF % "resonance_shrine_base", shrine, Vector3(0, -1.6, 0), 0, 1.25, "Base")
	var core := level.add(Node3D.new(), shrine, "Core") as Node3D
	core.position.y = 1.3
	level.scene(REEF % "crystal_medium", core, Vector3(0, -0.4, 0), 30, 1.5)
	level.light(core, Vector3(0, 0.5, 0), GLOW, 7.0, 20.0)
	shrine.glow = core
	for side: float in [-1.0, 1.0]:
		level.scene(ABYSS % "ancient_column_broken", level.folder("Arena/ShrineStones"), ground.on_ground(place.x + side * 6.5, place.y + 2.0, -0.6), 30.0 * side, 0.85)


func _bowl() -> void:
	var cliffs := level.folder("Arena/Cliffs")
	for i in 16:
		var angle := TAU * (i + 1.0) / 18.0 + PI / 18.0
		_cliff(cliffs, angle, BOWL + 3.5, FLOOR - 1.5, level.random.randf_range(1.05, 1.2), i)
	for i in 14:
		var angle := TAU * (i + 1.35) / 16.0 + PI / 18.0
		_cliff(cliffs, angle, BOWL + 11.5, FLOOR + 19.0, level.random.randf_range(1.35, 1.6), i + 1)
	for i in 42:
		var place := _round(level.random.randf_range(0.36, TAU - 0.36), BOWL - level.random.randf_range(1.0, 3.5))
		var out := (place - MIDDLE).angle_to(Vector2.DOWN)
		level.scene(ABYSS % ("abyss_boulder" if i % 4 == 0 else "rubble_drift"), cliffs, ground.on_ground(place.x, place.y, -0.5), rad_to_deg(out) + level.random.randf_range(-20, 20), level.random.randf_range(0.8, 1.5))
	# Relics at the foot of the cliffs: angle, distance from the wall, size.
	for entry: Array in [["ancient_column", 62.0, 1.1, 1.15], ["ancient_column_broken", 74.0, 1.6, 1.1], ["ancient_column", 118.0, 0.6, 1.2], ["ancient_column_broken", -58.0, 1.6, 1.2], ["ancient_column", -84.0, 0.6, 1.15], ["ancient_column", -140.0, 0.6, 1.2], ["ancient_column_broken", 160.0, 1.1, 1.1], ["ancient_column", -160.0, 0.8, 1.2], ["ancient_column_broken", 138.0, 1.4, 1.15]]:
		var place := _round(deg_to_rad(entry[1]), BOWL - entry[2])
		level.scene(ABYSS % entry[0], cliffs, ground.on_ground(place.x, place.y, -0.6), entry[1], entry[3], "", Vector3(level.random.randf_range(-0.08, 0.08), 0, level.random.randf_range(-0.08, 0.08)))
	for entry: Array in [["a", 100.0, 0.6, 1.5], ["b", 103.0, 1.8, 1.4], ["a", -112.0, 0.6, 1.6], ["b", -108.0, 1.6, 1.3], ["a", 178.0, 0.1, 1.7], ["b", -178.0, 1.6, 1.4]]:
		var place := _round(deg_to_rad(entry[1]), BOWL - entry[2])
		level.scene(ABYSS % ("vent_chimney_" + entry[0]), cliffs, ground.on_ground(place.x, place.y, -0.4), entry[1], entry[3])


func _cliff(parent: Node3D, angle: float, out: float, height: float, size: float, number: int) -> void:
	_large(level.scene(ABYSS % ("bowl_cliff_a" if number % 2 else "bowl_cliff_b"), parent, _above(_round(angle, out), height), rad_to_deg(angle) + level.random.randf_range(-6, 6), size), 210.0)


## Big pieces fade into the dark at [param reach]. The ground under them already
## throws their shadow, so they need none of their own.
func _large(piece: Node3D, reach: float, shadows: bool = false) -> void:
	level.root.set_editable_instance(piece, true)
	for view: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		view.visibility_range_end = reach
		view.visibility_range_end_margin = 12.0
		view.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not shadows:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pillars() -> void:
	var ring := level.folder("Arena/Pillars")
	for i in 6:
		var angle := TAU * (i + 0.5) / 6.0
		var kind: String = ["rock_pillar_a", "rock_pillar_b", "rock_pillar_c"][i % 3]
		var pillar := level.scene(ABYSS % kind, ring, _above(_round(angle, PILLAR_RING), FLOOR - 1.0), i * 67.0, 1.15, "Pillar%d" % (i + 1))
		pillar.add_to_group(&"boss_pillar", true)
	var lights := level.folder("Arena/Lights")
	# Blue from above: the key light that keeps every outline clear.
	var key := SpotLight3D.new()
	key.position = _above(MIDDLE, FLOOR + 58.0) + Vector3(0, 0, 6)
	key.rotation.x = -PI * 0.5
	key.light_color = Color(0.5, 0.8, 1.0)
	key.light_energy = 14.0
	key.spot_range = 92.0
	key.spot_angle = 48.0
	key.spot_angle_attenuation = 0.8
	key.spot_attenuation = 0.6
	level.add(key, lights, "Key")
	# And from behind the pillars, so they stand out against the cliffs.
	for i in 8:
		level.light(lights, _above(_round(TAU * i / 8.0, BOWL - 9.0), FLOOR + 10.0), Color(0.16, 0.5, 0.85), 5.5, 30.0)
	# Paving far older than Meridian, half lost in the silt.
	for i in 15:
		var angle := TAU * i / 15.0 + 0.2
		var place := _round(angle, [8.5, 13.5, 18.5][i % 3])
		var slab := level.scene("res://scenes/environment/reef/ruin_floor.tscn", level.folder("Arena/Paving"), ground.on_ground(place.x, place.y, 0.02), rad_to_deg(angle), 1.0, "", Vector3(level.random.randf_range(-0.03, 0.03), 0, level.random.randf_range(-0.03, 0.03)))
		_large(slab, 100.0)
		(slab.get_node("Mesh") as MeshInstance3D).material_override = load("res://resources/materials/abyss_stone.tres")
	var pickups := level.folder("Pickups")
	for i in 4:
		level.scene("res://scenes/pickups/health_pickup.tscn", pickups, _above(_round(TAU * (i + 0.5) / 4.0, 44.0), FLOOR + 2.0), 0, 1, "HealthArena%d" % (i + 1))
	for i in 2:
		level.scene("res://scenes/pickups/stamina_pickup.tscn", pickups, _above(_round(TAU * (i + 0.5) / 2.0, 44.0), FLOOR + 2.0), 0, 1, "StaminaArena%d" % (i + 1))


func _boss() -> void:
	var middle := Marker3D.new()
	middle.position = _above(MIDDLE, FLOOR)
	level.add(middle, level.root, "ArenaCentre")
	var boss := level.scene("res://scenes/enemies/boss/sovereign.tscn", level.root, _above(MIDDLE, FLOOR + BOSS_HEIGHT), 180.0, 1.0, "Boss") as Sovereign
	boss.arena = middle
	# Between the pillars and the cliffs.
	boss.circle_radius = 45.5
	boss.arena_radius = BOWL - 11.0
	boss.wall_radius = BOWL - 2.5
	# Wider water, longer strokes: it crosses the bowl as quickly as it did a smaller one.
	boss.circle_speed = 12.0
	boss.lunge_speed = 37.0
	var fight := BossEncounter.new()
	fight.position = _above(MIDDLE, FLOOR + BOSS_HEIGHT)
	fight.boss = boss
	level.add(fight, level.root, "Fight")
	fight.barriers = [_barrier()]
	# Its chains: each from an anchor to where it holds the creature, which faces +Z.
	var chains := SovereignChains.new()
	chains.position = _above(MIDDLE, FLOOR)
	chains.encounter = fight
	chains.link = load("res://assets/environments/abyss/chain_link.res")
	var top := BOSS_HEIGHT
	for side: float in [-1.0, 1.0]:
		for entry: Array in [
			[Vector3(13.5, 1.1, 14), [Vector3(3.2, top + 0.4, 5.2)]],
			[Vector3(15, 1.1, 1), [Vector3(3.3, top - 0.8, 5.4)]],
			[Vector3(9, 1.1, -6), [Vector3(2.7, top + 0.6, -5.4), Vector3(1.5, top + 2.0, -5.4), Vector3(0.0, top + 2.5, -5.4)]],
			[Vector3(7, 1.1, -14), [Vector3(1.6, top + 0.5, -10), Vector3(0.0, top + 1.6, -10)]]]:
			var anchor := (entry[0] as Vector3) * Vector3(side, 1, 1)
			var path := PackedVector3Array([anchor])
			for point: Vector3 in entry[1]:
				path.append(point * Vector3(side, 1, 1))
			chains.paths.append(path)
			level.scene(ABYSS % "chain_anchor", level.folder("Arena/Anchors"), ground.on_ground(MIDDLE.x + anchor.x, MIDDLE.y + anchor.z, 0.05), _yaw(Vector2(anchor.x, anchor.z), Vector2(path[1].x, path[1].z)) + 90.0)
	level.add(chains, level.root, "Chains")


## During the fight the water in the trench runs down into the bowl.
func _barrier() -> Node3D:
	var barrier := level.add(Node3D.new(), level.root.get_node("Fight"), "Barrier") as Node3D
	barrier.position = -_above(MIDDLE, FLOOR + BOSS_HEIGHT)
	for z: float in [52.0, 78.0, 106.0]:
		var here := _route_at(z + 13.0)
		var pull := CurrentZone.new()
		pull.position = Vector3(here.x, here.y + 16.0, z + (6.0 if z < 60.0 else 13.0))
		pull.rotation.x = -0.35
		pull.strength = 60.0
		level.add(pull, barrier, "Pull")
		level.add(level.box_shape(Vector3(60, 46, 16 if z < 60.0 else 30)), pull, "Shape")
	var veil := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2(46, 40)
	sheet.subdivide_width = 24
	veil.mesh = sheet
	veil.material_override = load("res://resources/materials/effects/resonance_veil.tres")
	veil.position = Vector3(0, -86, 47)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add(veil, barrier, "Veil")
	return barrier


# --- Edges ---

## The weight of the sea: above the trench and the bowl the water sinks, so
## nobody leaves over the top.
func _currents() -> void:
	var edges := level.folder("Edges")
	var z := 206.0
	while z > 58.0:
		var ceiling := _route_at(z - 7.0).y + (30.0 if z > 90.0 else 25.0)
		_sinking(edges, Vector3(0, ceiling, z - 7.0), Vector3(204, 0, 14))
		z -= 14.0
	# Behind the start the rock has cracks to get caught in, so stop short of it.
	level.blocker(edges, Vector3(0, -30, 207.5), Vector3(204, 80, 1.0), 0.0, "rock", "Back")
	_sinking(edges, Vector3(0, FLOOR + 42.0, -33.5), Vector3(204, 0, 171))


func _sinking(parent: Node3D, base: Vector3, size: Vector3) -> void:
	var current := CurrentZone.new()
	size.y = 10.0 - base.y
	current.position = base + Vector3.UP * size.y * 0.5
	current.rotation.x = -PI * 0.5
	current.strength = 70.0
	level.add(current, parent, "Sinking")
	# The zone flows along its own -Z, so its depth and height swap.
	level.add(level.box_shape(Vector3(size.x, size.z, size.y)), current, "Shape")


# --- Growth ---

func _mesh_of(path: String) -> Mesh:
	var node := (load(path) as PackedScene).instantiate()
	var mesh := (node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	node.free()
	return mesh


## Glowing stalks in clusters: thick beside the way down, and round the rim of the bowl.
func _growth() -> void:
	var growth := level.folder("Growth")
	var places := {"glow_stalks_a": [] as Array[Transform3D], "glow_stalks_b": [] as Array[Transform3D]}
	var clusters: Array[Vector2] = []
	var z := 192.0
	var side := 1.0
	while z > 58.0:
		var middle := _route_at(z)
		clusters.append(Vector2(middle.x + side * level.random.randf_range(6.0, 9.0), z))
		side = -side
		z -= 6.5
	for i in 3:
		clusters.append(Vector2(-22.0 - i * 5.0, 111.5 + i * 2.0))
	for i in 24:
		var angle := TAU * (i + level.random.randf() * 0.6) / 24.0
		if absf(angle_difference(angle, 0.0)) > 0.25:
			clusters.append(_round(angle, BOWL - level.random.randf_range(5.0, 11.0)))
	for number in clusters.size():
		var center := clusters[number]
		for i in level.random.randi_range(6, 11):
			var place := center + Vector2.from_angle(level.random.randf() * TAU) * level.random.randf_range(0.2, 2.8)
			if ground.normal_at(place).y < 0.75:
				continue
			var turned := Basis(Vector3.UP, level.random.randf() * TAU).scaled(Vector3.ONE * level.random.randf_range(0.6, 1.7))
			(places["glow_stalks_a" if i % 2 else "glow_stalks_b"] as Array[Transform3D]).append(Transform3D(turned, ground.on_ground(place.x, place.y, -0.05)))
		if number % 2 == 0:
			level.light(growth, ground.on_ground(center.x, center.y, 1.6), GLOW, 1.8, 8.0)
	for piece: String in places:
		level.scatter(growth, _mesh_of(ABYSS % piece), null, places[piece], "Stalks", 90.0, false, 30.0)
	# Loose stones, thickest at the foot of the walls.
	var stones: Array[Transform3D] = []
	while stones.size() < 1000:
		var place := Vector2(level.random.randf_range(-65, 65), level.random.randf_range(-82, 198))
		var share := 0.0
		if place.y < 48.0:
			var out := place.distance_to(MIDDLE)
			share = smoothstep(8.0, BOWL - 3.0, out) * float(out < BOWL)
		else:
			share = smoothstep(3.0, 13.0, _along(ROUTE, place).x) * float(_along(ROUTE, place).x < 14.0)
		if level.random.randf() > share * share or ground.normal_at(place).y < 0.7:
			continue
		var turned := Basis.from_euler(Vector3(level.random.randf(), level.random.randf() * TAU, level.random.randf())).scaled(Vector3.ONE * level.random.randf_range(0.05, 0.24))
		stones.append(Transform3D(turned, ground.on_ground(place.x, place.y, -0.1 * turned.get_scale().y)))
	level.scatter(growth, _mesh_of(ABYSS % "abyss_boulder"), null, stones, "Stones", 45.0, false, 24.0)
