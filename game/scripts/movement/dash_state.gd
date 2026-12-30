class_name DashState
extends MovementState
## The dodge: a short burst forward, back, left or right. Forward turns the body
## along the path; the others keep it facing the way it looks, or the enemy.
## It works on land, once per leap in the air, off the water surface and under
## water, where aiming it upwards becomes a leap.

const FORWARD := &"forward"
const BACK := &"back"
const LEFT := &"left"
const RIGHT := &"right"
const TURN_SPEED := 24.0
## Share of the dash that keeps its first speed, before it eases off.
const BURST := 0.12
## A dodge sideways or back turns to an enemy within this angle of the view.
const KEEP_FACING := 0.9

## Which of the four dodges this is, for the animation.
var way: StringName = FORWARD
## Where it began: ground, air, surface or underwater.
var medium: StringName = &"ground"

var _direction: Vector3 = Vector3.FORWARD
var _facing_yaw: float = 0.0
var _speed: float = 0.0
## Speed the dash flows into.
var _exit_speed: float = 0.0
var _entry: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _duration: float = 0.0
var _submerged: bool = false


func _init(owner: Player) -> void:
	super(owner, Id.DASH)


func enter(previous: Id) -> void:
	_submerged = previous == Id.UNDERWATER or previous == Id.SUPER_JUMP
	_choose_direction()
	_time = 0.0
	_entry = player.velocity
	_speed = tuning.underwater_dash_speed if _submerged else tuning.ground_dash_speed
	_duration = tuning.underwater_dash_time if _submerged else tuning.ground_dash_time
	if _submerged and way != FORWARD:
		_speed *= tuning.side_dash_factor
	_exit_speed = tuning.underwater_speed if _submerged else _speed_after(previous)
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if _submerged else CharacterBody3D.MOTION_MODE_GROUNDED
	player.floor_snap_length = tuning.floor_snap if previous == Id.GROUND else 0.0
	match previous:
		Id.UNDERWATER, Id.SUPER_JUMP:
			medium = &"underwater"
		Id.SURFACE:
			medium = &"surface"
			player.velocity.y = tuning.surface_dash_hop
		Id.AIR:
			medium = &"air"
			player.velocity.y = maxf(player.velocity.y, tuning.air_dash_hop)
		_:
			medium = &"ground"


func next_state() -> Id:
	if _submerged and player.water_depth < tuning.surfacing_depth and player.velocity.y >= tuning.breach_speed:
		player.velocity.y = minf(player.velocity.y * tuning.breach_boost, tuning.maximum_breach_speed)
		return Id.AIR
	var splashed_down := not _submerged and player.velocity.y < 0.0 and player.water_depth >= tuning.float_depth
	if _time < _duration and not splashed_down:
		return id
	return player.resolve_state()


func physics_update(delta: float) -> void:
	_time += delta
	# Quickest at the start, so it clears an attack at once, then it eases into
	# the speed that follows. The distance stays speed times duration.
	var share := clampf(_time / _duration, 0.0, 1.0)
	var fade := 1.0 - smoothstep(BURST, 1.0, share)
	var exit := lerpf(_speed, _exit_speed, 0.35) if _submerged else _exit_speed
	var peak := exit + (_speed - exit) / ((1.0 + BURST) * 0.5)
	var going := _direction * lerpf(exit, peak, fade)
	# Two or three ticks to swing from the old path onto the new one.
	going = _entry.lerp(going, smoothstep(0.0, 0.05, _time))
	if _submerged:
		player.velocity = going
	else:
		_set_planar_velocity(going)
		var pull := tuning.air_dash_gravity if medium == &"air" else 1.0
		player.velocity.y -= tuning.gravity * pull * delta
	player.facing_yaw = rotate_toward(player.facing_yaw, _facing_yaw, TURN_SPEED * delta)


## Straight on into the run, or down to a stop when no direction is held.
func _speed_after(previous: Id) -> float:
	if previous == Id.AIR or previous == Id.SURFACE:
		return tuning.ground_speed
	if player.input.move == Vector2.ZERO:
		return 2.0
	return tuning.ground_sprint_speed if player.input.sprint_held else tuning.ground_speed


func _choose_direction() -> void:
	var move := player.input.move
	var intent := player.input.swim_direction() if _submerged else player.input.planar_direction()
	var enemy := player.nearest_enemy(tuning.dash_notice_range)
	var towards := Vector3.ZERO
	if enemy:
		towards = Targeting.aim_point(enemy) - player.get_aim_point()
		towards = Vector3(towards.x, 0.0, towards.z).normalized()
	var facing := player.facing_direction()
	if intent.length_squared() < 0.04:
		# No key held: away from an enemy who is close, otherwise onwards.
		var threatened := towards != Vector3.ZERO and Targeting.aim_point(enemy).distance_to(player.get_aim_point()) < tuning.dash_retreat_range
		way = BACK if threatened else FORWARD
		_direction = -towards if threatened else facing
		_facing_yaw = _yaw(towards if threatened else facing)
		return
	_direction = intent.normalized()
	var flat := Vector3(_direction.x, 0.0, _direction.z).normalized()
	if absf(move.x) > absf(move.y) + 0.01:
		way = RIGHT if move.x > 0.0 else LEFT
		facing = flat.rotated(Vector3.UP, PI / 2.0 if way == RIGHT else -PI / 2.0)
	elif move.y > 0.01:
		way = BACK
		facing = -flat
	else:
		way = FORWARD
		facing = flat if flat != Vector3.ZERO else facing
	if way != FORWARD and towards != Vector3.ZERO and facing.angle_to(towards) < KEEP_FACING:
		facing = towards
	_facing_yaw = _yaw(facing)


func _yaw(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)
