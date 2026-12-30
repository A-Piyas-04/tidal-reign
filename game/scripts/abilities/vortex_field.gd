class_name VortexField
extends Node3D
## The working part of the Vortex. It stays with the player, drags enemies in,
## carries them round and hurts them all the while. A caught enemy cannot act.
## Heavy targets that refuse to be caught only take the damage.

const CHURN_INTERVAL := 0.12

@export_flags_3d_physics var target_mask: int = 0b1000100
@export var pulse_interval: float = 0.25
## Share of the damage dealt while it turns; the rest lands in the burst.
@export_range(0.0, 1.0) var pulse_share: float = 0.7
## Circle that caught enemies are carried round on, and their speed there.
@export var orbit_radius: float = 4.4
@export var orbit_speed: float = 11.0
## Reach above and below the player.
@export var half_height: float = 8.0

var _next_churn: float = 0.0
var _definition: AbilityDefinition
var _source: Player
var _time: float = 0.0
var _next_pulse: float = 0.0
var _visual: Node3D
var _loop: int = 0
## Caught enemies and how long each has been held.
var _held: Dictionary[Node3D, float] = {}


func begin(source: Player, definition: AbilityDefinition) -> void:
	_definition = definition
	_source = source
	global_position = source.get_aim_point()
	_visual = EffectLibrary.create(&"water_vortex")
	if _visual:
		add_child(_visual)
		_visual.top_level = true
		_call_visual(&"set_radius", [definition.radius])
		_place_visual()
	_loop = Audio.start_loop(&"vortex_loop", self)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_source):
		queue_free()
		return
	_time += delta
	global_position = _source.get_aim_point()
	_place_visual()
	_catch()
	for body: Node3D in _held.keys():
		_carry(body, delta)
	if _time >= _next_pulse:
		_next_pulse += pulse_interval
		var damage := _definition.damage * pulse_share * pulse_interval / _definition.duration
		for body in Targeting.one_each(_bodies(), false):
			_hit(body, damage, Vector3.ZERO, 0.0)
	# The water it stands in churns. More patches than this turn the sea white.
	if _time >= _next_churn:
		_next_churn += CHURN_INTERVAL
		WaterRegion.disturb(global_position + _around(_time * 5.0) * randf_range(1.0, orbit_radius), 1.6, 0.35)


## Throws everything outwards and disappears.
func burst() -> void:
	set_physics_process(false)
	var bodies := _bodies()
	for body: Node3D in _held.keys():
		if is_instance_valid(body) and not bodies.has(body):
			bodies.append(body)
	for body in Targeting.one_each(bodies, false):
		var out := Targeting.aim_point(body) - global_position
		var push := (Vector3(out.x, 0.0, out.z).normalized() + Vector3.UP * 0.55).normalized() * _definition.force * 2.4
		if _held.has(body) and body.has_method(&"end_caught"):
			body.call(&"end_caught", push)
		_hit(body, _definition.damage * (1.0 - pulse_share), push, _definition.stagger)
	_held.clear()
	Audio.stop_loop(_loop, 0.2)
	Audio.play(&"vortex_end", global_position)
	Fx.spawn(&"vortex_burst", global_position, Vector3.UP, 1.5)
	Fx.shake(0.45)
	if _visual and _visual.has_method(&"finish"):
		# The water falls back by itself.
		_visual.call(&"finish")
		_visual.connect(&"finished", queue_free)
	else:
		queue_free()


func _exit_tree() -> void:
	Audio.stop_loop(_loop, 0.2)
	for body: Node3D in _held.keys():
		if is_instance_valid(body) and body.has_method(&"end_caught"):
			body.call(&"end_caught", Vector3.ZERO)
	_held.clear()


func _bodies() -> Array[Node3D]:
	var shape := CylinderShape3D.new()
	shape.radius = _definition.radius
	shape.height = half_height * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = target_mask
	var bodies: Array[Node3D] = []
	for result in get_world_3d().direct_space_state.intersect_shape(query, 32):
		var body := result["collider"] as Node3D
		if body and not bodies.has(body):
			bodies.append(body)
	return bodies


func _catch() -> void:
	for body in _bodies():
		if _held.has(body) or not body.has_method(&"begin_caught"):
			continue
		if Targeting.has_line_of_sight(_source, global_position, Targeting.aim_point(body), body) and body.call(&"begin_caught", self):
			_held[body] = 0.0


## Swings a body round the player: inwards first, then along the circle, rising
## and sinking as it goes.
func _carry(body: Node3D, delta: float) -> void:
	if not is_instance_valid(body) or not body.is_inside_tree() or (body.has_method(&"is_alive") and not body.call(&"is_alive")):
		_held.erase(body)
		return
	_held[body] += delta
	var held := _held[body]
	var seed := float(body.get_instance_id() % 97)
	var offset := body.global_position - global_position
	var out := Vector3(offset.x, 0.0, offset.z)
	var distance := out.length()
	out = out / distance if distance > 0.1 else _around(seed)
	var ring := orbit_radius + sin(seed) * 0.9
	var height := 0.6 + sin(_time * 1.7 + seed) * 1.5
	var grip := smoothstep(0.0, 0.7, held)
	var goal := out.cross(Vector3.UP) * -orbit_speed * grip
	goal += out * clampf((ring - distance) * 2.6, -11.0, 7.0)
	goal.y = clampf((height - offset.y) * 2.4, -7.0, 7.0)
	body.call(&"move_caught", goal * lerpf(0.45, 1.0, grip), delta)


func _hit(body: Node3D, damage: float, push: Vector3, stagger: float) -> void:
	var source: Node3D = _source if is_instance_valid(_source) else null
	HitInfo.deliver(body, HitInfo.create(damage, &"burst", Targeting.aim_point(body), push, source, stagger))


func _place_visual() -> void:
	if _visual == null:
		return
	_visual.global_position = _source.global_position
	_call_visual(&"set_strength", [smoothstep(0.0, 0.8, _time)])
	_call_visual(&"set_water", [_source.global_position.y + _source.water_depth, _source.is_submerged()])


func _call_visual(method: StringName, arguments: Array) -> void:
	if _visual.has_method(method):
		_visual.callv(method, arguments)


func _around(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))
