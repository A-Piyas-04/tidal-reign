class_name UnderwaterState
extends MovementState
## Free 3D swimming. Buoyancy is neutral: with no input the player glides to rest.


func _init(owner: Player) -> void:
	super(owner, Id.UNDERWATER)


func enter(previous: Id) -> void:
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.input.clear_jump()
	if previous == Id.SURFACE or previous == Id.SURF:
		player.velocity.y = minf(player.velocity.y, -tuning.dive_speed)


func next_state() -> Id:
	# Sinking bodies stay under, so a dive is never cancelled as it begins.
	if player.water_depth < tuning.surfacing_depth and player.velocity.y > -0.5:
		if player.velocity.y >= tuning.breach_speed:
			player.velocity.y = minf(player.velocity.y * tuning.breach_boost, tuning.maximum_breach_speed)
			return Id.AIR
		return Id.SURFACE
	return id


func physics_update(delta: float) -> void:
	var direction := player.input.swim_direction()
	var speed := tuning.underwater_speed * player.speed_factor
	var rate := tuning.underwater_drag
	if direction.length_squared() > 0.01:
		rate = tuning.underwater_response
		if player.try_sprint(tuning.underwater_sprint_cost, delta):
			speed = tuning.underwater_sprint_speed
	player.velocity = player.velocity.lerp(direction * speed, 1.0 - exp(-rate * delta))
	player.turn_towards(direction, tuning.underwater_turn_speed, delta)
