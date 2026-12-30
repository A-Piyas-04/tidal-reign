class_name Interactor
extends Node
## Finds the nearest usable thing, shows its prompt and uses it on request.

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
		if distance <= candidate.reach and distance < best_distance:
			best = candidate
			best_distance = distance
	return best
