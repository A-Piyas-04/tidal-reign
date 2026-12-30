class_name SurgeWave
extends Node3D
## The working part of the Leviathan Surge: runs straight on and strikes each thing
## in its way once. Pillars and enemies do not stop it; the ground and cliffs do.

const TARGETS := 0b1000100
const PILLAR_GROUP := &"boss_pillar"
## Length of the body that still strikes behind the head.
const BODY := 6.0

var _definition: AbilityDefinition
var _source: Player
var _direction: Vector3
var _start: Vector3
var _travelled: float = 0.0
var _is_over: bool = false
var _struck: Array[Node3D] = []
var _visual: Node3D


func launch(from: Vector3, direction: Vector3, source: Player, definition: AbilityDefinition) -> void:
	_definition = definition
	_source = source
	_direction = direction
	_start = from
	global_position = from
	_visual = EffectLibrary.create(&"leviathan_surge")
	if _visual:
		add_child(_visual)
		_visual.call(&"launch", from, direction)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if _is_over:
		return
	# Gathers way in the first moment.
	var speed := _definition.speed * smoothstep(-0.12, 0.25, _travelled / _definition.speed + delta)
	var step := speed * delta
	var stop := _blocked(step + 1.2)
	_travelled += step
	global_position = _start + _direction * _travelled
	if _visual:
		_visual.call(&"set_travel", _travelled)
	_strike()
	WaterRegion.disturb(global_position, 2.6, 0.5)
	if stop or _travelled >= _definition.range:
		_finish()


## Everything alive within reach of the front of the body, each only once.
func _strike() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = _definition.radius
	shape.height = minf(_travelled, BODY) + _definition.radius * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var middle := global_position - _direction * minf(_travelled, BODY) * 0.5
	var side := _direction.cross(Vector3.UP if absf(_direction.y) < 0.95 else Vector3.RIGHT).normalized()
	query.transform = Transform3D(Basis(side, _direction, side.cross(_direction)), middle)
	query.collision_mask = TARGETS
	var bodies: Array[Node3D] = []
	for result in get_world_3d().direct_space_state.intersect_shape(query, 32):
		var body := result["collider"] as Node3D
		if body and not _struck.has(Targeting.victim_of(body)):
			bodies.append(body)
	for body in Targeting.one_each(bodies):
		_struck.append(Targeting.victim_of(body))
		var at := Targeting.aim_point(body)
		var out := (at - middle).slide(_direction).normalized()
		var push := (_direction + out * 0.35 + Vector3.UP * 0.2).normalized() * _definition.force
		var source: Node3D = _source if is_instance_valid(_source) else null
		if HitInfo.deliver(body, HitInfo.create(_definition.damage, &"burst", at, push, source, _definition.stagger)):
			Audio.play(&"surge_hit", at)


func _blocked(reach: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + _direction * reach, 1)
	var ignored: Array[RID] = []
	for attempt in 3:
		query.exclude = ignored
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return false
		if not _is_pillar(hit["collider"]):
			return true
		ignored.append(hit["rid"])
	return false


func _is_pillar(body: Node) -> bool:
	while body:
		if body.is_in_group(PILLAR_GROUP):
			return true
		body = body.get_parent()
	return false


func _finish() -> void:
	_is_over = true
	Fx.spawn(&"surge_break", global_position, -_direction, 1.0)
	Audio.play(&"surge_hit", global_position)
	Fx.shake(0.4)
	if _visual:
		_visual.call(&"finish")
		_visual.connect(&"finished", queue_free)
	else:
		queue_free()
