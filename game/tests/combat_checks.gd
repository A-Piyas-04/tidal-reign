extends PlayTest
## Ability, damage and enemy checks in the movement test arena.

const RAZORFIN := "res://scenes/enemies/razorfin.tscn"
const OPERATIVE := "res://scenes/enemies/operative.tscn"
const DRONE := "res://scenes/enemies/sentinel_drone.tscn"
const YARD := Vector3(0.0, 2.1, 50.0)


func sections() -> Dictionary[String, Callable]:
	return {
		"shot": _shot_ability,
		"blade": _blade,
		"shield": _shield,
		"vortex": _vortex,
		"surge": _surge,
		"grasp": _grasp,
		"razorfin": _razorfin,
		"operative": _operative,
		"drone": _drone,
		"player": _player_damage,
		"feedback": _feedback,
		"signal": _dodge_signal,
		"saves": _saves,
	}


func _shot_ability() -> void:
	_section("Hydro Shot")
	await _reset(YARD)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(10)
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _ticks(3)
	_check("locked abilities do nothing", _projectiles() == 0)
	Game.unlock(&"hydro_shot")
	for distance: float in [2.0, 12.0, 28.0]:
		var dummy := _dummy(YARD + Vector3(0, 1.1, -distance))
		await _aim_at(dummy)
		_mouse(MOUSE_BUTTON_LEFT, true)
		await _ticks(5)
		_mouse(MOUSE_BUTTON_LEFT, false)
		await _ticks(45)
		_check("hits a target at %d m" % int(distance), dummy.hits.size() == 1, "%d hits" % dummy.hits.size())
		dummy.queue_free()
		_mouse(MOUSE_BUTTON_RIGHT, false)
		await _ticks(5)
	var thin := _dummy(YARD + Vector3(0, 1.1, -20), 0.12)
	var fired: Array[int] = [0]
	player.abilities.get_ability(&"hydro_shot").released.connect(func() -> void: fired[0] += 1)
	await _aim_at(thin)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(100)
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _ticks(30)
	_check("never passes through a thin target", fired[0] >= 4 and thin.hits.size() == fired[0], "%d fired, %d hit" % [fired[0], thin.hits.size()])
	_mouse(MOUSE_BUTTON_RIGHT, false)
	thin.queue_free()
	await _ticks(90)
	_check("projectiles clean themselves up", _projectiles() == 0)


func _blade() -> void:
	_section("Tidal Blade")
	Game.unlock(&"hydro_shot")
	Game.unlock(&"tidal_blade")
	await _reset(YARD)
	var front := _dummy(YARD + Vector3(0, 1.1, -1.8))
	var behind := _dummy(YARD + Vector3(0, 1.1, 2.6))
	await _ticks(3)
	for i in 5:
		await _click()
		await _ticks(20 if i < 3 else 28)
		if i == 3:
			_check("nothing behind is hit before the finisher", behind.hits.is_empty())
	await _ticks(70)
	_check("five presses chain five hits, once each", front.hits.size() == 5, "%d hits" % front.hits.size())
	_check("each hits harder than the first", front.hits.size() == 5 and front.hits[4].damage > front.hits[3].damage and front.hits[3].damage > front.hits[0].damage)
	_check("control returns afterwards", player.speed_factor == 1.0 and player.facing_override == Vector3.ZERO)
	front.queue_free()
	behind.queue_free()
	var ways: Array[StringName] = []
	player.dashed.connect(func(way: StringName, _medium: StringName) -> void: ways.append(way))
	await _reset(YARD)
	await _click()
	await _ticks(8)
	_press(KEY_A)
	await _tap(KEY_F)
	_release(KEY_A)
	_check("a dodge breaks out of a strike", ways == [&"left"] and player.abilities.current == null, str(ways))
	await _reset(YARD)
	var foe := _spawn(OPERATIVE, YARD + Vector3(0, 0, -4))
	await _ticks(5)
	ways.clear()
	player.facing_yaw = 0.0
	var gap := player.global_position.distance_to(foe.global_position)
	await _tap(KEY_F)
	await _ticks(25)
	_check("without a direction it goes back from a close enemy, facing them", ways == [&"back"] and player.global_position.distance_to(foe.global_position) > gap + 2.0 and absf(player.facing_yaw) < 0.4, "%s, turned %.2f" % [ways, player.facing_yaw])
	foe.queue_free()


func _shield() -> void:
	_section("Hydro Shield")
	Game.unlock(&"hydro_shield")
	await _reset(YARD)
	var near := _dummy(YARD + Vector3(0, 1.1, -3.5))
	await _ticks(3)
	_press(KEY_Q)
	await _ticks(4)
	player.receive_hit(_hit(20.0))
	await _ticks(2)
	_check("a perfect block blasts attackers back", near.hits.size() == 1, "%d hits" % near.hits.size())
	near.queue_free()
	_check("a perfect block costs nothing", player.health.current == 100.0 and player.stamina.current > 98.0, "stamina %.0f" % player.stamina.current)
	await _ticks(40)
	var before := player.stamina.current
	player.receive_hit(_hit(20.0))
	_check("a late block costs stamina, not health", player.health.current == 100.0 and player.stamina.current < before - 15.0, "%.0f to %.0f" % [before, player.stamina.current])
	for i in 6:
		player.receive_hit(_hit(30.0))
	await _ticks(3)
	_check("the shield breaks when stamina runs out", not player.abilities.get_ability(&"hydro_shield").is_active and player.stamina.is_exhausted)
	_release_all()
	await _ticks(60)
	player.receive_hit(_hit(10.0))
	_check("hits land without it", player.health.current < 100.0)


func _surge() -> void:
	_section("Leviathan Surge")
	var surge := player.abilities.get_ability(&"leviathan_surge") as LeviathanSurge
	for place: Array in [["on land", YARD, Vector3(0, 1.1, 0)], ["under water", Vector3(13, -8, -14), Vector3(0, 1.1, 0)]]:
		surge.cooldown_left = 0.0
		await _reset(place[1])
		if place[0] == "on land":
			await _tap(KEY_3)
			await _ticks(5)
			_check("does nothing before it is learned", not surge.is_active and player.stamina.current == 100.0)
			Game.unlock(&"leviathan_surge")
		var at: Vector3 = place[1] + place[2]
		var line: Array[Node3D] = []
		for distance: float in [6.0, 13.0, 21.0]:
			line.append(_dummy(at + Vector3(0, 0, -distance)))
		var beside := _dummy(at + Vector3(7.5, 0, -13))
		var behind := _dummy(at + Vector3(0, 0, 6))
		await _aim_at(line[1])
		_mouse(MOUSE_BUTTON_RIGHT, false)
		player.stamina.refill()
		await _tap(KEY_3)
		await _ticks(240)
		_check("%s: passes through everything in its way, once each" % place[0], line.all(func(dummy: Node3D) -> bool: return dummy.hits.size() == 1), str(line.map(func(dummy: Node3D) -> int: return dummy.hits.size())))
		_check("%s: and spares what is not" % place[0], beside.hits.is_empty() and behind.hits.is_empty())
		_check("%s: hits hard" % place[0], not line[0].hits.is_empty() and line[0].hits[0].damage >= 120.0)
		_check("%s: rests for a long time afterwards" % place[0], surge.cooldown_left > 22.0 and surge.denial_reason() == &"cooldown", "%.1f s" % surge.cooldown_left)
		var waves := level.get_children().filter(func(node: Node) -> bool: return node is SurgeWave)
		_check("%s: leaves nothing behind" % place[0], waves.is_empty())
		for dummy: Node3D in line + [beside, behind] as Array[Node3D]:
			dummy.queue_free()
		await _ticks(5)


func _vortex() -> void:
	_section("Vortex")
	Game.unlock(&"vortex")
	var vortex := player.abilities.get_ability(&"vortex") as Vortex
	var denied: Array[StringName] = []
	player.abilities.ability_denied.connect(func(_id: StringName, reason: StringName) -> void: denied.append(reason))
	await _reset(YARD)
	await _tap(KEY_1)
	await _ticks(5)
	_check("refuses on dry land and costs nothing", denied == [&"no_water"] and not vortex.is_active and player.stamina.current == 100.0 and vortex.cooldown_left == 0.0, str(denied))
	# Under water, on the surface, and from a dock above it.
	for place: Array in [["under water", Vector3(0, -8, -20)], ["on the surface", OPEN_WATER], ["on a bridge", Vector3(22, 0.5, 2)]]:
		vortex.cooldown_left = 0.0
		await _reset(place[1])
		await _ticks(30)
		var at := player.get_aim_point()
		var bodies: Array[Enemy] = []
		for side: Vector3 in [Vector3(7, 1.5, 0), Vector3(-6, 1, -4), Vector3(0, 2, 8)]:
			var body := _spawn(DRONE, at + side)
			body.tuning = body.tuning.duplicate()
			body.tuning.health = 100000.0
			body.health.maximum = 100000.0
			body.health.current = 100000.0
			bodies.append(body)
		await _ticks(5)
		await _tap(KEY_1)
		await _ticks(90)
		_check("%s: opens around the player and catches everyone" % place[0], vortex.is_active and bodies.all(func(body: Enemy) -> bool: return body.state == Enemy.State.CAUGHT), str(bodies.map(func(body: Enemy) -> int: return body.state)))
		var angle := 0.0
		var last := bodies[0].global_position - player.get_aim_point()
		var shots := 0
		var health := bodies[0].health.current
		for i in 240:
			await _ticks(1)
			var offset := bodies[0].global_position - player.get_aim_point()
			angle += absf(Vector2(last.x, last.z).angle_to(Vector2(offset.x, offset.z)))
			last = offset
			shots += int(bodies.any(func(body: Enemy) -> bool: return body.state == Enemy.State.ATTACK or body.state == Enemy.State.TELEGRAPH))
		_check("%s: carries them round" % place[0], angle > TAU, "%.1f turns in 4 s, %.1f m away" % [angle / TAU, last.length()])
		_check("%s: they cannot attack" % place[0], shots == 0)
		_check("%s: hurts them all the while" % place[0], health - bodies[0].health.current > 30.0, "%.0f in 4 s" % (health - bodies[0].health.current))
		if place[0] == "under water":
			# It moves along with the player.
			_press(KEY_W)
			await _ticks(90)
			_release(KEY_W)
			await _ticks(40)
			_check("follows the player", bodies.all(func(body: Enemy) -> bool: return body.global_position.distance_to(player.global_position) < 9.0) and player.global_position.distance_to(at) > 3.0, "moved %.1f m" % player.global_position.distance_to(at))
			health = bodies[0].health.current
			await _tap(KEY_1)
			await _ticks(40)
			_check("pressing again ends it with a burst", not vortex.is_active and health - bodies[0].health.current > 40.0 and bodies[0].state != Enemy.State.CAUGHT, "%.0f damage" % (health - bodies[0].health.current))
			_check("goes on cooldown", vortex.cooldown_left > 5.0)
		elif place[0] == "on the surface":
			var waited := 0
			while vortex.is_active and waited < 600:
				await _ticks(1)
				waited += 1
			var total := (waited + 330) / 60.0
			_check("lasts about nine seconds", total > 8.5 and total < 10.5, "%.1f s" % total)
		else:
			var front := _dummy(player.get_aim_point() + Vector3(0, 0, -1.6))
			Game.unlock(&"tidal_blade")
			await _click()
			await _ticks(30)
			_check("strikes work inside it", front.hits.any(func(hit: HitInfo) -> bool: return hit.category == &"blade"))
			front.queue_free()
			vortex.close()
			await _ticks(40)
		for body in bodies:
			body.queue_free()
		await _ticks(5)
	_check("leaves nothing behind", level.find_children("*", "VortexField", true, false).size() <= 1)


func _grasp() -> void:
	_section("Water Grasp")
	Game.unlock(&"water_grasp")
	await _reset(YARD)
	var crate := GrabbableBody.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	crate.add_child(shape)
	level.add_child(crate)
	crate.global_position = YARD + Vector3(0, 0.5, -6)
	var victim := _dummy(YARD + Vector3(0, 1.1, -16), 1.0)
	await _ticks(20)
	_press(KEY_2)
	await _ticks(50)
	_check("lifts an object", crate.global_position.y > 3.0, "%.1f m" % crate.global_position.y)
	rig.pitch = 0.0
	await _ticks(20)
	_release(KEY_2)
	await _ticks(80)
	_check("throws it at the target", victim.hits.size() >= 1 and victim.hits[0].category == &"grasp", "%d hits" % victim.hits.size())
	crate.queue_free()
	victim.queue_free()


func _razorfin() -> void:
	_section("Razorfin")
	await _reset(Vector3(0, -8, -20))
	var still := _FishLog.new(self, _spawn(RAZORFIN, Vector3(0, -7, -34), 120.0))
	await still.follow(1800)
	var fish := still.fish
	_check("notices, warns and attacks a still player regularly", still.attacks >= 4, "%d attacks in 30 s" % still.attacks)
	_check("its bites land on them", still.bites >= 3 and player.health.current < 100.0, "%d bites, health %.0f" % [still.bites, player.health.current])
	_check("always swims along its nose", still.off_nose_ticks <= 6, still.describe())
	_check("is seldom pushed about", still.pushed_ticks < 220, "%d of 1800 ticks" % still.pushed_ticks)
	_check("faces the player from warning to bite", still.worst_warning < 22.0 and still.worst_bite < 25.0, "warning %.0f, bite %.0f degrees" % [still.worst_warning, still.worst_bite])
	_check("glides forwards while it warns", still.slowest_warning > 0.5, "slowest %.1f m/s" % still.slowest_warning)
	_check("never shares a place with the player", still.nearest > 0.72, "nearest %.2f m between spines" % still.nearest)
	_check("stays in the water, never upside down", still.highest < -0.5 and still.steepest < 65.0, "highest %.1f m, %.0f degrees" % [still.highest, still.steepest])
	fish.receive_hit(_hit(999.0))
	_check("can be defeated", not fish.is_alive())
	fish.queue_free()
	await _razorfin_dodged()
	await _razorfin_chased()


## Dashing aside when it lunges must save the player, every time.
func _razorfin_dodged() -> void:
	await _reset(Vector3(0, -8, -20))
	var log := _FishLog.new(self, _spawn(RAZORFIN, Vector3(0, -7, -34), 60.0))
	log.dodges = true
	await log.follow(2100)
	_release_all()
	_check("a player who dashes aside is missed", log.attacks >= 3 and log.bites == 0, "%d bites in %d attacks" % [log.bites, log.attacks])
	log.fish.queue_free()


## Three at once, close to the seabed and the reef, with a player who keeps moving.
func _razorfin_chased() -> void:
	await _reset(Vector3(-6, -13, -30))
	var logs: Array[_FishLog] = []
	for i in 3:
		var log := _FishLog.new(self, _spawn(RAZORFIN, Vector3(-8 + i * 7, -12, -42), 90.0 * i))
		log.is_alone = false
		logs.append(log)
	var turn := 0.0
	for i in 1500:
		if i % 40 == 0:
			_release_all()
			_press([KEY_W, KEY_A, KEY_D, KEY_S].pick_random())
			if i % 120 == 0:
				_press(KEY_SHIFT)
			turn = randf_range(-0.8, 0.8) / 40.0
		# A hand on the mouse, not a jump cut.
		rig.yaw += turn
		await _ticks(1)
		player.health.heal(5.0)
		for log in logs:
			log.note()
	_release_all()
	var attacks := 0
	var nearest := INF
	var off := 0
	var longest_still := 0
	for log in logs:
		attacks += log.attacks
		nearest = minf(nearest, log.nearest)
		off += log.off_nose_ticks
		longest_still = maxi(longest_still, log.longest_still)
		log.fish.queue_free()
	_check("three keep attacking a moving player among rocks", attacks >= 5, "%d attacks in 25 s" % attacks)
	# They may slide along a rock for a moment.
	_check("all of them along their noses", off <= 60, "%d ticks of 4500, %s" % [off, logs[0].describe()])
	_check("none of them through the player", nearest > 0.7, "nearest %.2f m" % nearest)
	_check("none of them gets stuck", longest_still < 90, "%d ticks %s" % [longest_still, "; ".join(logs.map(func(log: _FishLog) -> String: return log.still_note))])


## Watches one razorfin tick by tick and measures how it swims.
class _FishLog:
	const NOSE := 0.86
	const TAIL := 0.92

	var check: Node
	var fish: Enemy
	var dodges: bool = false
	## Others nearby may brush against it.
	var is_alone: bool = true
	var attacks: int = 0
	var bites: int = 0
	var off_nose_ticks: int = 0
	var worst_off_nose: float = 0.0
	var pushed_ticks: int = 0
	var worst_warning: float = 0.0
	var worst_bite: float = 0.0
	var slowest_warning: float = INF
	var nearest: float = INF
	var highest: float = -INF
	var steepest: float = 0.0
	var longest_still: int = 0
	var still_note: String = ""
	var _last: Vector3
	var _last_state: int = -1
	var _still: int = 0
	var _ticks: int = 0
	var _charge_from: float = 0.0
	var _charge_spot: Vector3
	var _dash_note: String = ""

	func _init(owner: Node, subject: Enemy) -> void:
		check = owner
		fish = subject
		_last = fish.global_position
		check.player.hurt.connect(_on_hurt)
		check.player.dashed.connect(func(way: StringName, _medium: StringName) -> void: _dash_note = "%.2f %s" % [fish._state_time, way] if is_instance_valid(fish) else "")

	func _on_hurt(hit: HitInfo) -> void:
		if is_instance_valid(fish) and hit.source == fish:
			bites += 1
			if dodges:
				print("        bitten %.2f s into the charge, from %.1f m, dash at %s, player %s, cooldown %.2f, stamina %.0f, moved %.1f" % [fish._state_time, _charge_from, _dash_note, MovementState.Id.keys()[check.player.get_state_id()], check.player._dash_cooldown, check.player.stamina.current, _charge_spot.distance_to(check.player.global_position)])
			worst_bite = maxf(worst_bite, rad_to_deg((-fish.global_basis.z).angle_to(check.player.get_aim_point() - fish.global_position)))

	func follow(count: int) -> void:
		for i in count:
			await check.get_tree().physics_frame
			note()
			if check.player.health.current < 40.0 and i < count - 200:
				check.player.health.heal(60.0)

	func note() -> void:
		_ticks += 1
		var delta := 1.0 / 60.0
		var moved := (fish.global_position - _last) / delta
		_last = fish.global_position
		var nose := -fish.global_basis.z
		var pushed: bool = fish.has_method(&"is_pushed") and fish.call(&"is_pushed")
		pushed_ticks += int(pushed)
		if _ticks > 3 and not pushed and moved.length() > 0.7:
			var off := rad_to_deg(nose.angle_to(moved))
			worst_off_nose = maxf(worst_off_nose, off)
			off_nose_ticks += int(off > 10.0)
		_still = _still + 1 if moved.length() < 0.25 else 0
		if _still > longest_still:
			longest_still = _still
			still_note = "%s, %.1f m from the player, at %.0v" % [Enemy.State.keys()[fish.state], fish.global_position.distance_to(check.player.global_position), fish.global_position]
		var to_player: Vector3 = check.player.get_aim_point() - fish.global_position
		if fish.state == Enemy.State.TELEGRAPH:
			if fish._state_time > 0.4:
				worst_warning = maxf(worst_warning, rad_to_deg(nose.angle_to(to_player)))
			slowest_warning = minf(slowest_warning, moved.dot(nose))
		if fish.state == Enemy.State.ATTACK and _last_state != Enemy.State.ATTACK:
			attacks += 1
			_charge_from = to_player.length()
			_charge_spot = check.player.global_position
			_dash_note = "none"
			if dodges:
				_dodge()
		_last_state = fish.state
		highest = maxf(highest, fish.global_position.y)
		steepest = maxf(steepest, rad_to_deg(fish.global_basis.y.angle_to(Vector3.UP)))
		var feet: Vector3 = check.player.global_position
		var closest := Geometry3D.get_closest_points_between_segments(
			fish.global_position + nose * NOSE, fish.global_position - nose * TAIL, feet + Vector3.UP * 0.35, feet + Vector3.UP * 1.45)
		nearest = minf(nearest, closest[0].distance_to(closest[1]))

	## Reacts after a fifth of a second, across the line of the charge.
	func _dodge() -> void:
		for i in 12:
			await check._ticks(1)
			if not is_instance_valid(fish):
				return
			var to_fish: Vector3 = fish.global_position - check.player.global_position
			check.rig.yaw = lerp_angle(check.rig.yaw, atan2(-to_fish.x, -to_fish.z), 1.0 / (12 - i))
		check._press(KEY_D)
		await check._ticks(1)
		await check._tap(KEY_F)
		check._release(KEY_D)

	func describe() -> String:
		return "worst %.0f degrees, %d ticks over 10" % [worst_off_nose, off_nose_ticks]


func _operative() -> void:
	_section("Operative")
	await _reset(YARD)
	var watch := _GuardLog.new(self, _spawn(OPERATIVE, YARD + Vector3(0, 0, -14), 180.0))
	await watch.follow(720)
	var guard := watch.guard
	_check("aims and fires", watch.shots > 0, "%d shots in 12 s" % watch.shots)
	_check("hits a player who stands still", player.health.current < 100.0, "health %.0f" % player.health.current)
	_check("stays on its feet", guard.global_position.y > 1.8, "%.1f m" % guard.global_position.y)
	guard.global_position = Vector3(0, -3, -25)
	await _ticks(150)
	_check("drowns in deep water", not is_instance_valid(guard) or not guard.is_alive())
	if is_instance_valid(guard):
		_dismiss(guard)
	await _operative_from_behind()
	await _operative_circled()
	await _operative_calm()
	await _operative_group()


## The owner's complaint: marines aimed at the player with their backs turned.
func _operative_from_behind() -> void:
	for alerted: bool in [true, false]:
		await _reset(YARD)
		var log := _GuardLog.new(self, _spawn(OPERATIVE, YARD + Vector3(0, 0, -5), 0.0, alerted))
		if not alerted:
			await _ticks(60)
			_check("a quiet player behind him goes unnoticed at first", log.guard.state == Enemy.State.IDLE)
			await _tap(KEY_F)
		await log.follow(600)
		var name := "called to a fight with his back turned" if alerted else "hearing a dash behind him"
		_check("%s: turns and fires" % name, log.shots > 0, "first aim after %.1f s" % log.laser_at)
		_check("%s: never aims past his own back" % name, log.worst_body < 20.0 and log.worst_beam < 16.0, log.describe())
		_check("%s: head, then body, then rifle" % name, log.gaze_at < log.body_at and log.body_at < log.laser_at, "%.2f, %.2f, %.2f s" % [log.gaze_at, log.body_at, log.laser_at])
		_check("%s: turns the way he looks" % name, log.head_side != 0.0 and log.head_side == log.turn_side, "head %.0f, body %.0f" % [log.head_side, log.turn_side])
		_dismiss(log.guard)


func _operative_circled() -> void:
	await _reset(YARD)
	var log := _GuardLog.new(self, _spawn(OPERATIVE, YARD + Vector3(0, 0, -6), 180.0))
	var guard := log.guard
	var broken := 0
	var rounds := 0
	var shots_after := 0
	for i in 1500:
		await _ticks(1)
		log.note()
		player.health.heal(5.0)
		if guard.state == Enemy.State.TELEGRAPH and guard._state_time > 0.3 and rounds < 3:
			rounds += 1
			var shots := log.shots
			var start := player.global_position - guard.global_position
			for step in 75:
				# Half way round him in a second and a quarter, at a sprint.
				var way := start.rotated(Vector3.UP, step / 75.0 * PI).normalized() * 3.6
				player.global_position = Vector3(guard.global_position.x + way.x, player.global_position.y, guard.global_position.z + way.z)
				await _ticks(1)
				log.note()
			broken += int(log.shots == shots)
			shots_after = log.shots
	_check("a player who runs round him spoils his aim", rounds == 3 and broken == 3, "%d of %d" % [broken, rounds])
	_check("and he turns and aims again", log.shots > shots_after, "%d shots later on" % (log.shots - shots_after))
	_check("never firing with his body turned away", log.worst_body < 20.0 and log.worst_beam < 16.0, log.describe())
	_dismiss(guard)


func _operative_calm() -> void:
	await _reset(Vector3(-24, 9.5, 14))
	var guard := _spawn(OPERATIVE, YARD + Vector3(6, 0, 4), 180.0, false)
	var least := INF
	var most := -INF
	for i in 900:
		await _ticks(1)
		var gaze: Vector3 = guard.visual.call(&"get_gaze") if guard.visual.has_method(&"get_gaze") else -guard.global_basis.z
		var yaw := rad_to_deg(angle_difference(PI, atan2(-gaze.x, -gaze.z)))
		least = minf(least, yaw)
		most = maxf(most, yaw)
	_check("a bored guard looks about", guard.state == Enemy.State.IDLE and most - least > 55.0, "%.0f to %.0f degrees" % [least, most])
	guard.queue_free()


func _operative_group() -> void:
	await _reset(YARD)
	var logs: Array[_GuardLog] = []
	for i in 3:
		logs.append(_GuardLog.new(self, _spawn(OPERATIVE, YARD + Vector3(i - 1, 0, -13), 180.0, i == 0)))
	var reacted: Array[int] = [-1, -1, -1]
	var at_once := 0
	var aiming := 0
	for i in 900:
		await _ticks(1)
		player.health.heal(5.0)
		aiming = 0
		for k in 3:
			logs[k].note()
			aiming += int(logs[k].guard.state in [Enemy.State.TELEGRAPH, Enemy.State.ATTACK])
			if reacted[k] < 0 and logs[k].guard.state != Enemy.State.IDLE:
				reacted[k] = i
		at_once = maxi(at_once, aiming)
	var nearest := INF
	for k in 3:
		nearest = minf(nearest, logs[k].guard.global_position.distance_to(logs[(k + 1) % 3].guard.global_position))
	_check("a group reacts one after the other", reacted.min() >= 0 and reacted.max() - reacted.min() > 8, str(reacted))
	_check("spreads out", nearest > 2.2, "%.1f m apart" % nearest)
	_check("takes turns to shoot", at_once <= 2, "%d at once" % at_once)
	for log in logs:
		_dismiss(log.guard)


## Removes an enemy and the bullets in the air, since those name it as their source.
func _dismiss(enemy: Enemy) -> void:
	for node in get_tree().current_scene.get_children():
		if node is EnemyProjectile:
			node.free()
	enemy.free()


## Watches a marine tick by tick: does he aim only at what he faces?
class _GuardLog:
	var check: Node
	var guard: Operative
	var shots: int = 0
	var worst_body: float = 0.0
	var worst_beam: float = 0.0
	var gaze_at: float = INF
	var body_at: float = INF
	var laser_at: float = INF
	## Which way head and body first went by more than 25 degrees. Left is 1.
	var head_side: float = 0.0
	var turn_side: float = 0.0
	var _bullets: int = 0
	var _time: float = 0.0
	var _first_yaw: float = 0.0
	var _is_stirred: bool = false

	func _init(owner: Node, subject: Enemy) -> void:
		check = owner
		guard = subject

	func follow(count: int) -> void:
		for i in count:
			await check._ticks(1)
			note()

	func note() -> void:
		_time += 1.0 / 60.0
		var offset: Vector3 = check.player.global_position - guard.global_position
		var body := _flat_degrees(-guard.global_basis.z, offset)
		var bullets: int = check.get_tree().current_scene.get_children().filter(func(node: Node) -> bool: return node is EnemyProjectile and node._hit.source == guard).size()
		if bullets > _bullets:
			shots += bullets - _bullets
			worst_body = maxf(worst_body, body)
		_bullets = bullets
		if guard.laser.visible:
			worst_body = maxf(worst_body, body)
			worst_beam = maxf(worst_beam, _flat_degrees(-guard.laser.global_basis.z, offset))
			laser_at = minf(laser_at, _time)
		if not _is_stirred:
			# Shifting his feet out of boredom is not yet an answer to the player.
			_is_stirred = guard.state != Enemy.State.IDLE or guard._duty != Operative.Duty.POST
			_first_yaw = guard.global_rotation.y
		var swung := angle_difference(_first_yaw, guard.global_rotation.y)
		if turn_side == 0.0 and absf(swung) > 0.44:
			turn_side = signf(swung)
		if head_side == 0.0 and _is_stirred and guard.visual.has_method(&"get_gaze"):
			var gaze: Vector3 = guard.visual.call(&"get_gaze")
			var look := angle_difference(_first_yaw, atan2(-gaze.x, -gaze.z))
			head_side = signf(look) if absf(look) > 0.44 else 0.0
		if body < 20.0:
			body_at = minf(body_at, _time)
		if guard.visual.has_method(&"get_gaze") and _flat_degrees(guard.visual.call(&"get_gaze"), offset) < 20.0:
			gaze_at = minf(gaze_at, _time)

	func describe() -> String:
		return "body %.0f, beam %.0f degrees off at worst" % [worst_body, worst_beam]

	func _flat_degrees(from: Vector3, to: Vector3) -> float:
		return rad_to_deg(absf(Vector2(from.x, from.z).angle_to(Vector2(to.x, to.z))))


func _drone() -> void:
	_section("Sentinel drone")
	await _reset(YARD)
	var drone := _spawn(DRONE, YARD + Vector3(0, 3, -12), 0.0)
	var worst_charge := 0.0
	var worst_shot := 0.0
	var before := Enemy.State.IDLE
	for i in 720:
		await _ticks(1)
		var offset := player.get_aim_point() - drone.global_position
		var off := rad_to_deg(absf(Vector2(-drone.global_basis.z.x, -drone.global_basis.z.z).angle_to(Vector2(offset.x, offset.z))))
		if drone.state == Enemy.State.TELEGRAPH:
			worst_charge = maxf(worst_charge, off)
		if before == Enemy.State.TELEGRAPH and drone.state == Enemy.State.RECOVER:
			var muzzle := drone.visual.get_muzzle() - drone.global_position
			worst_shot = maxf(worst_shot, rad_to_deg(absf(Vector2(muzzle.x, muzzle.z).angle_to(Vector2(offset.x, offset.z)))))
		before = drone.state
	_check("charges and hits with shock bolts", player.health.current < 100.0, "health %.0f" % player.health.current)
	_check("faces the player while it charges", worst_charge < 15.0, "worst %.0f degrees" % worst_charge)
	_check("shoots from its front", worst_shot < 15.0, "worst %.0f degrees" % worst_shot)
	_check("keeps its distance", drone.global_position.distance_to(player.global_position) > 4.0)
	drone.receive_hit(_hit(999.0))
	await _ticks(70)
	_check("explodes and is removed", not is_instance_valid(drone))
	await _caught()


## What the Vortex needs: hold, carry, throw, and let them recover.
func _caught() -> void:
	_section("Caught by a field")
	for path: String in [RAZORFIN, OPERATIVE, DRONE]:
		var is_fish := path == RAZORFIN
		var place := Vector3(0, -8, -20) if is_fish else YARD
		await _reset(place)
		var title := path.get_file().get_basename()
		var foe := _spawn(path, place + Vector3(0, 0.1 if path == OPERATIVE else 1.5, -7), 180.0)
		foe.tuning = foe.tuning.duplicate()
		await _ticks(70)
		var field := Node3D.new()
		level.add_child(field)
		var middle := place + Vector3(0, 2.5, -7)
		var caught: bool = foe.begin_caught(field)
		var attacked := false
		var widest := 0.0
		var most_turned := 0.0
		for i in 150:
			var offset := foe.global_position - middle
			var wanted := Vector3(cos(i * 0.09), 0.0, sin(i * 0.09)) * 3.0
			foe.move_caught(((wanted - offset) * 60.0).limit_length(22.0), 1.0 / 60.0)
			await _ticks(1)
			attacked = attacked or foe.state != Enemy.State.CAUGHT
			if i > 60:
				widest = maxf(widest, (foe.global_position - middle - wanted).length())
			most_turned = maxf(most_turned, rad_to_deg(foe.visual.basis.y.angle_to(Vector3.UP)))
		var before := foe.health.current
		foe.receive_hit(_hit(8.0))
		_check("%s is carried, helpless and tumbling" % title, caught and not attacked and widest < 1.6 and most_turned > 60.0, "%.1f m behind, turned %.0f degrees" % [widest, most_turned])
		_check("%s still takes damage" % title, foe.health.current < before and foe.state == Enemy.State.CAUGHT)
		foe.end_caught(Vector3(0, 3, -5))
		var staggered := foe.state == Enemy.State.STAGGER
		await _ticks(200)
		_check("%s recovers upright and fights on" % title, staggered and foe.state != Enemy.State.STAGGER and foe.is_alive() and foe.visual.basis.y.angle_to(Vector3.UP) < 0.05, "%s, %.0f degrees" % [Enemy.State.keys()[foe.state], rad_to_deg(foe.visual.basis.y.angle_to(Vector3.UP))])
		foe.begin_caught(field)
		field.free()
		await _ticks(3)
		_check("%s is freed when the field vanishes" % title, foe.state != Enemy.State.CAUGHT)
		var other := Node3D.new()
		level.add_child(other)
		foe.receive_hit(_hit(999.0))
		_check("a dead %s cannot be caught" % title, not foe.begin_caught(other))
		other.queue_free()
		if is_instance_valid(foe):
			foe.queue_free()


func _feedback() -> void:
	_section("Hits: bars and impact")
	await _reset(YARD)
	var foe := _spawn(OPERATIVE, YARD + Vector3(0, 0, -7), 180.0, false) as Enemy
	foe.set_physics_process(false)
	await _ticks(20)
	_check("a calm enemy shows no health bar", hud.foe_bars.bar_of(foe) == null)
	HitInfo.deliver(foe, HitInfo.create(12.0, &"blade", foe.get_aim_point(), Vector3.FORWARD * 4.0, player, 0.0))
	await _ticks(14)
	var bar := hud.foe_bars.bar_of(foe)
	_check("a hurt one does, and it shows what is left", bar != null and absf(bar.value - foe.health.fraction()) < 0.01 and bar.value < 0.95)
	_check("the bar trails behind the loss", bar != null and bar._trail > bar.value + 0.05)
	_check("a light hit moves the body a little", foe.visual._shudder_left > 0.0 or foe.visual.position != Vector3.ZERO)
	foe.set_physics_process(true)
	await _ticks(40)
	_check("and it returns to its place", foe.visual._shudder_left == 0.0)
	var weights := [12.0, 40.0, 66.0].map(func(damage: float) -> int: return Impact.weigh(HitInfo.create(damage, &"blade", Vector3.ZERO, Vector3.ZERO, null)))
	_check("blows have three weights", weights == [0, 1, 2], str(weights))
	foe.health.apply(HitInfo.create(999.0, &"blade", foe.get_aim_point(), Vector3.ZERO, player))
	await _ticks(90)
	_check("the bar goes with the enemy", hud.foe_bars.bar_of(foe) == null)
	foe.queue_free()
	await _ticks(5)
	_check("time runs normally again", Engine.time_scale == 1.0)


## Every enemy says when to dodge, for the same time, and a dodge then is safe.
func _dodge_signal() -> void:
	for kind: Array in [["razorfin", RAZORFIN, Vector3(0, -9, -20), Vector3(0, 1, -12)], ["operative", OPERATIVE, YARD, Vector3(0, 0, -10)], ["drone", DRONE, YARD, Vector3(0, 2, -9)]]:
		_section("Dodge signal: " + kind[0])
		await _reset(kind[2])
		var warned: Array[int] = []
		var struck: Array[int] = []
		var on_warning := func(_who: Node3D, _seconds: float) -> void: warned.append(Engine.get_physics_frames())
		var on_hurt := func(_hit: HitInfo) -> void: struck.append(Engine.get_physics_frames())
		player.threatened.connect(on_warning)
		player.hurt.connect(on_hurt)
		var foe := _spawn(kind[1], kind[2] + kind[3], 180.0)
		for i in 900:
			await _ticks(1)
			player.velocity = Vector3.ZERO
			if not struck.is_empty():
				break
		var ahead := (struck[0] - warned[0]) / 60.0 if not struck.is_empty() and not warned.is_empty() else -1.0
		_check("warns a third to two thirds of a second before the blow", ahead > 0.3 and ahead < 0.68, "%.2f s" % ahead)
		# Now answer the next warning after an ordinary reaction time.
		var saved: Array[int] = [0]
		var on_saved := func() -> void: saved[0] += 1
		player.dodged_well.connect(on_saved)
		await _ticks(60)
		player.health.reset()
		warned.clear()
		struck.clear()
		for i in 900:
			await _ticks(1)
			if not warned.is_empty():
				break
		await _ticks(12)
		player.stamina.refill()
		var before := player.health.current
		_press(KEY_D)
		_tap(KEY_F)
		await _ticks(10)
		var slowed := Engine.time_scale < 1.0 or saved[0] > 0
		await _ticks(26)
		_release_all()
		_check("a dodge on the signal is safe", player.health.current == before, "%.0f of %.0f" % [player.health.current, before])
		_check("and is rewarded once", saved[0] == 1 and slowed, "%d times" % saved[0])
		player.threatened.disconnect(on_warning)
		player.hurt.disconnect(on_hurt)
		player.dodged_well.disconnect(on_saved)
		foe.queue_free()
		for bullet in level.get_children():
			if bullet is EnemyProjectile:
				bullet.queue_free()
		await _ticks(30)


func _player_damage() -> void:
	_section("Player damage and defeat")
	await _reset(YARD)
	player.receive_hit(HitInfo.create(10.0, &"bullet", player.global_position, Vector3.RIGHT * 500.0, null, 0.4))
	await _ticks(2)
	_check("knockback is limited", player.velocity.length() < 15.0, "%.1f m/s" % player.velocity.length())
	_check("a heavy hit staggers briefly", player.get_state_id() == MovementState.Id.DISABLED)
	await _ticks(50)
	_check("and control returns", player.get_state_id() == GROUND, MovementState.Id.keys()[player.get_state_id()])
	await _place(Vector3(0, -11, -20), 0.0, 60)
	var before := rig.camera.global_position.y
	player.receive_hit(HitInfo.create(5.0, &"boss", player.global_position, Vector3.ZERO, null, 0.5))
	await _ticks(25)
	var moved := absf(rig.camera.global_position.y - before)
	_check("a hit deep under water leaves the camera there", moved < 1.0, "moved %.2f m" % moved)


func _saves() -> void:
	_section("Saves")
	# Never the player's own progress.
	var own := [SaveSystem.path, SaveSystem.backup]
	SaveSystem.path = "user://%s.json" % SaveSystem.test_name("combat")
	SaveSystem.backup = "user://%s.backup.json" % SaveSystem.test_name("combat")
	var sample := {"protagonist": "protagonist_male", "level": "facility", "checkpoint": "pump", "abilities": ["vortex"], "collectibles": []}
	SaveSystem.store(sample)
	SaveSystem.store(sample)
	_check("progress survives a round trip", SaveSystem.load_progress().get("checkpoint") == "pump")
	var file := FileAccess.open(SaveSystem.path, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	_check("a damaged save falls back to the backup", SaveSystem.load_progress().get("level") == "facility")
	DirAccess.remove_absolute(SaveSystem.path)
	DirAccess.remove_absolute(SaveSystem.backup)
	SaveSystem.path = own[0]
	SaveSystem.backup = own[1]


# --- Helpers ---

func _reset(point: Vector3) -> void:
	player.abilities.cancel_all()
	player.health.reset()
	_mouse(MOUSE_BUTTON_LEFT, false)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _place(point, 0.0, 30)


func _aim_at(target: Node3D) -> void:
	_mouse(MOUSE_BUTTON_RIGHT, true)
	for i in 25:
		var camera := rig.camera
		var offset := Targeting.aim_point(target) - camera.global_position
		rig.yaw = atan2(-offset.x, -offset.z)
		rig.pitch = asin(offset.normalized().y)
		await _ticks(1)


func _click() -> void:
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(2)
	_mouse(MOUSE_BUTTON_LEFT, false)


func _mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = TEST_DEVICE
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _hit(damage: float) -> HitInfo:
	return HitInfo.create(damage, &"bullet", player.get_aim_point(), Vector3.ZERO, null)


func _projectiles() -> int:
	return level.find_children("*", "HydroProjectile", true, false).size()


func _dummy(point: Vector3, radius: float = 0.45) -> TargetDummy:
	var dummy := TargetDummy.new()
	level.add_child(dummy)
	dummy.setup(radius)
	dummy.global_position = point
	return dummy


## Spawned the way levels do it: under a marker that is itself turned.
func _spawn(path: String, point: Vector3, turned: float = 0.0, alerted: bool = true) -> Enemy:
	var marker := EnemySpawn.new()
	marker.enemy = load(path)
	marker.alerted = alerted
	marker.position = point
	marker.rotation.y = deg_to_rad(turned)
	level.add_child(marker)
	return marker.spawn() as Enemy
