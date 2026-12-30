extends Node
## Sentinel drones among the containers of the ship: a player behind cover must not
## be able to shake them off for long.
##
## python tools/gd.py headless --fixed-fps 60 res://tests/drone_checks.tscn -- --only=mid

const DRONE := "res://scenes/enemies/sentinel_drone.tscn"
const SECONDS := 16
## Where the player takes cover, and where the drone of that fight appears.
const PLACES := {
	"aft": [Vector3(0, 11, 14), [Vector3(-5.8, 6.2, 27.4), Vector3(5.6, 6.2, 21.5), Vector3(-1.8, 6.2, 24.6), Vector3(6.6, 6.2, 17.0), Vector3(-6.4, 6.2, 31.0)]],
	"mid": [Vector3(5, 12, -8), [Vector3(-2.6, 6.2, 6.4), Vector3(3.0, 6.2, 7.4), Vector3(-6.9, 6.2, 1.0), Vector3(-1.0, 6.2, 1.8), Vector3(6.8, 6.2, 4.4), Vector3(-4.6, 6.4, 0.6)]],
	"mast": [Vector3(7, 15, -8), [Vector3(-6.6, 6.2, -6.6), Vector3(4.6, 6.2, -11.4), Vector3(0.0, 6.2, -14.0), Vector3(-6.4, 6.2, -12.5), Vector3(6.6, 6.2, -14.5)]],
}

var _failures: int = 0


func _ready() -> void:
	SaveSystem.is_writing = false
	var only := PackedStringArray(PLACES.keys())
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only=") and argument != "--only=":
			only = argument.trim_prefix("--only=").split(",")
	var level := (load("res://scenes/levels/ship/ship.tscn") as PackedScene).instantiate() as LevelRoot
	add_child(level)
	await _ticks(30)
	level.mission.set_physics_process(false)
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		enemy.queue_free()
	var player := level.player
	for place in only:
		var spawn: Vector3 = PLACES[place][0]
		var total := 0.0
		var worst := 1.0
		var shots := 0
		var fewest := 99
		var longest := 0
		for spot: Vector3 in PLACES[place][1]:
			for moving: bool in [false, true]:
				var result := await _hide(level, player, spawn, spot, moving)
				print("        %s %.1v %s: seen %.0f%% of the time, %d shots, longest blind %.1f s, hero ended at %.1v, drone at %.1v" % [place, spot, "moving" if moving else "still ", result[0] * 100.0, result[1], result[2] / 60.0, player.global_position, result[3]])
				total += result[0] / (PLACES[place][1].size() * 2)
				worst = minf(worst, result[0])
				shots += result[1]
				fewest = mini(fewest, result[1])
				longest = maxi(longest, result[2])
		var each := shots / float(PLACES[place][1].size() * 2)
		_check("%s: a drone keeps sight of a player in cover" % place, total > 0.6 and longest < 6 * 60, "%.0f%% of the time, worst %.0f%%, longest blind %.1f s" % [total * 100.0, worst * 100.0, longest / 60.0])
		# An attack takes five to six seconds with its pauses, so one to three fit in.
		_check("%s: and shoots at every hiding place" % place, fewest >= 1 and each >= 1.2, "%.1f shots in %d s, fewest %d" % [each, SECONDS, fewest])
	print("ALL CHECKS PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(mini(_failures, 1))


## Share of time seen, shots, and the longest time without seeing, in ticks.
func _hide(level: LevelRoot, player: Player, from: Vector3, spot: Vector3, moving: bool) -> Array:
	player.teleport(spot)
	player.health.reset()
	await _ticks(20)
	var marker := EnemySpawn.new()
	marker.enemy = load(DRONE)
	marker.alerted = true
	marker.position = from
	level.add_child(marker)
	var drone := marker.spawn() as SentinelDrone
	var seen := 0
	var shots := 0
	var blind := 0
	var longest := 0
	var before := Enemy.State.IDLE
	for i in SECONDS * 60:
		# Steps to and fro behind the cover.
		if moving and i % 50 == 0:
			for action: StringName in [&"move_left", &"move_right"]:
				Input.action_release(action)
			if (i / 50) % 4 != 3:
				Input.action_press([&"move_left", &"move_right"][(i / 100) % 2])
		await _ticks(1)
		player.health.heal(5.0)
		seen += int(drone._sees_target)
		blind = 0 if drone._sees_target else blind + 1
		longest = maxi(longest, blind)
		shots += int(before != Enemy.State.RECOVER and drone.state == Enemy.State.RECOVER)
		before = drone.state
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	var ended := drone.global_position
	for node in get_tree().current_scene.get_children():
		if node is EnemyProjectile:
			node.free()
	drone.free()
	marker.free()
	return [seen / float(SECONDS * 60), shots, longest, ended]


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(title: String, passed: bool, detail: String) -> void:
	_failures += int(not passed)
	print("  %s  %s  [%s]" % ["ok  " if passed else "FAIL", title, detail])
