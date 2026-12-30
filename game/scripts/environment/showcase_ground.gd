@tool
class_name ShowcaseGround
extends MeshInstance3D
## Generated beach and seabed for the showcase scenes. Not for levels.

enum Shape { COAST, SEABED }

@export var shape: Shape = Shape.COAST
@export var width: float = 160.0
@export var cells: int = 200
@export var floor_height: float = -9.0
@export var ground_material: Material

var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 0.03
	_noise.fractal_octaves = 4
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in cells + 1:
		for x in cells + 1:
			var place := Vector2(float(x) / cells - 0.5, float(z) / cells - 0.5) * width
			tool.add_vertex(Vector3(place.x, height_at(place), place.y))
	for z in cells:
		for x in cells:
			var corner := z * (cells + 1) + x
			for index: int in [corner, corner + 1, corner + cells + 1, corner + 1, corner + cells + 2, corner + cells + 1]:
				tool.add_index(index)
	tool.generate_normals()
	mesh = tool.commit()
	material_override = ground_material


func height_at(place: Vector2) -> float:
	var bumps := _noise.get_noise_2dv(place)
	if shape == Shape.SEABED:
		return floor_height + bumps * 2.2 + maxf(_noise.get_noise_2dv(place * 0.4 + Vector2(90, 10)), 0.0) * 5.0
	# The beach climbs towards +z, with a gentle bay.
	var inland := place.y - 8.0 + sin(place.x * 0.045) * 7.0 + bumps * 7.0
	var height := inland * 0.13 if inland < 14.0 else 1.82 + (inland - 14.0) * 0.24
	height = maxf(height, floor_height + bumps * 2.0)
	return height + bumps * 0.35 + maxf(-inland - 26.0, 0.0) * 0.0
