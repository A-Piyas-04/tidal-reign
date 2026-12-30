class_name LevelTiles
extends RefCounted
## Many copies of kit pieces drawn as one MultiMesh per piece, with all their
## collision on one body. Fill with [method put], then call [method finish].

var _level: LevelBuilder
var _holder: Node3D
var _places: Dictionary[String, Array] = {}


func _init(level: LevelBuilder, parent: Node, tiles_name: String) -> void:
	_level = level
	_holder = level.add(Node3D.new(), parent, tiles_name) as Node3D


func put(path: String, at: Vector3, yaw: float = 0.0, stretch: Vector3 = Vector3.ONE) -> void:
	var list: Array = _places.get_or_add(path, [])
	list.append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(stretch), at))


func finish() -> void:
	var bodies: Dictionary[String, StaticBody3D] = {}
	for path in _places:
		var piece := (load(path) as PackedScene).instantiate() as Node3D
		var surface := String(piece.get_meta(&"surface", "metal"))
		if not bodies.has(surface):
			var body := StaticBody3D.new()
			body.set_meta(&"surface", surface)
			bodies[surface] = _level.add(body, _holder, "Solid" + surface.to_pascal_case())
		var title := path.get_file().get_basename().to_pascal_case()
		for child in piece.find_children("*", "", true, false):
			if child is MeshInstance3D and (child as MeshInstance3D).mesh:
				_draw(child as MeshInstance3D, _places[path], title)
			elif child is CollisionShape3D:
				for place: Transform3D in _places[path]:
					var copy := CollisionShape3D.new()
					copy.shape = (child as CollisionShape3D).shape
					copy.transform = place * (child as CollisionShape3D).transform
					_level.add(copy, bodies[surface], title)
		piece.free()


func _draw(source: MeshInstance3D, places: Array, title: String) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = source.mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, (places[i] as Transform3D) * source.transform)
	var view := MultiMeshInstance3D.new()
	view.multimesh = multi
	view.material_override = source.material_override
	_level.add(view, _holder, title)
