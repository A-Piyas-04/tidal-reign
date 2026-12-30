class_name ObjectiveMarker
extends Control
## Shows where the current objective is, clamped to the edge of the screen when
## it is out of view.

const EDGE := 90.0

## World position to mark. Set [member active] to false to hide it.
var point: Vector3 = Vector3.ZERO
var active: bool = false

@onready var _icon: TextureRect = $Icon
@onready var _distance: Label = $Distance


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var show_it := active and camera != null and Game.player != null
	modulate.a = move_toward(modulate.a, 0.9 if show_it else 0.0, delta * 3.0)
	if not show_it:
		return
	var metres := Game.player.global_position.distance_to(point)
	if metres < 4.0:
		modulate.a = move_toward(modulate.a, 0.0, delta * 8.0)
	var area := get_viewport_rect().size
	var spot := camera.unproject_position(point)
	if camera.is_position_behind(point):
		spot = area - spot
		spot.y = area.y - EDGE
	position = spot.clamp(Vector2(EDGE, EDGE), area - Vector2(EDGE, EDGE))
	_distance.text = "%d m" % roundi(metres)
	_icon.rotation = 0.0
