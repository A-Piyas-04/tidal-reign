class_name FallingDebris
extends Node3D
## Wreckage from the storm above. A light shaft marks where it will land.

@export var warning: float = 1.1
@export var speed: float = 17.0
@export var damage: float = 16.0
@export var radius: float = 1.7
@export var marker: Node3D
@export var body: Node3D

var floor_height: float = 0.0
var source: Node3D

var _age: float = 0.0
var _has_hit: bool = false
var _spin: Vector3 = Vector3(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0), randf_range(-1.5, 1.5))


func _physics_process(delta: float) -> void:
	_age += delta
	body.rotation += _spin * delta
	if _age < warning:
		body.global_position.y = global_position.y
		return
	body.global_position.y -= speed * delta
	var player := Game.player
	if not _has_hit and is_instance_valid(player):
		if player.get_aim_point().distance_to(body.global_position) < radius:
			_has_hit = true
			player.receive_hit(HitInfo.create(damage, &"boss", body.global_position, Vector3.DOWN * 7.0, source, 0.35))
	if body.global_position.y <= floor_height + 0.6:
		Fx.spawn(&"bubbles_burst", body.global_position, Vector3.UP, 2.0)
		Audio.play(&"metal_groan", body.global_position)
		queue_free()
