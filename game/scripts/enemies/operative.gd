class_name Operative
extends Enemy
## Armed marine. Keeps to firing range, side-steps between bursts, and shows an
## aiming line before shooting. Deep water is fatal to them.

const BULLET: PackedScene = preload("res://scenes/enemies/bullet.tscn")

@export var burst: int = 3
@export var burst_interval: float = 0.13
@export var spread_degrees: float = 1.6
@export var melee_range: float = 1.9
@export var gravity: float = 22.0
@export var laser: MeshInstance3D

const ALERT_LINES: Array[StringName] = [&"guard_alert_1", &"guard_alert_2", &"guard_alert_3"]
const SEARCH_LINES: Array[StringName] = [&"guard_search_1", &"guard_search_2", &"guard_search_3"]

# Shared, so a group does not talk over itself.
static var _next_line: int = 0

var _agent: NavigationAgent3D
var _shots_left: int = 0
var _next_shot: float = 0.0
var _aim: Vector3 = Vector3.FORWARD
var _strafe: float = 1.0
var _strafe_time: float = 0.0
var _drowning: float = 0.0
var _travelled: float = 0.0
var _was_searching: bool = false


func _ready() -> void:
	super()
	_agent = NavigationAgent3D.new()
	_agent.radius = 0.5
	_agent.path_desired_distance = 0.7
	_agent.target_desired_distance = 1.0
	add_child(_agent)
	laser.visible = false
	alerted.connect(_call_out.bind(ALERT_LINES))


func _physics_process(delta: float) -> void:
	super(delta)
	_make_footsteps(delta)
	if state == State.GRASPED:
		return
	var depth := WaterRegion.depth_at(global_position)
	if depth > 1.3:
		velocity = velocity.lerp(Vector3.DOWN * 1.2, 1.0 - exp(-3.0 * delta))
		_drowning += delta
		if _drowning > 1.2 and is_alive():
			health.apply(HitInfo.create(9999.0, &"burst", global_position, Vector3.ZERO, Game.player))
	else:
		_drowning = 0.0
		velocity.y -= gravity * delta


func _idle(delta: float) -> void:
	if patrol_points.is_empty():
		_walk(Vector3.ZERO, delta)
		return
	var goal := patrol_points[_patrol_index]
	if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 1.2:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
	_travel(goal, tuning.move_speed, delta, true)


func _hunt(delta: float) -> void:
	if target == null:
		return
	if not _sees_target and _unseen_time > 2.0 and not _was_searching:
		_was_searching = true
		_call_out(SEARCH_LINES)
	elif _sees_target:
		_was_searching = false
	if not _sees_target:
		_travel(last_seen, tuning.chase_speed, delta, true)
		return
	var offset := target.global_position - global_position
	turn_to(offset, delta)
	var distance := offset.length()
	_strafe_time -= delta
	if _strafe_time <= 0.0:
		_strafe_time = randf_range(0.8, 1.8)
		_strafe = [-1.0, 0.0, 1.0].pick_random()
	if distance > tuning.preferred_range.y:
		_travel(target.global_position, tuning.chase_speed, delta, false)
	elif distance < tuning.preferred_range.x and distance > melee_range:
		_walk_safely(-offset.normalized() * tuning.move_speed, delta)
	else:
		_walk_safely(offset.normalized().cross(Vector3.UP) * _strafe * tuning.move_speed * 0.7, delta)


func _on_telegraph_started() -> void:
	laser.visible = true


func _telegraph(delta: float) -> void:
	_walk(Vector3.ZERO, delta)
	if target == null:
		return
	# The aim lags behind and settles, so moving sideways beats it.
	var wanted := (target.get_aim_point() - visual.get_muzzle()).normalized()
	_aim = _aim.slerp(wanted, 1.0 - exp(-7.0 * delta)) if _state_time > 0.05 else wanted
	turn_to(_aim, delta, tuning.turn_speed * 1.6)
	_draw_laser()


func _attack(delta: float) -> void:
	_walk(Vector3.ZERO, delta)
	if _state_time < 0.02:
		_shots_left = burst
		_next_shot = 0.0
		if target and distance_to_target() < melee_range:
			_strike()
			return
	_draw_laser()
	_next_shot -= delta
	if _next_shot > 0.0:
		return
	if _shots_left <= 0:
		laser.visible = false
		finish_attack()
		return
	_shots_left -= 1
	_next_shot = burst_interval
	_fire()


func _recover(delta: float) -> void:
	laser.visible = false
	_hunt(delta)


func _drift(delta: float) -> void:
	laser.visible = false
	if is_on_floor():
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 18.0 * delta)
		velocity = Vector3(flat.x, velocity.y, flat.z)


func _strike() -> void:
	visual.play_action(&"attack")
	laser.visible = false
	var push := (target.global_position - global_position).normalized() * 6.0 + Vector3.UP * 2.0
	target.receive_hit(HitInfo.create(tuning.damage * 1.5, &"shock", target.get_aim_point(), push, self, 0.35))
	finish_attack()


func _fire() -> void:
	var muzzle := visual.get_muzzle()
	var side := _aim.cross(Vector3.UP).normalized()
	var spread := deg_to_rad(spread_degrees)
	var direction := _aim.rotated(side, randf_range(-spread, spread)).rotated(Vector3.UP, randf_range(-spread, spread))
	var bullet: EnemyProjectile = BULLET.instantiate()
	get_tree().current_scene.add_child(bullet)
	bullet.launch(muzzle, direction, tuning.projectile_speed, tuning.damage, &"bullet", self, tuning.attack_stagger)
	visual.play_action(&"fire")
	Fx.spawn(&"muzzle_flash", muzzle, direction)
	Audio.play(&"rifle_fire", muzzle)


func _draw_laser() -> void:
	var muzzle := visual.get_muzzle()
	var query := PhysicsRayQueryParameters3D.create(muzzle, muzzle + _aim * tuning.attack_range * 1.4, 0b11)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = hit["position"] if hit else query.to
	var length := maxf(muzzle.distance_to(end), 0.05)
	laser.global_transform = Transform3D(Basis.looking_at(_aim).scaled_local(Vector3(1.0, 1.0, length)), muzzle.lerp(end, 0.5))


func _travel(goal: Vector3, speed: float, delta: float, face_path: bool) -> void:
	_agent.target_position = goal
	var next := _agent.get_next_path_position() if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) > 0 else goal
	var direction := next - global_position
	direction.y = 0.0
	if direction.length() < 0.05 or _agent.is_navigation_finished() and goal.distance_to(global_position) < 1.2:
		_walk(Vector3.ZERO, delta)
		return
	if face_path:
		turn_to(direction, delta)
	_walk_safely(direction.normalized() * speed, delta)


## Refuses steps that would walk off an edge.
func _walk_safely(goal: Vector3, delta: float) -> void:
	if goal.length() > 0.1 and is_on_floor():
		var ahead := global_position + goal.normalized() * 0.9 + Vector3.UP * 0.6
		var query := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 2.2, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or WaterRegion.depth_at(hit["position"]) > 0.9:
			goal = Vector3.ZERO
	_walk(goal, delta)


func _walk(goal: Vector3, delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(goal, tuning.acceleration * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)


func _call_out(lines: Array[StringName]) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_line:
		return
	_next_line = now + 14_000
	Audio.say(lines.pick_random())


func _make_footsteps(delta: float) -> void:
	if not is_on_floor() or not is_alive():
		return
	_travelled += Vector2(velocity.x, velocity.z).length() * delta
	if _travelled < 1.7:
		return
	_travelled = 0.0
	var ground := get_last_slide_collision()
	var surface: String = "metal"
	if ground and ground.get_collider() is Node:
		surface = (ground.get_collider() as Node).get_meta(&"surface", "metal")
	Audio.play(StringName("footstep_" + surface), global_position)
