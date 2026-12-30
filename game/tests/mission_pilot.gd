class_name MissionPilot
extends Node
## Steers the hero through a mission. Routes in tests/routes/<level>.gd say how
## to reach each goal; everything else it works out from the mission itself.

const STEP_LIMIT := 150.0
const BOSS_LIMIT := 600.0

var level: LevelRoot
var player: Player
var rig: ThirdPersonCamera
var mission: MissionRunner
var routes: Dictionary = {}
var options := {"level": "island", "from": "", "until": "", "levels": "1", "shots": "", "hero": "protagonist_female"}
var is_mortal: bool = false
var failures: int = 0

var _held: Dictionary[StringName, bool] = {}
var _damage_taken: float = 0.0
var _deaths: int = 0
var _look: Vector3 = Vector3.INF
var _pictures: int = 0
var _foe_health: float = 0.0
var _fruitless: int = 0
var _film_time: float = 0.0


func _ready() -> void:
	process_priority = -100
	process_physics_priority = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		if argument == "--mortal":
			is_mortal = true
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	SaveSystem.is_writing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.protagonist_id = StringName(options.hero)
	_run()


func _run() -> void:
	await get_tree().process_frame
	# What earlier levels would have taught.
	var learned: Array[StringName] = [&"hydro_shot", &"tidal_blade", &"hydro_shield", &"vortex", &"water_grasp", &"leviathan_surge"]
	for ability: StringName in learned.slice(0, {"island": 0, "facility": 3}.get(options.level, 5)):
		Game.unlock(ability)
	Game.go_to_level(StringName(options.level), StringName(options.from))
	for i in int(options.levels):
		await _wait_for_level()
		if level == null:
			break
		await _play_level()
		if failures > 0:
			break
	print("\n%s" % ("MISSION COMPLETE" if failures == 0 else "MISSION FAILED"))
	get_tree().quit(mini(failures, 1))


func _wait_for_level() -> void:
	var before := level
	level = null
	# Real time: without a window, thousands of ticks pass while a level loads.
	var give_up := Time.get_ticks_msec() + 120_000
	while Time.get_ticks_msec() < give_up:
		await get_tree().physics_frame
		var scene := get_tree().current_scene
		if scene is LevelRoot and scene != before and is_instance_valid(Game.player) and (scene as LevelRoot).mission.current:
			level = scene
			break
		if scene and scene.scene_file_path.ends_with("ending.tscn"):
			print("reached the ending")
			return
	if level == null:
		failures += 1
		print("FAIL  no level appeared")
		return
	player = level.player
	mission = level.mission
	rig = level.get_node("CameraRig")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.hurt.connect(func(hit: HitInfo) -> void: _damage_taken += hit.damage)
	if OS.get_cmdline_user_args().has("--trace"):
		player.state_changed.connect(func(from: int, to: int) -> void: print("          %s > %s at %s" % [MovementState.Id.keys()[from], MovementState.Id.keys()[to], _place_text()]))
	player.died.connect(func() -> void: _deaths += 1)
	var path := "res://tests/routes/%s.gd" % level.level_id
	routes = (load(path) as GDScript).new().steps() if ResourceLoader.exists(path) else {}
	print("\n%s" % level.level_id)


func _play_level() -> void:
	while is_instance_valid(level) and mission and mission.current:
		var step := mission.current
		var started := Engine.get_physics_frames()
		_damage_taken = 0.0
		await _snap(String(step.id) + "_a")
		var guide := _Guide.new()
		_watch(step, started, guide)
		await _do_step(step, guide)
		_release_all()
		var seconds := (Engine.get_physics_frames() - started) / 60.0
		if guide.failed:
			failures += 1
			print("  FAIL  %-18s %5.1f s  hero at %s, state %s" % [step.id, seconds, _place_text(), _state_text()])
			await _snap(String(step.id) + "_fail")
			return
		print("  ok    %-18s %5.1f s%s%s" % [step.id, seconds, "  damage %d" % _damage_taken if _damage_taken > 0 else "", "  deaths %d" % _deaths if _deaths > 0 else ""])
		if step.id == StringName(options.until):
			return
		if step.next_level != &"":
			return


class _Guide:
	var over: bool = false
	var failed: bool = false


## Ends the step when the mission moves on, or when it takes far too long.
func _watch(step: MissionStep, started: int, guide: _Guide) -> void:
	var limit := BOSS_LIMIT if _is_boss(step) else STEP_LIMIT
	while not guide.over:
		await get_tree().physics_frame
		if step.kind == MissionStep.Kind.TALK:
			# Speech runs in real time, and a run without a picture is many times faster than that.
			OS.delay_msec(16)
		if not is_instance_valid(mission) or not is_instance_valid(level) or mission.current != step or (step.next_level != &"" and not mission.is_physics_processing()):
			guide.over = true
		elif (Engine.get_physics_frames() - started) / 60.0 > limit:
			guide.over = true
			guide.failed = true


func _is_boss(step: MissionStep) -> bool:
	return step.kind == MissionStep.Kind.DEFEAT and level.get_node(step.targets[0]) is BossEncounter


func _do_step(step: MissionStep, guide: _Guide) -> void:
	var tactics := BossTactics.new(self) if _is_boss(step) else null
	for attempt in 4:
		for leg: Array in routes.get(String(step.id), []):
			if guide.over:
				return
			await _leg(leg, guide)
			if OS.get_cmdline_user_args().has("--trace"):
				print("        %s %s -> %s %s" % [leg[0], leg[1], _place_text(), _state_text()])
		# A missed leap ends in the water below the goal: take another run-up.
		if guide.over or step.kind != MissionStep.Kind.INTERACT or not player.is_in_water():
			break
		if player.global_position.distance_to((level.get_node(step.targets[0]) as Node3D).global_position) < 5.0:
			break
		print("          missed the leap at %s" % _place_text())
	while not guide.over:
		match step.kind:
			MissionStep.Kind.REACH:
				await _go(level.get_node(step.targets[0]).global_position, guide, {"run": true, "swim": player.is_in_water(), "near": 0.4, "limit": 6.0})
			MissionStep.Kind.INTERACT:
				var goal := level.get_node(step.targets[0]) as Interactable
				if player.global_position.distance_to(goal.global_position) > goal.reach - 0.4:
					await _go(goal.global_position, guide, {"swim": player.is_in_water(), "near": goal.reach - 0.6, "limit": 6.0})
				await _tap(&"interact")
				await _ticks(12)
			MissionStep.Kind.DEFEAT when tactics:
				await tactics.fight()
				_heal()
			MissionStep.Kind.DEFEAT:
				await _fight(guide)
			MissionStep.Kind.SIGNAL:
				for path in step.targets:
					var node := level.get_node(path)
					if node is GateCourse and not guide.over:
						await _go((node as GateCourse).get_marker().global_position, guide, {"run": true, "near": 1.0, "limit": 12.0})
					elif node is BreakableTarget:
						await _shoot(node, guide)
					elif node is GraspLever:
						await _grasp(node, guide)
				await _ticks(1)
			_:
				await _ticks(1)


# --- Legs of a route ---

## [verb, where, options]. Verbs: go, run, swim, swimfast, jump (leap on the way),
## launch (surf and leap), wait (seconds), press (action), shoot (node path).
func _leg(leg: Array, guide: _Guide) -> void:
	var extra: Dictionary = leg[2] if leg.size() > 2 else {}
	match leg[0]:
		"go":
			await _go(leg[1], guide, extra)
		"run":
			await _go(leg[1], guide, extra.merged({"run": true}))
		"swim":
			await _go(leg[1], guide, extra.merged({"swim": true}))
		"swimfast":
			await _go(leg[1], guide, extra.merged({"swim": true, "run": true}))
		"jump":
			await _go(leg[1], guide, extra.merged({"run": true, "keep": true}))
			await _leap(extra.get("to", Vector3.INF))
		"launch":
			await _go(leg[1], guide, extra.merged({"run": true, "keep": true}))
			await _leap(extra.get("to", Vector3.INF))
		"nav", "nav_to":
			var goal: Vector3 = leg[1] if leg[0] == "nav_to" else (level.get_node(leg[1]) as Node3D).global_position
			for i in 2400:
				var level_with := absf(goal.y - player.global_position.y) < 2.0
				if guide.over or level_with and Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length() < 1.8:
					break
				await _approach(goal, false)
				await _ticks(1)
			_hold(&"move_forward", false)
		"grasp":
			await _grasp(level.get_node(leg[1]), guide)
		"wait":
			await _ticks(int(leg[1] * 60.0))
		"press":
			await _tap(leg[1], int(extra.get("ticks", 4)))


## Heads for a point until it is near. A leg that gets stuck gives up after its limit.
func _go(goal: Vector3, guide: _Guide, extra: Dictionary) -> void:
	var swimming: bool = extra.get("swim", false)
	var near: float = extra.get("near", 1.0)
	var limit: float = extra.get("limit", 40.0)
	var ticks := 0
	while not guide.over and ticks < limit * 60.0:
		var offset := goal - player.global_position
		if not swimming:
			offset.y = 0.0
		if offset.length() < near:
			break
		# Close to the goal the direction swings about, so hold the last one.
		if ticks == 0 or offset.length() > 1.6:
			_face(offset.normalized() if swimming else Vector3(offset.x, -0.18 * offset.length(), offset.z).normalized())
		_hold(&"move_forward", true)
		_hold(&"sprint", extra.get("run", false))
		_hold(&"jump", not swimming and player.is_submerged())
		_hold(&"descend", swimming and offset.y < -1.0 and player.get_state_id() == MovementState.Id.SURFACE)
		_heal()
		await _ticks(1)
		ticks += 1
	if ticks >= limit * 60.0 and extra.has("must"):
		print("        stuck on the way to %s at %s" % [goal, _place_text()])
	_hold(&"descend", false)
	_hold(&"jump", false)
	if not extra.get("keep", false):
		_hold(&"move_forward", false)


## Jumps and keeps running until the hero lands.
func _leap(to: Vector3) -> void:
	_hold(&"jump", true)
	for i in 180:
		if i > 6 and (player.is_on_floor() or player.is_in_water()):
			break
		if i == 14:
			_hold(&"jump", false)
		var offset := to - player.global_position
		if to != Vector3.INF and Vector2(offset.x, offset.z).length() > 1.0:
			_face(Vector3(offset.x, -0.18 * offset.length(), offset.z).normalized())
		await _ticks(1)
	_hold(&"jump", false)
	_hold(&"move_forward", false)


# --- Fighting ---

func _fight(guide: _Guide) -> void:
	var foe := _nearest_enemy()
	if foe == null:
		_hold(&"attack", false)
		await _ticks(1)
		return
	var offset := foe.get_aim_point() - player.get_aim_point()
	var distance := offset.length()
	if OS.get_cmdline_user_args().has("--trace") and Engine.get_physics_frames() % 300 < 2:
		print("          foe %s at %.1v health %d, %.1f m away, seen %s, hero at %s" % [Enemy.State.keys()[foe.state], foe.global_position, foe.health.current, distance, _can_see(foe), _place_text()])
	var swims := player.is_submerged()
	# Shots that hit nothing for two seconds: move closer for a while.
	_fruitless = _fruitless + 1 if is_equal_approx(foe.health.current, _foe_health) else 0
	_foe_health = foe.health.current
	if _fruitless > 280:
		_fruitless = 0
	if Game.is_unlocked(&"vortex") and distance < 9.0:
		var vortex := player.abilities.get_ability(&"vortex") as Vortex
		if vortex.can_activate():
			print("          vortex at %s" % _place_text())
			await _tap(&"ability_vortex")
		elif vortex.denial_reason() == &"no_water" and Engine.get_physics_frames() % 200 == 0:
			print("          no water for a vortex at %s" % _place_text())
	if foe.state == Enemy.State.TELEGRAPH and distance < 14.0 and Engine.get_physics_frames() % 50 == 0:
		_hold(&"move_right", true)
		await _tap(&"dash")
		_hold(&"move_right", false)
	if Game.is_unlocked(&"tidal_blade") and distance < 2.6 and not swims:
		_hold(&"aim", false)
		_face(offset.normalized())
		_hold(&"move_forward", distance > 1.6)
		await _tap(&"attack", 2)
		await _ticks(5)
	elif Game.is_unlocked(&"hydro_shot") and distance < 26.0 and _fruitless < 130 and _can_see(foe):
		_hold(&"move_forward", false)
		_hold(&"aim", true)
		_aim(foe.get_aim_point() + foe.velocity * distance / 60.0)
		_hold(&"attack", true)
	else:
		_hold(&"aim", false)
		_hold(&"attack", false)
		await _approach(foe.global_position, swims)
	_heal()
	await _ticks(1)


func _nearest_enemy() -> Enemy:
	var best: Enemy = null
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var foe := node as Enemy
		if foe and foe.is_alive() and (best == null or _far(foe) < _far(best)):
			best = foe
	return best


func _far(foe: Node3D) -> float:
	return foe.global_position.distance_to(player.global_position)


func _can_see(foe: Node3D) -> bool:
	return Targeting.has_line_of_sight(player, player.get_aim_point(), Targeting.aim_point(foe), foe)


func _approach(goal: Vector3, swims: bool) -> void:
	var next := goal
	if not swims:
		var path := NavigationServer3D.map_get_path(player.get_world_3d().navigation_map, player.global_position, goal, true)
		for point in path:
			if Vector2(point.x - player.global_position.x, point.z - player.global_position.z).length() > 0.9:
				next = point
				break
	var offset := next - player.global_position
	if not swims:
		offset.y = -0.1
	_face(offset.normalized())
	_hold(&"move_forward", true)
	_hold(&"sprint", false)
	# Hop out of the water, and over whatever is in the way.
	var is_blocked := player.is_on_wall() and Vector2(player.velocity.x, player.velocity.z).length() < 1.0
	if not swims and Engine.get_physics_frames() % 45 < 10 and (player.get_state_id() == MovementState.Id.SURFACE or is_blocked):
		_hold(&"jump", true)
	else:
		_hold(&"jump", not swims and player.is_submerged())


func _shoot(target: Node3D, guide: _Guide) -> void:
	var ticks := 0
	while not guide.over and is_instance_valid(target) and target.is_in_group(&"targets") and ticks < 1200:
		if player.global_position.distance_to(Targeting.aim_point(target)) > 24.0 or not _can_see(target) and ticks < 900:
			_hold(&"attack", false)
			await _approach(Targeting.aim_point(target), player.is_in_water())
			_hold(&"jump", false)
		else:
			_hold(&"move_forward", false)
			_hold(&"aim", true)
			_aim(Targeting.aim_point(target))
			_hold(&"attack", ticks % 20 > 8)
		await _ticks(1)
		ticks += 1
	_hold(&"attack", false)
	_hold(&"aim", false)


func _grasp(lever: Node3D, guide: _Guide) -> void:
	var ticks := 0
	while not guide.over and lever.is_in_group(&"graspable") and ticks < 600:
		_aim(Targeting.aim_point(lever))
		_hold(&"ability_grasp", ticks % 60 > 20)
		if ticks % 200 == 19 and OS.get_cmdline_user_args().has("--trace"):
			var query := PhysicsRayQueryParameters3D.create(player.get_aim_point(), Targeting.aim_point(lever), 1)
			var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
			print("          grasp %s: %.1f m away, %s, blocked by %s" % [lever.name, player.global_position.distance_to(Targeting.aim_point(lever)), player.abilities.get_ability(&"water_grasp").denial_reason() if player.abilities.has_method(&"get_ability") else &"?", hit.collider.get_path() if hit else ^"nothing"])
		await _ticks(1)
		ticks += 1
	_hold(&"ability_grasp", false)


# --- Controls ---

func _face(direction: Vector3) -> void:
	rig.yaw = atan2(-direction.x, -direction.z)
	rig.pitch = clampf(asin(clampf(direction.y, -1.0, 1.0)), deg_to_rad(rig.tuning.minimum_pitch), deg_to_rad(rig.tuning.maximum_pitch))
	player.input.view_yaw = rig.yaw
	player.input.view_pitch = rig.pitch


func _aim(point: Vector3) -> void:
	_face((point - rig.camera.global_position).normalized())


func _hold(action: StringName, on: bool) -> void:
	if _held.get(action, false) == on:
		return
	_held[action] = on
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _tap(action: StringName, ticks: int = 4) -> void:
	_hold(action, false)
	await _ticks(1)
	_hold(action, true)
	await _ticks(ticks)
	_hold(action, false)


func _release_all() -> void:
	for action: StringName in _held.keys():
		_hold(action, false)


func _heal() -> void:
	if not is_mortal and is_instance_valid(player) and player.health.fraction() < 0.5:
		player.health.heal(200.0)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _place_text() -> String:
	return "%.1v" % player.global_position if is_instance_valid(player) else "nowhere"


func _state_text() -> String:
	return MovementState.Id.keys()[player.get_state_id()] if is_instance_valid(player) else "none"


## A picture every few seconds with --film=<seconds>.
func _process(delta: float) -> void:
	if not options.has("film") or options.shots == "" or level == null:
		return
	_film_time += delta
	if _film_time >= float(options.film):
		_film_time = 0.0
		_snap("film")


func _snap(title: String) -> void:
	if options.shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [options.shots, _pictures, title])
	_pictures += 1
