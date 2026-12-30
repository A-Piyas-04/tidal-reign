class_name TidalBlade
extends Ability
## Close-range combo of compressed water, struck with the whole body. Hits are
## decided by an arc in front of the player, timed by data rather than by the
## animation. A dodge breaks out of it at any moment.

const SWIM_ANIMATIONS: Array[StringName] = [&"blade_swim_1", &"blade_swim_2", &"blade_swim_3", &"blade_swim_4", &"blade_swim_5"]
## Distance the player stops at in front of a target.
const STAND_OFF := 1.4

## Share of the recovery left when the next swing follows.
const CHAIN := 0.45

@export var swings: Array[BladeSwing] = []
@export_flags_3d_physics var target_mask: int = 0b1000100
@export var seek_range: float = 5.5

var _index: int = 0
var _swing_time: float = 0.0
var _queued: bool = false
var _has_struck: bool = false
var _already_hit: Array[Node3D] = []
var _trail: Node3D


## Asks for the next swing to follow this one.
func queue_next() -> void:
	_queued = true


func _on_start() -> void:
	_index = 0
	_begin_swing()


func _on_tick(delta: float) -> void:
	var swing := swings[_index]
	_swing_time += delta
	if _swing_time >= swing.startup and _swing_time <= swing.startup + swing.active:
		if not _has_struck:
			_has_struck = true
			_land_finisher(swing)
		_sweep(swing)
	var follows := _queued and _index + 1 < swings.size()
	# A chained swing cuts the recovery of the one before it short.
	if _swing_time < swing.startup + swing.active + swing.recovery * (CHAIN if follows else 1.0):
		return
	if follows:
		_index += 1
		_begin_swing()
	else:
		end()


func _is_done() -> bool:
	return false


func _on_end() -> void:
	player.facing_override = Vector3.ZERO
	_let_go_of_trail()


func _begin_swing() -> void:
	var swing := swings[_index]
	_queued = false
	_has_struck = false
	_swing_time = 0.0
	_already_hit.clear()
	var direction := player.input.planar_direction()
	if direction == Vector3.ZERO:
		direction = player.facing_direction()
	var target := Targeting.find(player, player.get_aim_point(), direction, seek_range, 75.0)
	var step := swing.lunge * 0.35
	if target:
		var offset := Targeting.aim_point(target) - player.get_aim_point()
		direction = offset.normalized()
		step = clampf(offset.length() - STAND_OFF, 0.0, swing.lunge)
	player.facing_override = direction
	_step_in(direction, step)
	var afloat := player.is_in_water()
	controller.animate(SWIM_ANIMATIONS[_index % SWIM_ANIMATIONS.size()] if afloat else swing.animation)
	Audio.play(&"blade_swing", player)
	_let_go_of_trail()
	_trail = EffectLibrary.create(&"water_blade_trail")
	if _trail:
		player.presentation.add_child(_trail)
		if _trail.has_method(&"swing"):
			_trail.call(&"swing", _index, swing.startup + swing.active)


## The water of a swing stays where it is and falls apart.
func _let_go_of_trail() -> void:
	if _trail and _trail.has_method(&"let_go"):
		_trail.call(&"let_go")
	elif _trail:
		_trail.queue_free()
	_trail = null


## Gives just enough speed to cover [param distance] before friction stops it.
func _step_in(direction: Vector3, distance: float) -> void:
	if player.is_submerged():
		player.velocity += direction * distance * player.tuning.underwater_response
		return
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var speed := distance * player.tuning.surface_response
	if player.get_state_id() == MovementState.Id.GROUND:
		speed = sqrt(2.0 * player.tuning.ground_deceleration * distance)
	player.velocity.x = flat.x * speed
	player.velocity.z = flat.z * speed


## The last swing comes down on the ground and splashes outwards.
func _land_finisher(swing: BladeSwing) -> void:
	if _index < swings.size() - 1:
		return
	var ahead := player.facing_override.normalized() * swing.reach * 0.45
	var at := player.get_aim_point() if player.is_in_water() else player.global_position
	Fx.spawn(&"blade_finish", at + ahead)
	Fx.shake(0.28)


func _sweep(swing: BladeSwing) -> void:
	var facing := player.facing_override.normalized()
	var center := player.get_aim_point()
	var shape := SphereShape3D.new()
	shape.radius = swing.reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = target_mask
	var near: Array[Node3D] = []
	for result in player.get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := result["collider"] as Node3D
		if body == null or near.has(body) or _already_hit.has(Targeting.victim_of(body)):
			continue
		var reach := Targeting.aim_point(body) - center
		if reach.length() <= 0.8 or rad_to_deg(facing.angle_to(reach)) <= swing.arc * 0.5:
			near.append(body)
	for body in Targeting.one_each(near):
		_already_hit.append(Targeting.victim_of(body))
		var offset := Targeting.aim_point(body) - center
		var point := center + offset.limit_length(swing.reach * 0.7)
		var push := (facing + Vector3.UP * 0.15).normalized() * swing.force
		if HitInfo.deliver(body, HitInfo.create(swing.damage, &"blade", point, push, player, swing.stagger)):
			Fx.spawn(&"blade_hit", point, -facing)
			Fx.hit_stop(swing.hit_stop)
			Fx.shake(0.12 + 0.05 * _index)
			Audio.play(&"blade_hit_armor" if body.is_in_group(&"armored") else &"blade_hit_flesh", point)
