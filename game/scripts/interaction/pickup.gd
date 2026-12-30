class_name Pickup
extends Area3D
## Floats, drifts to a nearby player and gives them something.

enum Kind { HEALTH, STAMINA, COLLECTIBLE }

@export var kind: Kind = Kind.HEALTH
@export var amount: float = 30.0
## Only for collectibles: remembered in saves.
@export var collectible_id: StringName
@export var magnet_range: float = 4.0

var _age: float = 0.0
var _origin: Vector3


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0b10
	_origin = global_position
	if kind == Kind.COLLECTIBLE and Game.has_collected(collectible_id):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_age += delta
	rotate_y(delta * 1.4)
	var player := Game.player
	if is_instance_valid(player) and _is_wanted(player) and _age > 0.4:
		var offset := player.get_aim_point() - global_position
		if offset.length() < magnet_range:
			_origin += offset.normalized() * delta * 9.0
	global_position = _origin + Vector3.UP * sin(_age * 2.2) * 0.12


func _is_wanted(player: Player) -> bool:
	return kind != Kind.HEALTH or player.health.fraction() < 1.0


func _on_body_entered(body: Node3D) -> void:
	var player := body as Player
	if player == null or not _is_wanted(player):
		return
	match kind:
		Kind.HEALTH:
			player.health.heal(amount)
			Fx.spawn(&"heal_burst", player.get_aim_point())
			Audio.play(&"pickup_health", player)
			Audio.play(&"heal", player)
		Kind.STAMINA:
			player.stamina.restore(amount)
			Audio.play(&"pickup_stamina", player)
		Kind.COLLECTIBLE:
			Game.collect(collectible_id)
			Fx.spawn(&"unlock_burst", global_position)
			Audio.play(&"pickup_collectible")
	queue_free()
