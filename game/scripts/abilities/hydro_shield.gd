class_name HydroShield
extends Ability
## Held barrier. Every blocked hit costs stamina in proportion to its damage;
## when stamina runs out it bursts. Blocking just as it rises is a perfect
## block: it costs nothing and gives stamina back.

@export var stamina_per_damage: float = 0.9
@export var perfect_window: float = 0.22
@export var perfect_refund: float = 18.0

var _bubble: Node3D
var _loop: int = 0


## Takes a hit on the shield. Returns true for a perfect block.
func absorb(hit: HitInfo) -> bool:
	if _bubble and _bubble.has_method(&"flash"):
		_bubble.call(&"flash")
	Fx.spawn(&"shield_hit", hit.position, hit.normal)
	Audio.play(&"shield_block", player)
	if _elapsed <= perfect_window:
		player.stamina.restore(perfect_refund)
		Fx.hit_stop(0.05)
		return true
	var cost := hit.damage * stamina_per_damage
	if not player.stamina.spend(cost):
		player.stamina.spend(player.stamina.current)
		_burst()
	return false


func _on_start() -> void:
	controller.animate(&"shield_start")
	Audio.play(&"shield_up", player)
	_loop = Audio.start_loop(&"shield_loop", player)
	_bubble = EffectLibrary.create(&"water_shield")
	if _bubble:
		player.add_child(_bubble)
		_bubble.position = Vector3.UP * 0.95


func _on_tick(delta: float) -> void:
	if not player.stamina.drain(definition.stamina_drain, delta):
		_burst()
	elif not player.input.shield_held and _elapsed >= definition.startup:
		end()
	elif _bubble and _bubble.has_method(&"set_strength"):
		_bubble.call(&"set_strength", player.stamina.current / player.stamina.tuning.maximum)


func _is_done() -> bool:
	return false


func _on_end() -> void:
	controller.animate(&"shield_end")
	Audio.stop_loop(_loop)
	Audio.play(&"shield_down", player)
	if _bubble:
		_bubble.queue_free()
		_bubble = null


func _burst() -> void:
	if not is_active:
		return
	Fx.spawn(&"shield_break", player.get_aim_point())
	Audio.play(&"shield_break", player)
	end()
	cooldown_left = definition.cooldown * 3.0
	player.disable(0.45)
