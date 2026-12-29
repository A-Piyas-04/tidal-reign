class_name Hud
extends CanvasLayer
## Reads the player and displays it. Nothing in gameplay depends on the HUD.

const STATE_LABELS: Dictionary[MovementState.Id, String] = {
	MovementState.Id.GROUND: "On foot",
	MovementState.Id.AIR: "Airborne",
	MovementState.Id.SURFACE: "At the surface",
	MovementState.Id.UNDERWATER: "Underwater",
}

@export var player: Player
@export var normal_color: Color = Color(0.21, 0.78, 0.8)
@export var exhausted_color: Color = Color(0.95, 0.55, 0.3)

@onready var _name_label: Label = %CharacterName
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _stamina_label: Label = %StaminaLabel
@onready var _debug_label: Label = %DebugLabel

var _fill: StyleBoxFlat
var _profile: CharacterProfile


func _ready() -> void:
	_fill = _stamina_bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
	_stamina_bar.add_theme_stylebox_override(&"fill", _fill)
	player.stamina.changed.connect(_on_stamina_changed)
	player.character_changed.connect(_show_character)
	_on_stamina_changed(player.stamina.current, player.stamina.tuning.maximum)
	_show_character(player.character)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		_debug_label.visible = not _debug_label.visible


func _process(_delta: float) -> void:
	if not _debug_label.visible:
		return
	var depth := "no water" if player.water_depth == -INF else "%.1f m" % player.water_depth
	_debug_label.text = "%s\nSpeed  %.1f m/s\nFeet below surface  %s\n%d fps" % [
		STATE_LABELS[player.get_state_id()], player.velocity.length(), depth, Engine.get_frames_per_second(),
	]


func _show_character(profile: CharacterProfile) -> void:
	if _profile:
		_profile.changed.disconnect(_update_name)
	_profile = profile
	if _profile:
		_profile.changed.connect(_update_name)
	_update_name()


func _update_name() -> void:
	_name_label.text = _profile.display_name if _profile else ""


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current
	var exhausted := player.stamina.is_exhausted
	_fill.bg_color = exhausted_color if exhausted else normal_color
	_stamina_label.text = "Stamina: recovering" if exhausted else "Stamina"
