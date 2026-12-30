class_name UnderwaterState
extends MovementState
## Free 3D swimming. Buoyancy is neutral: with no input the player glides to rest.
## Holding sprint without a direction, deep enough, gathers a super jump. With a
## direction sprint swims fast; heading for the surface or pressing jump then leaps
## from full speed, in a curve that way.

## How steeply up, and for how long, the player swims fast before it counts as
## heading for the surface.
const HEADING_UP := 0.5
const HEADING_TIME := 0.3
## Swimming fast on the level this long under open sky brings up the offer.
const OFFER_AFTER := 1.0

var _still: float = 0.0
var _climbing: float = 0.0
var _racing: float = 0.0
## Sprint was pressed while resting, so the player means the leap.
var _meant: bool = false
var _asked: bool = false


func _init(owner: Player) -> void:
	super(owner, Id.UNDERWATER)


func enter(previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.input.clear_jump()
	_still = 0.0
	_climbing = 0.0
	_racing = 0.0
	_meant = false
	_asked = player.input.sprint_held
	if previous == Id.SURFACE or previous == Id.SURF:
		player.velocity.y = minf(player.velocity.y, -tuning.dive_speed)


func next_state() -> Id:
	# Sinking bodies stay under, so a dive is never cancelled as it begins.
	if player.water_depth < tuning.surfacing_depth and player.velocity.y > -0.5:
		if player.velocity.y >= tuning.breach_speed:
			player.velocity.y = minf(player.velocity.y * tuning.breach_boost, tuning.maximum_breach_speed)
			return Id.AIR
		return Id.SURFACE
	if _still > tuning.super_jump_delay and not _asked:
		var reason := SuperJumpState.denial(player)
		if reason == &"":
			return Id.SUPER_JUMP
		if reason != &"shallow":
			_asked = true
			if _meant:
				player.super_jump_refused.emit(reason)
	if player.is_sprinting_deep():
		var pressed := player.input.consume_jump()
		if pressed or _climbing > HEADING_TIME and not _asked:
			var reason := SuperJumpState.denial(player)
			if reason == &"":
				return Id.SUPER_JUMP
			_asked = true
			if pressed:
				player.super_jump_refused.emit(reason)
		elif _racing > OFFER_AFTER and _racing < INF:
			_racing = INF
			if SuperJumpState.denial(player) == &"":
				player.super_jump_offered.emit()
	return id


func physics_update(delta: float) -> void:
	var direction := player.input.swim_direction()
	var resting := direction.length_squared() <= 0.01
	if not player.input.sprint_held:
		_asked = false
		_meant = resting
	_still = _still + delta if resting and player.input.sprint_held else 0.0
	var racing := player.is_sprinting_deep()
	_climbing = _climbing + delta if racing and direction.y > HEADING_UP else 0.0
	_racing = _racing + delta if racing else 0.0
	var speed := tuning.underwater_speed * player.speed_factor
	var rate := tuning.underwater_drag
	if direction.length_squared() > 0.01:
		rate = tuning.underwater_response
		if player.try_sprint(tuning.underwater_sprint_cost, delta):
			speed = tuning.underwater_sprint_speed
	player.velocity = player.velocity.lerp(direction * speed, 1.0 - exp(-rate * delta))
	player.turn_towards(direction, tuning.underwater_turn_speed, delta)
