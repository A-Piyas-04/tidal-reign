class_name Interactor
extends Node
## Finds the nearest usable thing, shows its prompt and uses it on request.
## Things behind a wall do not count.

## Things often sit in a housing of their own, so a hit this close to them is
## not a wall.
const HOUSING := 0.45

@export var player: Player

var _nearest: Interactable


func _physics_process(_delta: float) -> void:
	var found := _find()
	if found != _nearest:
		_nearest = found
		Game.prompt_changed.emit(&"interact" if found else &"", found.prompt if found else "")
	if _nearest and player.input.consume(&"interact"):
		_nearest.use(player)


func _find() -> Interactable:
	if player.health.is_dead or not player.input.enabled:
		return null
	var best: Interactable = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"interactable"):
		var candidate := node as Interactable
		if candidate == null or not candidate.enabled:
			continue
		var distance := candidate.global_position.distance_to(player.get_aim_point())
		if distance <= candidate.reach and distance < best_distance and _is_open(candidate):
			best = candidate
			best_distance = distance
	return best


## True if nothing solid stands between the player and the thing. Looking from
## the chest and from the eyes gets past railings and low edges.
func _is_open(thing: Interactable) -> bool:
	var space := player.get_world_3d().direct_space_state
	for origin: Vector3 in [player.get_aim_point(), player.global_position + Vector3.UP * 1.65]:
		var query := PhysicsRayQueryParameters3D.create(origin, thing.global_position, player.collision_mask)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(thing.global_position) < HOUSING:
			return true
		if thing.is_ancestor_of(hit["collider"]) or (hit["collider"] as Node).is_ancestor_of(thing):
			return true
	return false
