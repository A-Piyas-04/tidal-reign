class_name AirState
extends MovementState

const VORTEX_FALL_SPEED := 1.5
## How long after a wave threw the rider up a jump still counts as timed on it.
const CREST_JUMP_TIME := 0.5
## Share of gravity felt on a super jump, so the arc is long and slow.
const SOAR_GRAVITY := 0.68

var _coyote_left: float = 0.0
var _crest_left: float = 0.0
var _soaring: bool = false


func _init(owner: Player) -> void:
	super(owner, Id.AIR)
	player.crested.connect(func() -> void: _crest_left = CREST_JUMP_TIME)
	player.super_breached.connect(func() -> void: _soaring = true)


func enter(previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = 0.0
	var walked_off := previous == Id.GROUND and player.velocity.y <= 0.0
	_coyote_left = tuning.coyote_time if walked_off else 0.0
	_soaring = _soaring and previous == Id.SUPER_JUMP


func next_state() -> Id:
	if player.input.descend_held and player.velocity.y < 0.0 and player.water_depth >= 0.3 and _can_dive():
		return Id.UNDERWATER
	if player.velocity.y <= 0.0:
		if player.is_on_floor() and player.water_depth <= tuning.swim_start_depth:
			player.landed.emit(-player.approach_velocity.y)
			return Id.GROUND
		if player.water_depth >= 0.0 and not player.input.descend_held and _wants_surf():
			return Id.SURF
		if player.water_depth >= tuning.float_depth:
			var plunging := player.velocity.y < -tuning.plunge_speed
			var diving := player.input.descend_held and _can_dive()
			return Id.UNDERWATER if plunging or diving else Id.SURFACE
	if _coyote_left > 0.0 and player.input.consume_jump():
		_coyote_left = 0.0
		player.velocity.y = tuning.jump_velocity
		player.jumped.emit()
	if _crest_left > 0.0 and player.input.consume_jump():
		_crest_left = 0.0
		player.velocity.y = tuning.crest_launch_velocity
		player.launched.emit(true)
	return id


func is_soaring() -> bool:
	return _soaring


func physics_update(delta: float) -> void:
	_coyote_left = maxf(_coyote_left - delta, 0.0)
	_crest_left = maxf(_crest_left - delta, 0.0)
	var direction := player.input.planar_direction()
	var planar := _planar_velocity()
	if direction == Vector3.ZERO:
		# Past the top of a great leap, letting go brakes, to come down on a deck or a rock.
		var brake := tuning.super_jump_brake if _soaring and player.velocity.y < 0.0 else tuning.air_drag
		planar = planar.move_toward(Vector3.ZERO, brake * delta)
	else:
		# Steering never removes speed carried in from a sprint or a breach.
		var speed := maxf(tuning.super_jump_drift if _soaring else tuning.ground_speed, planar.length())
		planar = planar.move_toward(direction * speed, tuning.air_acceleration * delta)
	_set_planar_velocity(planar)

	var falling := player.velocity.y < 0.0
	var pull := tuning.gravity * (tuning.fall_gravity_multiplier if falling else 1.0)
	var fastest := tuning.maximum_fall_speed
	if _soaring:
		pull *= SOAR_GRAVITY
	if _over_water():
		if player.stance != &"":
			# The vortex carries its caster down slowly.
			fastest = VORTEX_FALL_SPEED
		elif player.input.descend_held:
			player.is_diving = true
			pull *= tuning.dive_gravity_multiplier
		elif player.velocity.y < -tuning.high_dive_speed and not player.input.sprint_held:
			player.is_diving = true
	player.velocity.y = maxf(player.velocity.y - pull * delta, -fastest)
	player.turn_towards(direction, tuning.air_turn_speed, delta)


func _over_water() -> bool:
	return player.water_depth > -INF and player.has_water_below()
