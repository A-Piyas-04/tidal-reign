extends Node
## Puts the hero into a real level, plays effects round them and saves one sheet of pictures, taken from
## the game's own camera distance. Times are seconds of play; the sheet has a row for every camera.
##
## python tools/gd.py window --fixed-fps 60 --resolution 1920x1080 res://tests/fx_stage.tscn -- --level=island
##   --spot=x,y,z,yaw --play=vortex --at=0.1,0.6,3 --cams=back,side,outside,high --foes=3 --out=F:/.../name [--cost=1]
##
## y may be "ground" or "sea". Shows: vortex, vortex_end (closes after 1.5 s), swing0 to swing4, combo, shield, shot,
## tendril, surf, surf_land, or the id of any one-shot effect. --cost=1 measures the graphics card with and without.

const CELL := Vector2i(960, 540)

var options := {"level": "island", "spot": "-44,ground,123,0", "play": "vortex", "at": "0.1,0.6,3", "cams": "back", "foes": "0", "out": "", "quality": "2", "pose": "", "turn": "0", "speed": "0", "columns": "2"}
var hero: Node3D
var body: CharacterVisual
var camera: Camera3D
var level: Node3D
var time: float = 0.0
var under: bool = false
var state: MovementState.Id = MovementState.Id.GROUND
var effect: Node3D
var ended: bool = false
var swings: Array[float] = []
var speed: float = 0.0
var on_sea: bool = false


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Settings._values[&"quality"] = int(options.quality)
	Display.apply()
	if (options.level as String).begins_with("plain"):
		_build_plain()
	else:
		_load_level()
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.far = 3000.0
	camera.near = 0.08
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	await _place_hero()
	for i in 40:
		await get_tree().physics_frame
	_look("back")
	for i in 20:
		await get_tree().process_frame
	if options.has("cost"):
		if options.cost == "parts":
			await _measure_parts()
		else:
			await _measure()
		get_tree().quit()
		return
	await _film()
	get_tree().quit()


func _load_level() -> void:
	level = (load("res://scenes/levels/%s/%s.tscn" % [options.level, options.level]) as PackedScene).instantiate()
	level.get_node("Mission").free()
	level.set("mission", null)
	add_child(level)
	level.get_node("GameUi").hide()
	for child in level.get_node("GameUi").find_children("*", "Control", true, false):
		(child as Control).hide()
	level.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	(level.get_node("Player") as Node3D).hide()
	(level.get_node("CameraRig") as Node).process_mode = Node.PROCESS_MODE_DISABLED


## A quick stand-in for a level: "plain" is a sunny shore with land where z > 0, "plain_storm" the same at
## night, "plain_hall" a dark room. The sea lies at 0 and the ground at 0.4, falling to -14 where z < -2.
func _build_plain() -> void:
	level = Node3D.new()
	add_child(level)
	var mood: String = {"plain_storm": "storm_night", "plain_hall": "interior_facility"}.get(options.level, "sunrise_clearing")
	level.add_child((load("res://scenes/environment/lighting/%s.tscn" % mood) as PackedScene).instantiate())
	level.add_child((load("res://scenes/levels/water_region.tscn") as PackedScene).instantiate())
	_slab(Vector3(120, 20, 60), Vector3(0, -9.6, 32), "rock" if options.level != "plain" else "sand")
	_slab(Vector3(400, 2, 400), Vector3(0, -15, 0), "sand")
	if options.level == "plain_hall":
		for side: float in [-1.0, 1.0]:
			_slab(Vector3(1, 8, 60), Vector3(side * 9.0, 4.4, 32), "rock")
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(side * 5.0, 4.0, 20.0 + side * 5.0)
			lamp.omni_range = 14.0
			lamp.light_energy = 3.0
			level.add_child(lamp)


func _slab(size: Vector3, at: Vector3, kind: String) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	var view := MeshInstance3D.new()
	view.mesh = BoxMesh.new()
	(view.mesh as BoxMesh).size = size
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.55, 0.45, 0.32) if kind == "sand" else Color(0.16, 0.18, 0.2)
	look.roughness = 0.8
	view.material_override = look
	body.add_child(view)
	body.position = at
	level.add_child(body)


func _place_hero() -> void:
	hero = Node3D.new()
	add_child(hero)
	hero.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var parts := (options.spot as String).split(",")
	hero.position = Vector3(float(parts[0]), 0.0, float(parts[2]))
	hero.rotation.y = deg_to_rad(float(parts[3]))
	# Let the level put its bodies in place first.
	for i in 4:
		await get_tree().physics_frame
	hero.position.y = _height(parts[1], hero.position)
	on_sea = parts[1] == "sea"
	speed = float(options.speed)
	body = (load("res://scenes/player/hero_female_visual.tscn") as PackedScene).instantiate()
	hero.add_child(body)
	body.position.y = 0.9
	under = WaterRegion.depth_at(hero.position + Vector3.UP) > 0.0
	state = MovementState.Id.UNDERWATER if under else (MovementState.Id.SURF if speed > 0.0 else MovementState.Id.GROUND)
	for i in int(options.foes):
		var kind := "razorfin" if under else "operative"
		var foe := (load("res://scenes/enemies/%s_visual.tscn" % kind) as PackedScene).instantiate() as Node3D
		add_child(foe)
		foe.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var out: Vector3 = [Vector3(-2.6, 0, -5.0), Vector3(3.4, 0, -7.0), Vector3(0.6, 0, -9.0), Vector3(6, 0, 1)][i % 4]
		foe.global_position = hero.to_global(out)
		foe.global_position.y = _height(parts[1], foe.global_position) + (1.0 if under else 0.9)
		foe.look_at(Vector3(hero.position.x, foe.global_position.y, hero.position.z))
	set_physics_process(true)


func _height(text: String, at: Vector3) -> float:
	if text == "sea":
		return WaterRegion.depth_at(Vector3(at.x, 0, at.z))
	if text != "ground":
		return float(text)
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, 30, at.z), Vector3(at.x, -30, at.z), 1)
	var found := get_viewport().get_world_3d().direct_space_state.intersect_ray(query)
	return found["position"].y if found else 0.0


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	hero.rotation.y += deg_to_rad(float(options.turn)) * delta
	var velocity := -hero.basis.z * speed
	hero.position += velocity * delta
	if on_sea:
		hero.position.y = WaterRegion.depth_at(Vector3(hero.position.x, 0, hero.position.z))
	body.set_motion(state, velocity, speed > 9.0, delta)


func _process(delta: float) -> void:
	time += delta
	if effect is VortexEffect and is_instance_valid(effect):
		effect.global_position = hero.global_position
	if options.play == "vortex_end" and time > 1.5 and not ended and is_instance_valid(effect):
		ended = true
		(effect as VortexEffect).finish()
	while not swings.is_empty() and time >= swings[0]:
		swings.pop_front()
		_swing(5 - swings.size() - 1)


func _swing(index: int) -> void:
	if is_instance_valid(effect):
		effect.queue_free()
	effect = EffectLibrary.create(&"water_blade_trail")
	hero.add_child(effect)
	(effect as BladeTrailEffect).swing(index, [0.28, 0.28, 0.29, 0.40, 0.50][index])
	for part in effect.find_children("%s*" % options.get("hide", "none"), "MeshInstance3D", true, false):
		(part as Node3D).visible = false
	body.play_action(StringName("blade_%d" % (index + 1)))
	if index == 4:
		await get_tree().create_timer(0.46).timeout
		if is_instance_valid(hero):
			Fx.spawn(&"blade_finish", hero.to_global(Vector3(0, 0, -1.6)))


func _begin() -> void:
	time = 0.0
	ended = false
	if is_instance_valid(effect):
		effect.queue_free()
	effect = null
	var play: String = options.play
	if options.pose != "":
		body.play_action(StringName(options.pose))
	if play.begins_with("vortex") and play != "vortex_burst":
		effect = EffectLibrary.create(&"water_vortex")
		add_child(effect)
		effect.global_position = hero.global_position
		(effect as VortexEffect).set_radius(11.0)
		body.play_action(&"vortex_cast")
	elif play == "combo":
		swings = [0.0, 0.42, 0.84, 1.3, 1.9]
	elif play.begins_with("swing"):
		_swing(int(play.trim_prefix("swing")))
	elif play == "shield":
		effect = EffectLibrary.create(&"water_shield")
		hero.add_child(effect)
		effect.position.y = 0.95
		body.play_action(&"shield_start")
	elif play == "shot":
		effect = EffectLibrary.create(&"hydro_shot_projectile")
		hero.add_child(effect)
		effect.position = Vector3(0.6, 1.2, -1.5)
	elif play == "tendril":
		effect = EffectLibrary.create(&"water_tendril")
		add_child(effect)
		(effect as TendrilEffect).set_endpoints(hero.to_global(Vector3(0.3, 1.3, -0.4)), hero.to_global(Vector3(1.0, 1.9, -5.5)))
	elif play == "surf" or play == "surf_land":
		effect = EffectLibrary.create(&"surf_wake")
		hero.add_child(effect)
		if play == "surf_land":
			effect.call(&"burst", 1.0)
			Fx.spawn(&"surf_land", hero.global_position)
	elif play != "none":
		var at := hero.global_position + Vector3.UP * float(options.get("lift", "0"))
		var up := hero.basis * Vector3(0.86, 0.5, 0.0) if options.has("sideways") else Vector3.UP
		var shown := Fx.spawn(StringName(play), at + (-hero.basis.z) * float(options.get("ahead", "0")), up, float(options.get("scale", "1"))) as Node
		if options.has("only") and shown:
			for part in shown.get_children():
				# "Drops,Foam" keeps those parts; "-Foam" keeps all others.
				var named := Array((options.only as String).trim_prefix("-").split(",")).any(func(start: String) -> bool: return part.name.begins_with(start))
				if named == (options.only as String).begins_with("-"):
					part.set(&"wanted", false)
					part.set(&"visible", false)
				else:
					print(part.name, " ", part.get("visible"), " ", part.get("emitting"), " ", part.get("amount"))


func _look(kind: String) -> void:
	var focus := hero.global_position + Vector3.UP * (1.0 if under else 1.5)
	var yaw := hero.rotation.y
	var pitch := deg_to_rad(-14.0)
	var away := 5.0
	match kind:
		"far": away = 6.6
		"side": yaw += PI * 0.5
		"front": yaw += PI * 0.9
		"high": pitch = deg_to_rad(-55.0); away = 9.0
		"low": pitch = deg_to_rad(12.0)
		"outside": yaw += 0.6; pitch = deg_to_rad(-12.0); away = 24.0
		"up": pitch = deg_to_rad(38.0); away = 2.5
	camera.global_position = focus + Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, away)
	var surface := WaterRegion.depth_at(camera.global_position)
	if surface != -INF:
		if under and surface < 0.45:
			camera.global_position.y += surface - 0.45
		elif not under and surface > -0.45:
			camera.global_position.y += surface + 0.45
	camera.look_at(focus)
	camera.environment = load("res://resources/environments/underwater.tres") if under else null


func _film() -> void:
	var moments := Array((options.at as String).split(",")).map(func(text: String) -> float: return float(text))
	var cams := (options.cams as String).split(",")
	var pictures: Array[Image] = []
	_begin()
	for moment: float in moments:
		while time < moment:
			_look(cams[0])
			await get_tree().process_frame
		Engine.time_scale = 0.0
		for each in cams:
			_look(each)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			picture.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			picture.convert(Image.FORMAT_RGB8)
			pictures.append(picture)
		Engine.time_scale = 1.0
	var columns := cams.size() if cams.size() > 1 else mini(int(options.columns), pictures.size())
	var sheet := Image.create(CELL.x * columns, CELL.y * ceili(float(pictures.size()) / columns), false, Image.FORMAT_RGB8)
	for i in pictures.size():
		sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	sheet.save_jpg(options.out + ".jpg", 0.9)
	print("filmed ", options.out)


## Turns the effect on and off several times, because other programs share the card.
func _measure() -> void:
	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var sums := [0.0, 0.0]
	for i in 8:
		var shown := i % 2
		if shown == 1:
			_begin()
		elif is_instance_valid(effect):
			effect.queue_free()
		for wait in 40:
			_look("back")
			await get_tree().process_frame
		var values: Array[float] = []
		for frame in 40:
			await get_tree().process_frame
			values.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		values.sort()
		sums[shown] += values[10] / 4.0
	print("COST %s %s: %.2f ms without, %.2f ms with, %.2f ms extra" % [options.level, options.play, sums[0], sums[1], sums[1] - sums[0]])


## Hides one part of the effect at a time, always next to a moment with all of it, because the speed of
## the card drifts.
func _measure_parts() -> void:
	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	_begin()
	await get_tree().create_timer(2.0).timeout
	_look("back")
	effect.set_process(false)
	# All particles count as one part.
	var parts := {"all": [effect], "particles": []}
	for part: Node3D in effect.get_children():
		if part is GPUParticles3D:
			parts.particles.append(part)
		elif part.visible:
			parts[part.name] = [part]
	for title: String in parts:
		var shown: Array = parts[title].filter(func(part: Node3D) -> bool: return part.visible)
		var gains: Array[float] = []
		for i in 7:
			var whole := await _typical(viewport)
			for part: Node3D in shown:
				part.visible = false
			gains.append(whole - await _typical(viewport))
			for part: Node3D in shown:
				part.visible = true
		gains.sort()
		print("COST %5.2f ms  %s" % [gains[3], title])


func _typical(viewport: RID) -> float:
	for i in 4:
		await get_tree().process_frame
	var values: Array[float] = []
	for i in 10:
		await get_tree().process_frame
		values.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	values.sort()
	return values[2]
