class_name GrabbableBody
extends RigidBody3D
## A loose object the Water Grasp can hold and throw. A thrown object hurts what
## it hits, and can explode.

signal thrown
signal broke

@export var impact_damage: float = 40.0
@export var explosive: bool = false
@export var explosion_radius: float = 4.5
@export var explosion_damage: float = 55.0
@export var break_speed: float = 9.0
## Share of gravity felt while flying, so a throw lands where it was aimed.
@export var throw_gravity: float = 0.1

var _held: bool = false
var _armed: bool = false
var _rest_gravity: float = 1.0
## Flight before the latest contact, which has already stopped the body by the
## time it is reported.
var _flight: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(&"graspable")
	collision_layer = 0b1000001
	collision_mask = 0b1000111
	contact_monitor = true
	max_contacts_reported = 4
	_rest_gravity = gravity_scale
	body_entered.connect(_on_body_entered)


func get_aim_point() -> Vector3:
	return global_position


func begin_grasp() -> bool:
	_held = true
	gravity_scale = 0.0
	sleeping = false
	return true


func move_grasped(goal: Vector3, delta: float) -> void:
	linear_velocity = WaterGrasp.pull(linear_velocity, goal - global_position, clampf(mass / 60.0, 0.0, 0.5), delta)
	angular_velocity = angular_velocity.lerp(Vector3(0.6, 1.4, 0.3), 0.1)


func end_grasp(throw_velocity: Vector3) -> void:
	_held = false
	gravity_scale = _rest_gravity
	if throw_velocity != Vector3.ZERO:
		linear_velocity = throw_velocity
		_flight = throw_velocity
		gravity_scale = _rest_gravity * throw_gravity
		_armed = true
		thrown.emit()


func receive_hit(hit: HitInfo) -> bool:
	apply_impulse(hit.impulse * mass * 0.5, hit.position - global_position)
	if explosive and hit.category != &"burst" and hit.damage >= 10.0:
		_explode.call_deferred()
	return true


func _physics_process(delta: float) -> void:
	# Float in water instead of sinking like a stone.
	var depth := WaterRegion.depth_at(global_position)
	if not _held and depth > 0.0:
		linear_velocity.y += minf(depth, 1.0) * 14.0 * delta
		linear_velocity *= 1.0 - minf(1.6 * delta, 1.0)
	if _armed:
		# Fades over a few ticks, so a sudden stop is still remembered.
		_flight = linear_velocity if linear_velocity.length() > _flight.length() * 0.9 else _flight * 0.9


func _on_body_entered(body: Node) -> void:
	if not _held:
		gravity_scale = _rest_gravity
	if not _armed or _flight.length() < break_speed * 0.5:
		return
	_armed = false
	var hit := HitInfo.create(impact_damage, &"grasp", global_position, _flight * 0.5, Game.player, 0.9)
	HitInfo.deliver(body, hit)
	if explosive:
		_explode.call_deferred()


func _explode() -> void:
	if is_queued_for_deletion():
		return
	Explosion.at(self, global_position, explosion_radius, explosion_damage)
	broke.emit()
	queue_free()
