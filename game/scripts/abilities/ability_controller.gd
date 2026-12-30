class_name AbilityController
extends Node
## Turns ability input into ability use and decides what may overlap. The
## shield and the vortex run beside the others, which take turns.

signal ability_started(id: StringName)
signal ability_finished(id: StringName)
signal ability_denied(id: StringName, reason: StringName)
signal aiming_changed(aiming: bool)
signal blocked(hit: HitInfo, perfect: bool)

const HYDRO_SHOT := &"hydro_shot"
const TIDAL_BLADE := &"tidal_blade"
const HYDRO_SHIELD := &"hydro_shield"
const VORTEX := &"vortex"
const WATER_GRASP := &"water_grasp"
const LEVIATHAN_SURGE := &"leviathan_surge"

@export var player: Player
@export_flags_3d_physics var aim_mask: int = 0b1000101

var is_aiming: bool = false
var current: Ability

var _abilities: Dictionary[StringName, Ability] = {}


func _ready() -> void:
	for child in get_children():
		var ability := child as Ability
		if ability == null:
			continue
		ability.player = player
		ability.controller = self
		_abilities[ability.definition.id] = ability
		ability.started.connect(func() -> void: ability_started.emit(ability.definition.id))
		ability.finished.connect(func() -> void: ability_finished.emit(ability.definition.id))
	player.died.connect(cancel_all)
	player.dashed.connect(_break_off)


func _physics_process(delta: float) -> void:
	var can_act := player.get_state_id() != MovementState.Id.DISABLED and player.get_state_id() != MovementState.Id.SUPER_JUMP and not player.health.is_dead
	_set_aiming(can_act and player.input.aim_held and Game.is_unlocked(HYDRO_SHOT))
	if can_act:
		_read_input()
	elif current:
		current.end()
	for ability: Ability in _abilities.values():
		ability.tick(delta)
	if current and not current.is_active:
		current = null
	_apply_movement_limits()


func get_ability(id: StringName) -> Ability:
	return _abilities.get(id)


func get_abilities() -> Array[Ability]:
	return _abilities.values()


func cancel_all() -> void:
	for ability: Ability in _abilities.values():
		ability.end()
	current = null


func is_shielding() -> bool:
	var shield := get_ability(HYDRO_SHIELD)
	return shield != null and shield.is_active


## Lets the shield absorb a hit. Returns true if it did.
func try_block(hit: HitInfo) -> bool:
	var shield := get_ability(HYDRO_SHIELD) as HydroShield
	if shield == null or not shield.is_active or hit.category == &"shock_unblockable":
		return false
	var perfect := shield.absorb(hit)
	hit.answer = &"perfect" if perfect else &"blocked"
	blocked.emit(hit, perfect)
	return true


## Where the camera is looking: a point on the first thing hit, or far away.
## [param ignore] is looked through, such as an object being held.
func aim_point(reach: float, ignore: CollisionObject3D = null) -> Vector3:
	var camera := player.get_viewport().get_camera_3d()
	if camera == null:
		return player.get_aim_point() + player.input.view_basis() * Vector3.FORWARD * reach
	var forward := -camera.global_basis.z
	# Start level with the player, so nothing behind them is ever hit.
	var gap := maxf((player.get_aim_point() - camera.global_position).dot(forward), 0.0)
	var origin := camera.global_position + forward * (gap + 0.4)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * reach, aim_mask)
	if ignore:
		query.exclude = [ignore.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if hit else origin + forward * reach


func aim_direction() -> Vector3:
	var camera := player.get_viewport().get_camera_3d()
	return -camera.global_basis.z if camera else player.input.view_basis() * Vector3.FORWARD


func hand_position(left: bool = false) -> Vector3:
	var visual := player.presentation.visual
	var hand := visual.get_socket(&"hand_l" if left else &"hand_r") if visual else null
	if hand == null or hand == visual:
		return player.get_aim_point() + player.facing_direction() * 0.5
	return hand.global_position


func animate(action: StringName) -> void:
	if player.presentation.visual:
		player.presentation.visual.play_action(action)


func _read_input() -> void:
	var input := player.input
	var shield := get_ability(HYDRO_SHIELD)
	if input.shield_held and shield and not shield.is_active and current == null and shield.can_activate():
		shield.activate()
	if shield and shield.is_active:
		return

	if input.consume(&"ability_vortex"):
		_use_vortex()
	elif input.consume(&"ability_grasp"):
		_use(WATER_GRASP)
	elif input.consume(&"ability_surge"):
		_use(LEVIATHAN_SURGE)
	elif player.get_state_id() == MovementState.Id.DASH and not is_aiming:
		return
	elif current is TidalBlade:
		if input.consume(&"attack"):
			(current as TidalBlade).queue_next()
	elif current == null:
		var shooting := is_aiming or not Game.is_unlocked(TIDAL_BLADE)
		if shooting and input.attack_held and Game.is_unlocked(HYDRO_SHOT):
			if get_ability(HYDRO_SHOT).can_activate():
				_use(HYDRO_SHOT)
			elif input.consume(&"attack") and get_ability(HYDRO_SHOT).denial_reason() == &"stamina":
				ability_denied.emit(HYDRO_SHOT, &"stamina")
		elif not shooting and input.consume(&"attack"):
			_use(TIDAL_BLADE)


## Opens the vortex beside whatever else is going on, or closes it.
func _use_vortex() -> void:
	var vortex := get_ability(VORTEX) as Vortex
	if vortex and vortex.is_active:
		vortex.close()
	elif vortex and vortex.can_activate():
		vortex.activate()
	elif vortex and vortex.denial_reason() != &"locked":
		ability_denied.emit(VORTEX, vortex.denial_reason())


## A dodge gets out of a strike at once.
func _break_off(_way: StringName, _medium: StringName) -> void:
	if current is TidalBlade:
		current.end()
		current = null


func _use(id: StringName) -> void:
	var ability := get_ability(id)
	if ability == null or current != null:
		return
	var reason := ability.denial_reason()
	if reason != &"":
		if reason != &"locked":
			ability_denied.emit(id, reason)
		return
	current = ability
	ability.activate()


func _apply_movement_limits() -> void:
	var factor := 0.6 if is_aiming and player.get_state_id() != MovementState.Id.SURF else 1.0
	for ability: Ability in _abilities.values():
		if ability.is_active:
			factor = minf(factor, ability.definition.movement_factor)
	player.speed_factor = factor
	var locked := is_aiming or current is HydroShot or current is WaterGrasp or current is LeviathanSurge
	if locked:
		player.facing_override = aim_direction()
	elif current == null:
		player.facing_override = Vector3.ZERO


func _set_aiming(value: bool) -> void:
	if value != is_aiming:
		is_aiming = value
		aiming_changed.emit(value)
