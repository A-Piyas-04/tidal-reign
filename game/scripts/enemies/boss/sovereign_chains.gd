class_name SovereignChains
extends Node3D
## The chains that hold the Sovereign until the fight. Each runs from an anchor in
## the floor to the creature. When the fight starts they snap, fall and stay.

const PITCH := 0.8
const GRAVITY := 5.0
const SETTLE_TIME := 6.0

@export var encounter: Encounter
@export var link: Mesh
## One polyline per chain, from its anchor to the end that lets go, in local space.
@export var paths: Array[PackedVector3Array] = []
## How far a chain sags between its ends while it is tight.
@export var sag: float = 0.25
@export var floor_height: float = 0.12

var _chains: Array[_Chain] = []
var _time: float = 0.0


class _Chain:
	var points: PackedVector3Array
	var before: PackedVector3Array
	var links: MultiMesh
	var delay: float
	var is_loose: bool = false


func _ready() -> void:
	set_physics_process(false)
	for path in paths:
		_chains.append(_hang(path))
	encounter.started.connect(_snap)


func _hang(path: PackedVector3Array) -> _Chain:
	var curve := Curve3D.new()
	for point in path:
		curve.add_point(point)
	var chain := _Chain.new()
	chain.delay = _chains.size() * 0.16
	var length := curve.get_baked_length()
	var count := maxi(roundi(length / PITCH), 2)
	for i in count + 1:
		var share := float(i) / count
		chain.points.append(curve.sample_baked(length * share) + Vector3.DOWN * sin(share * PI) * sag)
	chain.before = chain.points.duplicate()
	chain.links = MultiMesh.new()
	chain.links.transform_format = MultiMesh.TRANSFORM_3D
	chain.links.mesh = link
	chain.links.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.multimesh = chain.links
	view.custom_aabb = AABB(path[0] - Vector3.ONE * length, Vector3.ONE * length * 2.0)
	add_child(view)
	_draw(chain)
	return chain


func _snap() -> void:
	_time = 0.0
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time += delta
	for chain in _chains:
		if _time < chain.delay:
			continue
		if not chain.is_loose:
			_let_go(chain)
		_fall(chain, delta)
		_draw(chain)
	if _time > SETTLE_TIME:
		set_physics_process(false)


func _let_go(chain: _Chain) -> void:
	chain.is_loose = true
	var count := chain.points.size()
	# The strain whips the free end back towards the anchor.
	var recoil := (chain.points[0] - chain.points[count - 1]).normalized() * 0.12 + Vector3.UP * 0.05
	for i in range(1, count):
		chain.before[i] = chain.points[i] - recoil * pow(float(i) / count, 2.0)
	var end := to_global(chain.points[count - 1])
	Fx.spawn(&"drone_sparks", end)
	Fx.spawn(&"bubbles_burst", end, Vector3.UP, 1.5)
	Audio.play(&"metal_groan", end)


func _fall(chain: _Chain, delta: float) -> void:
	var points := chain.points
	var step := Vector3.DOWN * GRAVITY * delta * delta
	for i in range(1, points.size()):
		var here := points[i]
		var grip := 0.8 if here.y <= floor_height + 0.01 else 0.985
		points[i] = here + (here - chain.before[i]) * grip + step
		chain.before[i] = here
	for pass_number in 6:
		for i in points.size() - 1:
			var offset := points[i + 1] - points[i]
			var push := offset * (1.0 - PITCH / maxf(offset.length(), 0.01)) * 0.5
			if i > 0:
				points[i] += push
				points[i + 1] -= push
			else:
				points[i + 1] -= push * 2.0
	for i in range(1, points.size()):
		points[i].y = maxf(points[i].y, floor_height)
	chain.points = points


func _draw(chain: _Chain) -> void:
	for i in chain.points.size() - 1:
		var along := (chain.points[i + 1] - chain.points[i]).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var basis := Basis(side, along.cross(side), along)
		# Every other link is turned a quarter, as in a real chain.
		if i % 2 == 1:
			basis = basis.rotated(along, PI * 0.5)
		chain.links.set_instance_transform(i, Transform3D(basis, (chain.points[i] + chain.points[i + 1]) * 0.5))
