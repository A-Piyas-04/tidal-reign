extends Node
## Solid things on the island. The keycard office: anyone can walk in, and the card
## can only be taken from inside. The trees: nobody walks through a trunk.
##
## python tools/gd.py headless --fixed-fps 60 res://tests/container_checks.tscn

var _failures: int = 0


func _ready() -> void:
	SaveSystem.is_writing = false
	var level := (load("res://scenes/levels/island/island.tscn") as PackedScene).instantiate() as LevelRoot
	add_child(level)
	await _ticks(30)
	level.mission.set_physics_process(false)
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		enemy.queue_free()
	var player := level.player
	var office := level.find_child("Office", true, false) as Node3D
	var card := level.find_child("Keycard", true, false) as Interactable
	card.enabled = true
	var interactor := player.find_children("*", "Interactor", true, false)[0] as Interactor

	# All the way round, close to the walls.
	var place := office.global_transform
	var tried := 0
	var taken: Array[String] = []
	for step in 44:
		var side := step / 11
		var along := (step % 11) / 10.0 * 2.0 - 1.0
		var spot: Vector3 = [Vector3(-3.6, 0, along * 1.9), Vector3(along * 3.4, 0, 1.75), Vector3(along * 3.4, 0, -1.75), Vector3(4.6, 0, along * 1.9)][side]
		player.teleport(place * spot + Vector3.UP * 0.3)
		await _ticks(12)
		tried += 1
		if interactor._nearest == card:
			taken.append("%.1v" % spot)
	_check("the card is out of reach from outside", taken.is_empty(), "%d spots, taken from %s" % [tried, taken])

	player.teleport(place * Vector3(6.0, 0.4, 0.0))
	await _ticks(30)
	var rig := level.get_node("CameraRig") as ThirdPersonCamera
	var inwards := -place.basis.x.normalized()
	var arrived := false
	Input.action_press(&"move_forward")
	for i in 300:
		rig.yaw = atan2(-inwards.x, -inwards.z)
		await _ticks(1)
		if interactor._nearest == card:
			arrived = true
			break
	Input.action_release(&"move_forward")
	var inside := place.affine_inverse() * player.global_position
	_check("walking in through the doors reaches the card", arrived, "stopped at %.1v" % inside)
	await _trees(player, rig)
	print("ALL CHECKS PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(mini(_failures, 1))


## Walks straight at trunks from uphill and must end up beside or before them.
func _trees(player: Player, rig: ThirdPersonCamera) -> void:
	var trunks := get_tree().get_nodes_in_group(&"trunks")
	var tried := 0
	var stopped := 0
	var through: Array[String] = []
	var nearest := INF
	for body: Node in trunks:
		for i in range(0, body.get_child_count(), 6):
			var shape := body.get_child(i) as CollisionShape3D
			var capsule := shape.shape as CapsuleShape3D
			var reach := Vector3.UP * (capsule.height * 0.5 - capsule.radius)
			var foot := shape.global_transform * -reach
			var top := shape.global_transform * reach
			var from := foot + Vector3(cos(i * 1.7), 0.0, sin(i * 1.7)) * 2.4
			player.teleport(from + Vector3.UP * 1.6)
			await _ticks(40)
			var start := player.global_position
			if not player.is_on_floor() or absf(start.y - foot.y) > 1.2:
				continue
			tried += 1
			var way := (foot - start) * Vector3(1, 0, 1)
			var closest := INF
			Input.action_press(&"move_forward")
			for tick in 75:
				rig.yaw = atan2(-way.x, -way.z)
				await _ticks(1)
				var spine := Geometry3D.get_closest_points_between_segments(foot, top, player.global_position + Vector3.UP * 0.35, player.global_position + Vector3.UP * 1.45)
				closest = minf(closest, spine[0].distance_to(spine[1]) - capsule.radius)
			Input.action_release(&"move_forward")
			nearest = minf(nearest, closest)
			stopped += int(closest < 0.45)
			if closest < 0.3:
				through.append("%.0v" % foot)
	_check("tree trunks are solid", tried >= 15 and through.is_empty() and stopped >= tried * 0.7, "%d trunks, %d touched, nearest %.2f m from the bark, through %s" % [tried, stopped, nearest, through])


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(title: String, passed: bool, detail: String) -> void:
	_failures += int(not passed)
	print("  %s  %s  [%s]" % ["ok  " if passed else "FAIL", title, detail])
