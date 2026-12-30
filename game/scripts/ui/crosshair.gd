class_name Crosshair
extends Control
## Aiming mark drawn in code: a dot, four ticks that close while aiming, and a
## cross that confirms a hit.

var aiming: bool = false
var available: bool = false

var _spread: float = 1.0
var _hit: float = 0.0
var _strong_hit: bool = false


func confirm_hit(strong: bool) -> void:
	_hit = 1.0
	_strong_hit = strong


func _process(delta: float) -> void:
	_spread = lerpf(_spread, 0.0 if aiming else 1.0, 1.0 - exp(-14.0 * delta))
	_hit = move_toward(_hit, 0.0, delta * 4.0)
	visible = available
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	var shade := Color(0.0, 0.03, 0.08, 0.55)
	var ink := Color(0.9, 0.98, 1.0, lerpf(0.95, 0.5, _spread))
	draw_circle(middle, 3.4, shade)
	draw_circle(middle, 2.0, ink)
	var gap := lerpf(9.0, 16.0, _spread)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(middle + direction * (gap - 1.0), middle + direction * (gap + 8.0), shade, 4.5)
		draw_line(middle + direction * gap, middle + direction * (gap + 7.0), ink, 2.0, true)
	if _hit > 0.0:
		var color := Color(1.0, 0.78, 0.35, _hit) if _strong_hit else Color(0.45, 0.93, 1.0, _hit)
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(middle + corner * 7.0, middle + corner * (13.0 + 4.0 * _hit), color, 2.5, true)
