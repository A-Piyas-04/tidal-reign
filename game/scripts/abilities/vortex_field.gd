class_name VortexField
extends Node3D
## Pulls enemies and loose objects to its centre, then bursts. Heavy targets
## decide for themselves how much of the pull they feel, in receive_hit.

@export_flags_3d_physics var target_mask: int = 0b1000100
@export var pulse_interval: float = 0.2
@export var swirl: float = 0.55
## Share of the damage dealt by the pulses; the rest lands in the burst.
@export_range(0.0, 1.0) var pulse_share: float = 0.5

var _definition: AbilityDefinition
var _source: Player
var _time: float = 0.0
var _next_pulse: float = 0.0
var _visual: Node3D
var _loop: int = 0


func begin(at: Vector3, definition: AbilityDefinition, source: Player) -> void:
	global_position = at
	_definition = definition
	_source = source
	_visual = EffectLibrary.create(&"water_vortex")
	if _visual:
		add_child(_visual)
		if _visual.has_method(&"set_radius"):
			_visual.call(&"set_radius", definition.radius)
	_loop = Audio.start_loop(&"vortex_loop", self)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time += delta
	if _time >= _definition.duration:
		_burst()
	elif _time >= _next_pulse:
		_next_pulse += pulse_interval
		var damage := _definition.damage * pulse_share * pulse_interval / _definition.duration
		for body in _bodies():
			_hit(body, damage, true)


func _bodies() -> Array[Node3D]:
	var shape := SphereShape3D.new()
	shape.radius = _definition.radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = target_mask
	var bodies: Array[Node3D] = []
	for result in get_world_3d().direct_space_state.intersect_shape(query, 24):
		var body := result["collider"] as Node3D
		if body and not bodies.has(body):
			bodies.append(body)
	return bodies


func _hit(body: Node3D, damage: float, inward: bool) -> void:
	var offset := global_position - Targeting.aim_point(body)
	var direction := offset.normalized() if offset.length() > 0.2 else Vector3.UP
	var push := (direction + direction.cross(Vector3.UP) * swirl).normalized() * _definition.force
	if not inward:
		push = (-direction + Vector3.UP * 0.5).normalized() * _definition.force * 2.0
	else:
		push *= clampf(offset.length() / 2.0, 0.1, 1.0)
	var source: Node3D = _source if is_instance_valid(_source) else null
	HitInfo.deliver(body, HitInfo.create(damage, &"burst", Targeting.aim_point(body), push, source, _definition.stagger))


func _burst() -> void:
	set_physics_process(false)
	for body in _bodies():
		_hit(body, _definition.damage * (1.0 - pulse_share), false)
	Audio.stop_loop(_loop, 0.2)
	Audio.play(&"vortex_end", global_position)
	Fx.spawn(&"vortex_burst", global_position)
	Fx.shake(0.3)
	queue_free()
