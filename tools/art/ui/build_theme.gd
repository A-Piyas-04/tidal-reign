extends SceneTree
## Builds res://assets/ui/theme.tres. Run:
## python tools/gd.py headless -s ../tools/art/ui/build_theme.gd

const NAVY := Color(0.016, 0.055, 0.105)
const PANEL := Color(0.02, 0.075, 0.14, 0.9)
const SILVER := Color(0.8, 0.87, 0.92)
const TEXT := Color(0.9, 0.95, 0.98)
const MUTED := Color(0.6, 0.72, 0.8)
const CYAN := Color(0.33, 0.88, 1.0)


func _init() -> void:
	var body: Font = load("res://assets/ui/fonts/Barlow-Medium.ttf")
	var strong: Font = load("res://assets/ui/fonts/Barlow-SemiBold.ttf")
	var title := FontVariation.new()
	title.base_font = load("res://assets/ui/fonts/Cinzel.ttf")
	title.variation_opentype = {"wght": 600}
	title.spacing_glyph = 2
	var theme := Theme.new()
	theme.default_font = body
	theme.default_font_size = 22
	theme.set_color("font_color", "Label", TEXT)
	for entry: Array in [["TitleLabel", title, 92, TEXT], ["HeadingLabel", title, 44, TEXT], ["SubheadingLabel", title, 27, SILVER], ["StrongLabel", strong, 22, TEXT], ["SmallLabel", body, 18, MUTED], ["KeyLabel", strong, 18, NAVY], ["SubtitleLabel", body, 28, TEXT], ["SpeakerLabel", strong, 22, CYAN]]:
		theme.set_type_variation(entry[0], "Label")
		theme.set_font("font", entry[0], entry[1])
		theme.set_font_size("font_size", entry[0], entry[2])
		theme.set_color("font_color", entry[0], entry[3])
	for kind in ["SubtitleLabel", "SpeakerLabel", "StrongLabel", "SubheadingLabel", "TitleLabel"]:
		theme.set_color("font_shadow_color", kind, Color(0, 0.02, 0.05, 0.75))
		theme.set_constant("shadow_offset_x", kind, 0)
		theme.set_constant("shadow_offset_y", kind, 2)
		theme.set_constant("shadow_outline_size", kind, 6)
	# Spoken lines sit on a dark band that fades at its ends, so they read over a bright sea.
	for kind in ["SubtitleLabel", "SpeakerLabel"]:
		theme.set_stylebox("normal", kind, _band(kind == "SpeakerLabel"))

	theme.set_font("font", "Button", strong)
	theme.set_font_size("font_size", "Button", 26)
	theme.set_color("font_color", "Button", SILVER)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(MUTED, 0.45))
	theme.set_stylebox("normal", "Button", _line(Color(SILVER, 0.0), Color(NAVY, 0.0)))
	theme.set_stylebox("disabled", "Button", _line(Color(SILVER, 0.0), Color(NAVY, 0.0)))
	theme.set_stylebox("hover", "Button", _line(CYAN, Color(0.1, 0.42, 0.62, 0.42)))
	theme.set_stylebox("focus", "Button", _line(CYAN, Color(0.1, 0.42, 0.62, 0.3)))
	theme.set_stylebox("pressed", "Button", _line(Color.WHITE, Color(0.16, 0.6, 0.8, 0.6)))
	for kind in ["OptionButton", "CheckButton"]:
		theme.set_font_size("font_size", kind, 22)
		for state in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]:
			var lit: bool = state in ["hover", "focus", "hover_pressed"]
			theme.set_stylebox(state, kind, _box(Color(0.05, 0.16, 0.26, 0.85), CYAN if lit else Color(SILVER, 0.18), 1, 4, 14, 8))

	theme.set_stylebox("panel", "PanelContainer", _box(PANEL, Color(SILVER, 0.3), 1, 4, 36, 30))
	theme.set_stylebox("panel", "PopupMenu", _box(Color(PANEL, 1.0), Color(SILVER, 0.3), 1, 4, 10, 8))
	theme.set_type_variation("KeyPanel", "PanelContainer")
	theme.set_stylebox("panel", "KeyPanel", _box(Color(SILVER, 0.95), Color.WHITE, 1, 5, 9, 1))
	theme.set_type_variation("CardPanel", "PanelContainer")
	theme.set_stylebox("panel", "CardPanel", _box(Color(0.015, 0.06, 0.12, 0.72), Color(CYAN, 0.55), 1, 4, 26, 18))

	theme.set_stylebox("slider", "HSlider", _box(Color(0.12, 0.24, 0.34), Color(SILVER, 0.2), 1, 4, 0, 4))
	theme.set_stylebox("grabber_area", "HSlider", _box(Color(0.14, 0.6, 0.8), CYAN, 0, 4, 0, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box(CYAN, CYAN, 0, 4, 0, 4))
	theme.set_stylebox("tab_selected", "TabContainer", _line(CYAN, Color(0.1, 0.42, 0.62, 0.35)))
	theme.set_stylebox("tab_unselected", "TabContainer", _line(Color(SILVER, 0.2), Color(NAVY, 0.0)))
	theme.set_stylebox("tab_hovered", "TabContainer", _line(SILVER, Color(NAVY, 0.3)))
	theme.set_stylebox("tab_focus", "TabContainer", _line(Color.WHITE, Color(NAVY, 0.0)))
	theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	theme.set_font("font", "TabContainer", strong)
	theme.set_constant("side_margin", "TabContainer", 0)
	print(ResourceSaver.save(theme, "res://assets/ui/theme.tres"))
	quit()


func _box(fill: Color, border: Color, width: int, radius: int, margin_x: float, margin_y: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box


## A fill with a bright line on the left, used for menu entries and tabs.
func _line(edge: Color, fill: Color) -> StyleBoxFlat:
	var box := _box(fill, edge, 0, 2, 24, 9)
	box.border_width_left = 3
	return box


func _band(is_top: bool) -> StyleBoxTexture:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	gradient.colors = PackedColorArray([Color(NAVY, 0.0), Color(NAVY, 0.6), Color(NAVY, 0.6), Color(NAVY, 0.0)])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	texture.width = 512
	var band := StyleBoxTexture.new()
	band.texture = texture
	band.content_margin_left = 40
	band.content_margin_right = 40
	band.content_margin_top = 8 if is_top else 0
	band.content_margin_bottom = 0 if is_top else 10
	return band
