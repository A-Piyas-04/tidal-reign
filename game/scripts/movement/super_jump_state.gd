class_name SuperJumpState
extends MovementState
## The great leap out of deep water. Holding sprint without a direction gathers the
## sea around the player and throws them straight up. Begun while swimming fast it
## keeps that speed, so the path bends upwards out of the water and on through the
## sky in one curve. Letting go early gives the water back.

## Layers searched for a current that would hold the player down.
const CURRENT_MASK := 0b100000
## Seconds the body takes to reach full speed: straight up, and out of a run.
const KICK := 0.14
const BEND := 0.32
## Longest way up, as a guard against something moving in overhead.
const RISE_LIMIT := 4.0

var _time: float = 0.0
var _length: float = 0.8
var _rising: bool = false
var _runs: bool = false
var _drift: Vector3 = Vector3.ZERO
## Share of the drift kept under water, where rock or a hull may be in the way.
var _share: float = 1.0
var _from: Vector3 = Vector3.ZERO


func _init(owner: Player) -> void:
	super(owner, Id.SUPER_JUMP)


## Why the leap cannot begin here: shallow, stamina, current or roof. Empty if it can.
static func denial(who: Player) -> StringName:
	var needs := who.tuning
	if who.water_depth < needs.super_jump_depth:
		return &"shallow"
	if not who.stamina.can_spend(needs.super_jump_cost):
		return &"stamina"
	var top := Vector3.UP * (who.water_depth + 0.5)
	var up := PhysicsRayQueryParameters3D.create(who.global_position, who.global_position + top, CURRENT_MASK)
	up.collide_with_areas = true
	up.collide_with_bodies = false
	up.hit_from_inside = true
	var current := who.get_world_3d().direct_space_state.intersect_ray(up)
	if not current.is_empty() and current["collider"] is CurrentZone and (current["collider"] as CurrentZone).enabled:
		return &"current"
	if who.test_move(who.global_transform, top + Vector3.UP * needs.super_jump_clearance):
		return &"roof"
	return &""


## True if the curve reaches the surface without meeting rock or a hull.
static func _is_way_open(who: Player, drift: Vector3) -> bool:
	var climb := who.water_depth / who.tuning.super_jump_rise + BEND * 0.5
	return not who.test_move(who.global_transform, drift * climb + Vector3.UP * who.water_depth)


func enter(_previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.input.clear_jump()
	_time = 0.0
	_rising = false
	_runs = player.input.planar_direction() != Vector3.ZERO and Vector2(player.velocity.x, player.velocity.z).length() > 3.0
	_length = tuning.super_jump_charge * (tuning.super_jump_run_charge if _runs else 1.0)
	player.super_charging.emit()


func next_state() -> Id:
	if not _rising:
		if not player.input.sprint_held:
			return Id.UNDERWATER
		if _time >= _length:
			if denial(player) != &"" or not player.stamina.spend(tuning.super_jump_cost):
				return Id.UNDERWATER
			_rising = true
			_time = 0.0
			_from = player.velocity
			_drift = player.input.planar_direction() * tuning.super_jump_run
			_share = 0.0
			for share: float in [1.0, 0.6, 0.3]:
				if _is_way_open(player, _drift * share):
					_share = share
					break
			player.super_jumped.emit()
		return id
	if player.water_depth < 0.4:
		# Close to a hull it rises beside it and swings over once it is out.
		player.velocity = _drift * maxf(_share, 0.7) + Vector3.UP * tuning.super_jump_velocity
		player.super_breached.emit()
		return Id.AIR
	# Something slid overhead after all.
	if _time > RISE_LIMIT or _time > BEND * 1.5 and player.velocity.y < 2.0:
		return Id.UNDERWATER
	return id


func physics_update(delta: float) -> void:
	_time += delta
	if not _rising:
		# Sinks a little into the coil, like drawing a bow, and glides on if it was swimming.
		var goal := Vector3.DOWN * (2.2 if _runs else 1.1) * sin(PI * clampf(_time / _length, 0.0, 1.0))
		goal += player.input.planar_direction() * (tuning.underwater_sprint_speed * 0.8 if _runs else 1.5)
		player.velocity = player.velocity.lerp(goal, 1.0 - exp(-6.0 * delta))
		var way := player.input.planar_direction()
		player.turn_towards(way if way != Vector3.ZERO else player.input.view_basis() * Vector3.FORWARD, tuning.underwater_turn_speed * 0.5, delta)
		return
	if _drift * _share == Vector3.ZERO:
		player.velocity = Vector3(0.0, maxf(tuning.super_jump_rise * smoothstep(0.0, KICK, _time), player.velocity.y), 0.0)
		return
	# Forward first, then ever more upwards: one bend from the swim into the climb.
	var bend := smoothstep(0.0, BEND, _time)
	var planar := Vector3(_from.x, 0.0, _from.z).lerp(_drift * _share, clampf(_time / KICK, 0.0, 1.0))
	player.velocity = planar + Vector3.UP * lerpf(maxf(_from.y, 0.0), tuning.super_jump_rise, bend)
	player.turn_towards(_drift, tuning.air_turn_speed, delta)


func is_rising() -> bool:
	return _rising


## 0 at the first touch, 1 when the water is ready to throw.
func charge() -> float:
	return 1.0 if _rising else clampf(_time / _length, 0.0, 1.0)
