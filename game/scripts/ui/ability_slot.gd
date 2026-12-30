class_name AbilitySlot
extends VBoxContainer
## One ability on the HUD: icon, cooldown sweep and its button.

const SHADER: Shader = preload("res://shaders/ui/ability_slot.gdshader")

var _ability: Ability
var _material: ShaderMaterial
var _flash: float = 0.0
var _was_ready: bool = true
var _key: Label
var _seconds: Label


func setup(ability: Ability) -> void:
	_ability = ability
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 6)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var face := ColorRect.new()
	face.custom_minimum_size = Vector2(74, 74)
	face.material = _material
	add_child(face)
	var icon := TextureRect.new()
	icon.texture = ability.definition.icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 17)
	face.add_child(icon)
	_seconds = Label.new()
	_seconds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seconds.add_theme_font_size_override(&"font_size", 30)
	_seconds.add_theme_constant_override(&"outline_size", 8)
	_seconds.add_theme_color_override(&"font_outline_color", Color(0.0, 0.04, 0.1, 0.9))
	face.add_child(_seconds)
	var cap := PanelContainer.new()
	cap.theme_type_variation = &"KeyPanel"
	cap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_key = Label.new()
	_key.theme_type_variation = &"KeyLabel"
	cap.add_child(_key)
	add_child(cap)
	flash()


func flash() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	if _ability == null:
		return
	var definition := _ability.definition
	var ready := 1.0 - _ability.cooldown_left / maxf(definition.cooldown, 0.01)
	# Very short cooldowns would only flicker, so they always show as ready.
	if definition.cooldown < 1.0:
		ready = 1.0
	if _ability is Vortex and _ability.is_active:
		# Runs down while the whirlpool lasts.
		ready = (_ability as Vortex).time_left() / definition.duration
	if ready >= 1.0 and not _was_ready:
		flash()
	_was_ready = ready >= 1.0
	_flash = move_toward(_flash, 0.0, delta * 2.5)
	_material.set_shader_parameter(&"ready", clampf(ready, 0.0, 1.0))
	_material.set_shader_parameter(&"active", float(_ability.is_active))
	_material.set_shader_parameter(&"affordable", float(_ability.player.stamina.can_spend(definition.stamina_cost)))
	_material.set_shader_parameter(&"flash", _flash)
	_seconds.text = str(ceili(_ability.cooldown_left)) if definition.cooldown >= 5.0 and _ability.cooldown_left > 0.0 and not _ability.is_active else ""
	_key.text = InputPrompt.label(definition.input_action)
