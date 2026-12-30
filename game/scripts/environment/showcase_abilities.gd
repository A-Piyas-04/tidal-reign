class_name ShowcaseAbilities
extends Node3D
## Drives the long-lived ability effects the way the game does, for screenshots.
## Each function shows one of them at the given place in the world.

var _movers: Array[Dictionary] = []
var _freeze_in: float = INF


## Effects that stay where they are.
func hold(id: StringName, at: Vector3) -> Node3D:
	var effect := EffectLibrary.create(id)
	add_child(effect)
	effect.global_position = at
	return effect


## id is attached to a stand-in body that travels at velocity and reaches at after
## some seconds. Time stops there, for the picture, unless stop is false.
func travel(id: StringName, at: Vector3, velocity: Vector3, seconds: float, body: bool = true, stop: bool = true) -> void:
	var mover := Node3D.new()
	add_child(mover)
	if body:
		_person(mover)
	mover.look_at_from_position(at - velocity * seconds, at)
	mover.add_child(EffectLibrary.create(id))
	_movers.append({"node": mover, "velocity": velocity, "left": seconds, "stop": stop})


func swing(at: Vector3, index: int, seconds: float = 0.26) -> void:
	var stand := _stand(at)
	var trail := EffectLibrary.create(&"water_blade_trail") as BladeTrailEffect
	stand.add_child(trail)
	trail.swing(index, seconds)


func shield(at: Vector3, strength: float) -> void:
	var stand := _stand(at)
	var bubble := EffectLibrary.create(&"water_shield") as ShieldEffect
	stand.add_child(bubble)
	bubble.position = Vector3.UP * 0.95
	bubble.set_strength(strength)


func hit_shields() -> void:
	for each: ShieldEffect in find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is ShieldEffect):
		each.flash()


func tendril(from: Vector3, to: Vector3) -> void:
	_stand(from + Vector3(0.35, -1.25, 0.2))
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	(box.mesh as BoxMesh).size = Vector3.ONE * 0.6
	box.material_override = load("res://resources/materials/paint_orange.tres")
	add_child(box)
	box.global_position = to
	(hold(&"water_tendril", from) as TendrilEffect).set_endpoints(from, to)


func footprints(from: Vector3, forward: Vector3, steps: int) -> void:
	var prints := hold(&"footprints_wet", from) as WetFootprints
	for i in steps:
		prints.step(from + forward * 0.75 * i, forward, i % 2 == 0, float(i + 1) / steps)


## Stops time after this many seconds of play, so a picture shows that moment.
func freeze(seconds: float) -> void:
	Engine.time_scale = 1.0
	_freeze_in = seconds


func clear() -> void:
	Engine.time_scale = 1.0
	_freeze_in = INF
	_movers.clear()
	for child in get_children():
		child.queue_free()


func _physics_process(delta: float) -> void:
	_freeze_in -= delta
	if _freeze_in <= 0.0:
		_freeze_in = INF
		Engine.time_scale = 0.0
	for mover in _movers:
		(mover.node as Node3D).global_position += (mover.velocity as Vector3) * delta
		mover.left -= delta
		if mover.left <= 0.0 and mover.stop:
			mover.stop = false
			Engine.time_scale = 0.0


func _stand(at: Vector3) -> Node3D:
	var stand := Node3D.new()
	add_child(stand)
	stand.global_position = at
	_person(stand)
	return stand


func _person(parent: Node3D) -> void:
	var body := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = 0.26
	shape.height = 1.8
	body.mesh = shape
	body.material_override = load("res://resources/materials/paint_navy.tres")
	body.position = Vector3.UP * 0.9
	parent.add_child(body)
