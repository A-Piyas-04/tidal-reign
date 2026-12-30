extends Node
## Films an enemy as a strip of pictures, always the same way for the same seed:
## python tools/gd.py window --fixed-fps 60 --resolution 640x360 res://tests/foe_film.tscn --
## A fight of a real level, with the player standing still, and a line of text every second:
##   --level=island --fight=Reef/Razorfins --hero=-26,-13,-160
##   [--quiet=1 takes no pictures, --kill=1 skips to the second wave, --wander=x,y,z;x,y,z moves the player every 5 s]
##   [--hud=1 keeps the interface, --strike=1 lets the player hit back with the blade]
##   --stage=shark|guard|idle|drone|caught --view=player|side|top|close|front|flank --out=F:/.../name --from=0 --every=10 --count=16

const YARD := Vector3(0.0, 2.1, 50.0)

var options := {"stage": "shark", "view": "side", "out": "", "from": "0", "every": "10", "count": "16", "seed": "3", "on": "", "level": "", "fight": "", "hero": ""}
var level: Node3D
var player: Player
var foe: Enemy
var camera := Camera3D.new()
var side: Vector3 = Vector3.RIGHT


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	seed(int(options.seed))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.fov = 50.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	if options.level != "":
		await _watch_fight()
		get_tree().quit()
		return
	level = (load("res://scenes/levels/movement_test.tscn") as PackedScene).instantiate()
	add_child(level)
	if not options.has("hud"):
		for child in level.get_node("GameUi").find_children("*", "Control", true, false):
			(child as Control).hide()
	player = level.get_node("Player")
	player.input.enabled = false
	player.hurt.connect(func(_hit: HitInfo) -> void: player.health.heal.call_deferred(200.0))
	var is_wet: bool = options.stage == "shark"
	player.teleport(Vector3(0, -8, -20) if is_wet else YARD)
	await _ticks(30)
	match options.stage:
		"shark":
			foe = _spawn("razorfin", Vector3(-4, -7, -32), 120.0, true)
		"guard":
			foe = _spawn("operative", YARD + Vector3(0, 0, -5), 0.0, true)
		"idle":
			player.teleport(Vector3(-24, 9.5, 14))
			foe = _spawn("operative", YARD + Vector3(3, 0, -5), 180.0, false)
		"drone":
			foe = _spawn("sentinel_drone", YARD + Vector3(0, 2.5, -8), 0.0, true)
		"caught":
			foe = _spawn("operative", YARD + Vector3(0, 0, -5), 0.0, true)
	if options.view != "player":
		camera.make_current()
	await _film()
	get_tree().quit()


## Runs one encounter of a level and reports where everybody is and what they do.
func _watch_fight() -> void:
	SaveSystem.is_writing = false
	level = (load("res://scenes/levels/%s/%s.tscn" % [options.level, options.level]) as PackedScene).instantiate()
	level.get_node("Mission").free()
	level.set("mission", null)
	add_child(level)
	for child in level.get_node("GameUi").find_children("*", "Control", true, false):
		(child as Control).hide()
	player = level.get_node("Player")
	player.input.enabled = false
	var hurts: Array[int] = [0]
	player.hurt.connect(func(_hit: HitInfo) -> void:
		hurts[0] += 1
		player.health.heal.call_deferred(200.0))
	var at := (options.hero as String).split_floats(",")
	player.teleport(Vector3(at[0], at[1], at[2]))
	await _ticks(30)
	(level.get_node(options.fight as String) as Encounter).begin()
	var attacks := 0
	var before: Dictionary[int, int] = {}
	for tick in int(options.count) * int(options.every):
		await _ticks(1)
		if tick == 120 and options.has("kill"):
			for node in get_tree().get_nodes_in_group(&"enemies"):
				(node as Enemy).health.apply(HitInfo.create(9999.0, &"burst", Vector3.ZERO, Vector3.ZERO, null))
		if tick % 300 == 299 and options.has("wander"):
			var stops := (options.wander as String).split(";")
			var stop := stops[(tick / 300) % stops.size()].split_floats(",")
			player.teleport(Vector3(stop[0], stop[1], stop[2]))
		var foes := get_tree().get_nodes_in_group(&"enemies")
		var lines := PackedStringArray()
		for node in foes:
			var one := node as Enemy
			if one.state == Enemy.State.ATTACK and before.get(one.get_instance_id(), 0) != Enemy.State.ATTACK:
				attacks += 1
			before[one.get_instance_id()] = one.state
			lines.append("%s %.0v %.0fm%s" % [Enemy.State.keys()[one.state], one.global_position, one.global_position.distance_to(player.global_position), "" if one._sees_target else " blind"])
		if not foes.is_empty() and (foe == null or not is_instance_valid(foe)):
			foe = foes[0]
		if tick % 60 == 0:
			print("%3d s  hits %d attacks %d  %s" % [tick / 60, hurts[0], attacks, " | ".join(lines)])
		if options.has("quiet") or foe == null:
			continue
		if options.view != "player":
			camera.make_current()
			_place_camera()
		if tick % int(options.every) == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [options.out, tick / int(options.every)])


func _film() -> void:
	# Start at the first warning if asked, so the strip shows a whole attack.
	if options.on != "":
		for i in 3000:
			await _ticks(1)
			if Enemy.State.keys()[foe.state] == options.on:
				break
	var field := Node3D.new()
	add_child(field)
	var taken := 0
	var frame := 0
	while taken < int(options.count):
		await _ticks(1)
		if options.has("strike") and frame % 34 == 6:
			player.input.enabled = true
			Game.unlock(&"tidal_blade")
			if foe.global_position.distance_to(player.global_position) > 2.5:
				player.teleport(foe.global_position + (player.global_position - foe.global_position).slide(Vector3.UP).normalized() * 1.8)
			for pressed: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.device = 7
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				Input.parse_input_event(click)
				await _ticks(2)
		if options.stage == "caught":
			if frame == 60:
				foe.begin_caught(field)
			elif frame > 60 and frame < 200:
				var goal := YARD + Vector3(cos(frame * 0.07) * 2.5, 2.6, -5.0 + sin(frame * 0.07) * 2.5)
				foe.move_caught((goal - foe.global_position) * 8.0, 1.0 / 60.0)
			elif frame == 200:
				foe.end_caught(Vector3(2, 3, 2))
		_place_camera()
		if frame >= int(options.from) and (frame - int(options.from)) % int(options.every) == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [options.out, taken])
			print("%02d %s %.1f m" % [taken, Enemy.State.keys()[foe.state], foe.global_position.distance_to(player.global_position)])
			taken += 1
		frame += 1


func _place_camera() -> void:
	var body := foe.get_aim_point()
	var hero := player.get_aim_point()
	match options.view:
		"side":
			var across := (hero - body).cross(Vector3.UP).normalized()
			if across.dot(side) < 0.0:
				across = -across
			side = side.slerp(across, 0.04).normalized()
			var gap := maxf(body.distance_to(hero), 4.0)
			_look(body.lerp(hero, 0.5) + side * (gap * 0.75 + 2.5) + Vector3.UP * 0.8, body.lerp(hero, 0.5))
		"top":
			_look(body.lerp(hero, 0.5) + Vector3(0.0, maxf(body.distance_to(hero), 6.0) * 1.1 + 3.0, 0.5), body.lerp(hero, 0.5))
		"close":
			_look(body + Vector3(2.6, 0.7, 2.2) if options.stage != "shark" else body + Vector3(3.6, 1.0, 1.8), body)
		"front":
			_look(body + Vector3(0.8, 0.6, 3.0), body)
		"flank":
			_look(body + foe.global_basis * Vector3(3.2, 0.7, -2.4), body)


func _look(from: Vector3, to: Vector3) -> void:
	camera.look_at_from_position(from, to)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _spawn(id: String, point: Vector3, turned: float, alerted: bool) -> Enemy:
	var marker := EnemySpawn.new()
	marker.enemy = load("res://scenes/enemies/%s.tscn" % id)
	marker.alerted = alerted
	marker.position = point
	marker.rotation.y = deg_to_rad(turned)
	level.add_child(marker)
	return marker.spawn() as Enemy
