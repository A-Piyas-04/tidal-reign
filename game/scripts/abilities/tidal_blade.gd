class_name TidalBlade
extends Ability
## Close-range combo of compressed water. Hits are decided by an arc in front
## of the player, timed by data rather than by the animation.

@export var swings: Array[BladeSwing] = []
@export_flags_3d_physics var target_mask: int = 0b1000100
@export var seek_range: float = 5.0

var _index: int = 0
var _swing_time: float = 0.0
var _queued: bool = false
var _already_hit: Array[RID] = []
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
		_sweep(swing)
	if _swing_time < swing.startup + swing.active + swing.recovery:
		return
	if _queued and _index + 1 < swings.size():
		_index += 1
		_begin_swing()
	else:
		end()


func _is_done() -> bool:
	return false


func _on_end() -> void:
	player.facing_override = Vector3.ZERO
	if _trail:
		_trail.queue_free()
		_trail = null


func _begin_swing() -> void:
	var swing := swings[_index]
	_queued = false
	_swing_time = 0.0
	_already_hit.clear()
	var direction := player.input.planar_direction()
	if direction == Vector3.ZERO:
		direction = player.facing_direction()
	var target := Targeting.find(player, player.get_aim_point(), direction, seek_range, 75.0)
	if target:
		direction = (Targeting.aim_point(target) - player.get_aim_point()).normalized()
	player.facing_override = direction
	var submerged := player.get_state_id() == MovementState.Id.UNDERWATER
	var lunge := direction if submerged else Vector3(direction.x, 0.0, direction.z).normalized()
	if target == null or player.get_aim_point().distance_to(Targeting.aim_point(target)) > 1.4:
		player.velocity += lunge * swing.lunge
	controller.animate(swing.animation)
	Audio.play(&"blade_swing", player)
	if _trail:
		_trail.queue_free()
	_trail = EffectLibrary.create(&"water_blade_trail")
	if _trail:
		player.presentation.add_child(_trail)
		if _trail.has_method(&"swing"):
			_trail.call(&"swing", _index, swing.startup + swing.active)


func _sweep(swing: BladeSwing) -> void:
	var facing := player.facing_override.normalized()
	var center := player.get_aim_point()
	var shape := SphereShape3D.new()
	shape.radius = swing.reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = target_mask
	for result in player.get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := result["collider"] as Node3D
		var rid: RID = result["rid"]
		if body == null or _already_hit.has(rid):
			continue
		var offset := Targeting.aim_point(body) - center
		if offset.length() > 0.8 and rad_to_deg(facing.angle_to(offset)) > swing.arc * 0.5:
			continue
		_already_hit.append(rid)
		var point := center + offset.limit_length(swing.reach * 0.7)
		var push := (facing + Vector3.UP * 0.15).normalized() * swing.force
		if HitInfo.deliver(body, HitInfo.create(swing.damage, &"blade", point, push, player, swing.stagger)):
			Fx.spawn(&"blade_hit", point, -facing)
			Fx.hit_stop(swing.hit_stop)
			Fx.shake(0.12 + 0.08 * _index)
			Audio.play(&"blade_hit_armor" if body.is_in_group(&"armored") else &"blade_hit_flesh", point)
