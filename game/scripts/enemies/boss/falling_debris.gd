class_name FallingDebris
extends Node3D
## Wreckage from the storm above. A shaft of light and a closing ring mark where it
## will land.

@export var warning: float = 1.1
@export var speed: float = 17.0
@export var damage: float = 15.0
@export var radius: float = 1.7
@export var marker: Node3D
@export var body: Node3D

var floor_height: float = 0.0
var source: Node3D

var _age: float = 0.0
var _has_hit: bool = false
var _spin: Vector3 = Vector3(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0), randf_range(-1.5, 1.5))


func _ready() -> void:
	var pieces := body.find_children("Piece*", "Node3D", true, false)
	var chosen: Node = pieces.pick_random()
	for piece: Node3D in pieces:
		piece.visible = piece == chosen
	body.rotation = Vector3(randf(), randf(), randf()) * TAU
	marker.global_position.y = floor_height + 0.15


## Warns whoever is under it, the same moment ahead as any other blow.
func _announce() -> void:
	var player := Game.player
	if _has_hit or not is_instance_valid(player):
		return
	var offset := body.global_position - player.get_aim_point()
	var arrives := maxf(warning - _age, 0.0) + (offset.y - radius) / speed
	if arrives > 0.0 and arrives < Enemy.WARNING and Vector2(offset.x, offset.z).length() < radius + 0.4:
		player.warn(body, arrives)


func _physics_process(delta: float) -> void:
	_age += delta
	var landing := warning + (global_position.y - floor_height - 0.6) / speed
	for part: GeometryInstance3D in marker.find_children("*", "GeometryInstance3D", true, false):
		part.set_instance_shader_parameter(&"age", clampf(_age / landing, 0.0, 1.0))
	body.rotation += _spin * delta
	_announce()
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
		Fx.spawn(&"debris_impact", body.global_position)
		Audio.play(&"metal_groan", body.global_position)
		Impact.quake(body.global_position, 0.6, 24.0)
		queue_free()
