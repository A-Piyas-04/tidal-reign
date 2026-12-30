class_name HydroShot
extends Ability
## Fast pressurised projectile, thrown from one hand and then the other. Every
## third shot in a row is a spinning throw that hits much harder. Aimed with the
## camera; fired from the hip it leans towards the target the player is facing.

const PROJECTILE := "res://scenes/abilities/hydro_projectile.tscn"
const CHAIN := 3

@export var assist_cone: float = 16.0
@export var hip_fire_cone: float = 38.0
@export_group("Heavy Shot")
@export var heavy_power: float = 2.6
@export var heavy_startup: float = 0.21
@export var heavy_recovery: float = 0.3
## Seconds without a shot after which counting starts again.
@export var chain_memory: float = 1.1

# Loaded when the level starts instead of with the script: the scene needs the
# player's script, and such circles can stall a level that loads in the background.
var _projectile: PackedScene
var _count: int = 0
var _idle: float = 0.0


func _ready() -> void:
	_projectile = load(PROJECTILE)


func _physics_process(delta: float) -> void:
	_idle += delta
	if _idle > chain_memory:
		_count = 0


func _on_start() -> void:
	_idle = 0.0
	_count = _count % CHAIN + 1
	if _is_heavy():
		controller.animate(&"hydro_shot_spin")
		Fx.spawn(&"shot_charge", controller.hand_position())
	else:
		controller.animate(&"hydro_shot" if _count == 1 else &"hydro_shot_left")


func _on_release() -> void:
	var origin := controller.hand_position(_count == 2)
	var goal := controller.aim_point(definition.range)
	var direction := controller.aim_direction()
	var cone := 3.0 if controller.is_aiming else hip_fire_cone
	var target := Targeting.find(player, player.get_aim_point(), direction, definition.range, cone)
	if target:
		goal = Targeting.aim_point(target)
	Audio.play(&"hydro_shot_fire", origin)
	if _is_heavy():
		Fx.shake(0.16)
	var projectile: HydroProjectile = _projectile.instantiate()
	player.get_parent().add_child(projectile)
	projectile.launch(origin, (goal - origin).normalized(), definition, player, heavy_power if _is_heavy() else 1.0)


func _startup() -> float:
	return heavy_startup if _is_heavy() else definition.startup


func _recovery() -> float:
	return heavy_recovery if _is_heavy() else definition.recovery


func _is_heavy() -> bool:
	return _count == CHAIN
