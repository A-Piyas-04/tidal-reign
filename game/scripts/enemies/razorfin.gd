class_name Razorfin
extends Enemy
## Fast aquatic predator. Circles the player, coils as a warning, then charges
## in a straight line that a dash or a side-step beats. It never leaves water.

@export var circle_radius: float = 8.0
@export var charge_speed: float = 18.0
@export var charge_time: float = 0.75
@export var bite_reach: float = 1.7
## Keeps the body below the surface.
@export var minimum_depth: float = 1.2

var _orbit_side: float = 1.0
var _orbit_height: float = 0.0
var _charge: Vector3 = Vector3.FORWARD
var _has_bitten: bool = false
var _home: Vector3 = Vector3.ZERO


func _ready() -> void:
	super()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_orbit_side = 1.0 if randf() < 0.5 else -1.0
	_orbit_height = randf_range(-1.5, 2.0)
	_home = global_position


func _physics_process(delta: float) -> void:
	super(delta)
	var depth := WaterRegion.depth_at(global_position)
	if state != State.GRASPED and state != State.DEAD and depth < minimum_depth and depth > -INF:
		velocity.y = minf(velocity.y, (depth - minimum_depth) * 5.0)


func _idle(delta: float) -> void:
	var goal := _home + Vector3(sin(_state_time * 0.4) * 7.0, sin(_state_time * 0.7), cos(_state_time * 0.4) * 7.0)
	if not patrol_points.is_empty():
		goal = patrol_points[_patrol_index]
		if global_position.distance_to(goal) < 2.0:
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
	_swim_to(goal, tuning.move_speed, delta)


func _hunt(delta: float) -> void:
	if target == null:
		return
	var centre := target.get_aim_point() if _sees_target else last_seen
	var offset := global_position - centre
	offset.y = 0.0
	if offset.length() < 0.5:
		offset = global_basis.z
	var ahead := offset.normalized().rotated(Vector3.UP, _orbit_side * 0.7) * circle_radius
	_swim_to(centre + ahead + Vector3.UP * _orbit_height, tuning.chase_speed, delta)


func _can_attack() -> bool:
	# Leaving the water is a real escape.
	return super() and target.water_depth > 0.6


func _on_telegraph_started() -> void:
	Audio.play(&"razorfin_charge", self)


func _telegraph(delta: float) -> void:
	# Back up slightly and lock on, but stop tracking before the strike.
	if target and _state_time < _state_length * 0.75:
		var lead := target.get_aim_point() + target.velocity * 0.12
		_charge = (lead - global_position).normalized()
	_face(_charge, delta, 9.0)
	steer(-_charge * 1.8, delta)


func _attack(_delta: float) -> void:
	if _state_time < 0.02:
		_has_bitten = false
		if visual:
			visual.play_action(&"attack")
	velocity = _charge * charge_speed
	if not _has_bitten and target and global_position.distance_to(target.get_aim_point()) < bite_reach:
		_has_bitten = true
		Audio.play(&"razorfin_bite", global_position)
		target.receive_hit(HitInfo.create(tuning.damage, &"bite", target.get_aim_point(), _charge * 7.0, self, tuning.attack_stagger))
	if _state_time >= charge_time or get_slide_collision_count() > 0:
		_orbit_side = -_orbit_side
		finish_attack()


func _recover(delta: float) -> void:
	steer(-global_basis.z * tuning.move_speed, delta)


func _drift(delta: float) -> void:
	velocity = velocity.lerp(Vector3.UP * (-0.8 if state == State.DEAD else 0.0), 1.0 - exp(-1.8 * delta))
	if state == State.DEAD:
		rotation.z = lerp_angle(rotation.z, PI * 0.9, 1.0 - exp(-1.2 * delta))


func _swim_to(goal: Vector3, speed: float, delta: float) -> void:
	var direction := (goal - global_position).normalized()
	direction = _avoid(direction)
	_face(velocity.normalized() if velocity.length() > 0.5 else direction, delta, tuning.turn_speed)
	steer(direction * speed, delta)


## Slides along obstacles found ahead instead of pressing into them.
func _avoid(direction: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + direction * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return direction
	var normal: Vector3 = hit["normal"]
	return (direction.slide(normal) + normal * 0.6).normalized()


func _face(direction: Vector3, delta: float, speed: float) -> void:
	if direction.length_squared() < 0.01 or absf(direction.y) > 0.98:
		return
	var goal := Basis.looking_at(direction)
	basis = Basis(basis.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), 1.0 - exp(-speed * delta)))
