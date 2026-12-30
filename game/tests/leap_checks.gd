extends PlayTest
## The great leap in the real levels: it lands on the ship and on the shore, never
## carries the player past the edge of the world, and never leaves them stuck.
##
## python tools/gd.py headless --fixed-fps 60 res://tests/leap_checks.tscn -- --only=ship
##   [--map=1 lists where leaps from all over the level come down]

const WORLD: Dictionary[String, Rect2] = {
	"island": Rect2(-255, -292, 510, 537),
	"ship": Rect2(-220, -180, 440, 630),
}

var _id: String = "ship"


func sections() -> Dictionary[String, Callable]:
	return {"ship": _ship, "island": _island}


func level_scene() -> PackedScene:
	for argument in OS.get_cmdline_user_args():
		if argument == "--only=island":
			_id = "island"
	return load("res://scenes/levels/%s/%s.tscn" % [_id, _id])


func _ready() -> void:
	SaveSystem.is_writing = false
	super()
	(level as LevelRoot).mission.set_physics_process(false)
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		enemy.queue_free()


func _ship() -> void:
	_section("Leaping aboard the ship")
	var aboard := 0
	var tries := 0
	for side: float in [-1.0, 1.0]:
		for away: float in [34.0, 40.0]:
			for along: float in [-12.0, 6.0, 24.0]:
				tries += 1
				var end := await _leap(Vector3(side * away, -9, along), Vector3(-side, 0, 0), 40, 9.0)
				aboard += 1 if end.y > 5.0 and absf(end.x) < 16.0 else 0
				print("  note  from %3.0f m beside, at %3.0f: ends at %.1v" % [side * away, along, end])
	_check("a leap towards the ship lands on it", aboard >= tries * 0.7, "%d of %d" % [aboard, tries])
	await _edges([[Vector3(-146, -9, 100), Vector3.LEFT], [Vector3(146, -9, 200), Vector3.RIGHT], [Vector3(20, -9, -106), Vector3.FORWARD], [Vector3(-60, -9, 376), Vector3.BACK]])


func _island() -> void:
	_section("Leaping ashore")
	await _edges([[Vector3(-180, -7, -60), Vector3.LEFT], [Vector3(180, -7, -60), Vector3.RIGHT], [Vector3(-100, -7, -218), Vector3.FORWARD], [_open_water(171), Vector3.BACK]])


func _edges(tries: Array) -> void:
	for entry: Array in tries:
		var end := await _leap(entry[0], entry[1], 420)
		_check("the edge of the world holds, going %.0v" % entry[1], WORLD[_id].has_point(Vector2(end.x, end.z)), "ends at %.0v" % end)


## Swims fast one way, leaps, keeps going that way until down, and says where that is.
## With [param let_go] the player stops steering this near to the middle of the ship.
func _leap(from: Vector3, way: Vector3, after: int = 40, let_go: float = -1.0) -> Vector3:
	await _place(from, 0.0, 10)
	rig.yaw = atan2(-way.x, -way.z)
	player.stamina.refill()
	_track()
	_press(KEY_W)
	_press(KEY_SHIFT)
	await _ticks(24)
	_press(KEY_SPACE)
	await _ticks(3)
	_release(KEY_SPACE)
	for i in 540:
		await _ticks(1)
		player.health.heal(100.0)
		if let_go > 0.0 and absf(player.global_position.x) < let_go:
			_release(KEY_W)
		if transitions.has(AIR) and player.get_state_id() != AIR:
			break
	if not transitions.has(MovementState.Id.SUPER_JUMP):
		_check("a leap from %.0v" % from, false, str(transitions))
	_release(KEY_SHIFT)
	if after < 100:
		_release_all()
	await _ticks(after)
	_release_all()
	return player.global_position


## Somewhere along the south edge with enough water below and behind.
func _open_water(z: float) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	for x in range(-180, 181, 20):
		var clear := true
		for back: float in [-8.0, 0.0, 8.0, 16.0]:
			var top := Vector3(x, 0, z + back)
			clear = clear and space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 9.0, 1)).is_empty()
		if clear:
			return Vector3(x, -6, z)
	return Vector3(0, -6, z)
