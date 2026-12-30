class_name DodgeCues
extends Control
## Tells the player when to dodge and where from. A star closes on whoever is about
## to strike, an arrow round the middle of the view points to them, and an arc
## shows where a blow came from.

const WARN := Color(1.0, 0.83, 0.32)
const NOW := Color(1.0, 0.36, 0.2)
const HURT := Color(1.0, 0.22, 0.16)
const SAVED := Color(0.55, 0.96, 1.0)
const RADIUS := 168.0
const HURT_TIME := 1.0
const SAVED_TIME := 0.55

var player: Player

## Each blow on its way: [attacker, seconds left, seconds at first].
var _threats: Array[Array] = []
## Each blow taken: [where from, seconds left].
var _blows: Array[Array] = []
var _saved: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func attach(to: Player) -> void:
	player = to
	player.threatened.connect(func(attacker: Node3D, seconds: float) -> void:
		_threats.append([attacker, seconds, maxf(seconds, 0.05)]))
	player.hurt.connect(_on_hurt)
	player.dodged_well.connect(func() -> void:
		_saved = SAVED_TIME
		_threats.clear())


## How many blows are being announced right now.
func count() -> int:
	return _threats.size()


func _on_hurt(hit: HitInfo) -> void:
	var from := hit.source.global_position if hit.source else player.global_position - hit.impulse
	_blows.append([from, HURT_TIME])


func _process(delta: float) -> void:
	for threat in _threats:
		threat[1] -= delta
	for blow in _blows:
		blow[1] -= delta
	_threats = _threats.filter(func(threat: Array) -> bool: return is_instance_valid(threat[0]) and threat[1] > -0.12)
	_blows = _blows.filter(func(blow: Array) -> bool: return blow[1] > 0.0)
	_saved = maxf(_saved - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(player):
		return
	var middle := size * 0.5
	for threat in _threats:
		var near := 1.0 - clampf(threat[1] / threat[2], 0.0, 1.0)
		var fade := clampf(1.0 + threat[1] / 0.12, 0.0, 1.0)
		var color := WARN.lerp(NOW, near)
		var point := _point_of(threat[0])
		_draw_arrow(middle, _bearing(camera, point), near, Color(color, fade))
		if not camera.is_position_behind(point):
			_draw_star(camera.unproject_position(point), near, Color(color, fade))
	for blow in _blows:
		var left: float = blow[1] / HURT_TIME
		var angle := _bearing(camera, blow[0])
		draw_arc(middle, RADIUS + 26.0, angle - 0.42, angle + 0.42, 20, Color(0.1, 0.0, 0.0, left * 0.5), 15.0, true)
		draw_arc(middle, RADIUS + 26.0, angle - 0.4, angle + 0.4, 20, Color(HURT, left), 9.0, true)
	if _saved > 0.0:
		var gone := 1.0 - _saved / SAVED_TIME
		draw_arc(middle, lerpf(60.0, 300.0, sqrt(gone)), 0.0, TAU, 64, Color(SAVED, (1.0 - gone) * 0.8), lerpf(9.0, 1.5, gone), true)


## A ring that closes on the attacker, with a four-pointed flash inside it.
func _draw_star(at: Vector2, near: float, color: Color) -> void:
	var ring := lerpf(78.0, 24.0, near)
	draw_arc(at, ring, 0.0, TAU, 40, Color(0.0, 0.0, 0.0, 0.35 * color.a), 7.0, true)
	draw_arc(at, ring, 0.0, TAU, 40, color, 3.5, true)
	var reach := lerpf(20.0, 46.0, near)
	for turn in 4:
		var way := Vector2.UP.rotated(turn * PI * 0.5)
		var side := way.orthogonal() * lerpf(3.0, 7.0, near)
		draw_colored_polygon([at + way * reach, at + side, at - side], Color(color, color.a * 0.9))
	draw_circle(at, lerpf(4.0, 9.0, near), Color(1.0, 0.97, 0.88, color.a))


func _draw_arrow(middle: Vector2, angle: float, near: float, color: Color) -> void:
	var way := Vector2.from_angle(angle)
	var side := way.orthogonal()
	var base := middle + way * RADIUS
	var grow := lerpf(0.75, 1.25, near)
	var tip := base + way * 34.0 * grow
	var shape: PackedVector2Array = [tip, base + side * 22.0 * grow, base + way * 9.0 * grow, base - side * 22.0 * grow]
	var shade: PackedVector2Array = [tip + way * 5.0, base + side * 28.0 * grow - way * 3.0, base + way * 5.0 * grow, base - side * 28.0 * grow - way * 3.0]
	draw_colored_polygon(shade, Color(0.0, 0.0, 0.0, 0.4 * color.a))
	draw_colored_polygon(shape, color)


## Where a place lies around the hero as the camera sees it: ahead is up.
static func _bearing(camera: Camera3D, point: Vector3) -> float:
	var local := camera.global_basis.inverse() * (point - Game.player.get_aim_point())
	if Vector2(local.x, local.z).length() < 0.3:
		return -PI * 0.5
	return atan2(local.z, local.x)


static func _point_of(attacker: Node3D) -> Vector3:
	return attacker.call(&"get_aim_point") if attacker.has_method(&"get_aim_point") else attacker.global_position
