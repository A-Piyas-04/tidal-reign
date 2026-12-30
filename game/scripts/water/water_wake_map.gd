class_name WaterWakeMap
extends SubViewport
## Draws fading patches of foam and raised water around the camera into a small
## texture that the water shader reads. Everything is redrawn from a list each
## frame, so nothing smears and nothing is left behind.
## Use [method WaterRegion.disturb] to add patches.

const AREA := 56.0
const PIXELS := 512
const LIMIT := 220
const LIFETIME := 3.4


class Patch:
	var position: Vector2
	var drift: Vector2
	var radius: float
	var strength: float
	var age: float
	var seed: float


var _patches: Array[Patch] = []
var _centre: Vector2
var _canvas: Node2D
var _white: ImageTexture


func _init() -> void:
	size = Vector2i(PIXELS, PIXELS)
	disable_3d = true
	transparent_bg = false
	use_hdr_2d = true
	msaa_2d = Viewport.MSAA_DISABLED
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var pixel := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
	pixel.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(pixel)
	_canvas = Node2D.new()
	var brush := ShaderMaterial.new()
	brush.shader = preload("res://shaders/water/wake_brush.gdshader")
	brush.set_shader_parameter(&"foam_texture", preload("res://assets/textures/water/foam.png"))
	_canvas.material = brush
	_canvas.draw.connect(_draw_patches)
	add_child(_canvas)


func _ready() -> void:
	RenderingServer.viewport_set_default_canvas_item_texture_filter(get_viewport_rid(), RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)


func add(point: Vector3, radius: float, strength: float, drift: Vector2) -> void:
	var patch := Patch.new()
	patch.position = Vector2(point.x, point.z)
	patch.drift = drift
	patch.radius = radius
	patch.strength = strength
	patch.seed = randf()
	_patches.append(patch)
	if _patches.size() > LIMIT:
		_patches.pop_front()


func get_map() -> ViewportTexture:
	return get_texture()


## Moves the map with the camera. Returns what the shader needs to place it:
## centre x, centre z, width and whether there is anything to draw.
func follow(eye: Vector3, delta: float) -> Vector4:
	var texel := AREA / PIXELS
	_centre = Vector2(snappedf(eye.x, texel), snappedf(eye.z, texel))
	for i in range(_patches.size() - 1, -1, -1):
		var patch := _patches[i]
		patch.age += delta
		patch.position += patch.drift * delta
		patch.drift *= exp(-0.7 * delta)
		if patch.age >= LIFETIME:
			_patches.remove_at(i)
	var busy := not _patches.is_empty()
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if busy else SubViewport.UPDATE_DISABLED
	if busy:
		_canvas.queue_redraw()
	return Vector4(_centre.x, _centre.y, AREA, 1.0 if busy else 0.0)


func _draw_patches() -> void:
	var scale := PIXELS / AREA
	for patch in _patches:
		var life := patch.age / LIFETIME
		var radius := patch.radius * (0.55 + 1.5 * sqrt(life)) * scale
		var place := (patch.position - _centre) * scale + Vector2.ONE * PIXELS * 0.5
		if place.x < -radius or place.y < -radius or place.x > PIXELS + radius or place.y > PIXELS + radius:
			continue
		# The canvas converts colours to linear, so undo that in advance.
		var data := Color(minf(patch.strength, 1.0), life, patch.seed).linear_to_srgb()
		_canvas.draw_texture_rect(_white, Rect2(place - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, data)
