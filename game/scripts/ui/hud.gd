class_name Hud
extends Control
## In-game display. Reads the player and session; gameplay never depends on it.

@onready var _name_label: Label = %CharacterName
@onready var _health_bar: WaveBar = %HealthBar
@onready var _stamina_bar: WaveBar = %StaminaBar
@onready var _stamina_label: Label = %StaminaLabel
@onready var _abilities: HBoxContainer = %Abilities
@onready var _crosshair: Crosshair = %Crosshair
@onready var _vignette: ColorRect = %Vignette
@onready var _objective: Control = %Objective
@onready var _objective_label: Label = %ObjectiveLabel
@onready var _marker: ObjectiveMarker = %Marker
@onready var _prompt: Control = %Prompt
@onready var _prompt_key: Label = %PromptKey
@onready var _prompt_label: Label = %PromptLabel
@onready var _boss: Control = %Boss
@onready var _boss_name: Label = %BossName
@onready var _boss_bar: WaveBar = %BossBar
@onready var _notice: Label = %Notice
@onready var _debug_label: Label = %DebugLabel

## Why a power refused to work, where the reason is not plain to see.
const DENIALS: Dictionary[StringName, String] = {
	&"no_water": "No water beneath you", &"no_target": "Nothing in reach to grasp",
}
## Why the sea will not throw the player up here.
const LEAP_DENIALS: Dictionary[StringName, String] = {
	&"stamina": "Not enough stamina for a super jump", &"current": "The current holds you down here",
	&"roof": "No open sky above", &"shallow": "Dive deeper for a super jump",
}

var player: Player

var _profile: CharacterProfile
var _slots: Dictionary[StringName, AbilitySlot] = {}
var _hurt: float = 0.0
var _boss_health: HealthComponent
var _notice_tween: Tween
var foe_bars: FoeBars
## Times the player is still told about the leap from fast swimming.
var _leap_tips: int = 3
var cues: DodgeCues


func _ready() -> void:
	foe_bars = FoeBars.new()
	cues = DodgeCues.new()
	for layer: Control in [cues, foe_bars]:
		add_child(layer)
		move_child(layer, _vignette.get_index() + 1)
	_objective.modulate.a = 0.0
	_prompt.visible = false
	_boss.visible = false
	Game.objective_changed.connect(_show_objective)
	Game.ability_unlocked.connect(func(_id: StringName) -> void: _refresh_abilities())
	Game.prompt_changed.connect(_show_prompt)
	Game.boss_started.connect(_show_boss)
	Game.boss_ended.connect(_hide_boss)


func attach(to: Player) -> void:
	player = to
	player.stamina.changed.connect(_on_stamina_changed)
	player.health.changed.connect(_on_health_changed)
	player.hurt.connect(_on_hurt)
	player.hit_landed.connect(_on_hit_landed)
	player.character_changed.connect(_show_character)
	player.abilities.ability_denied.connect(_on_denied)
	player.super_jump_refused.connect(_on_leap_refused)
	player.super_jump_offered.connect(func() -> void:
		if _leap_tips > 0:
			_leap_tips -= 1
			_show_notice(InputPrompt.fill("{jump}  Super jump in this direction")))
	player.super_jumped.connect(func() -> void: _leap_tips = 0)
	cues.attach(player)
	_on_stamina_changed(player.stamina.current, player.stamina.tuning.maximum)
	_on_health_changed(player.health.current, player.health.maximum)
	_show_character(player.character)
	_refresh_abilities()
	if Game.objective != "":
		_show_objective(Game.objective)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		_debug_label.visible = not _debug_label.visible


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_crosshair.aiming = player.abilities.is_aiming
	_crosshair.available = Game.is_unlocked(AbilityController.HYDRO_SHOT) and not player.health.is_dead
	_hurt = move_toward(_hurt, 0.0, delta * 1.4)
	var danger := clampf(1.0 - player.health.fraction() / 0.35, 0.0, 1.0)
	var paint := _vignette.material as ShaderMaterial
	paint.set_shader_parameter(&"strength", _hurt)
	paint.set_shader_parameter(&"low_health", danger)
	_update_marker()
	if _debug_label.visible:
		_debug_label.text = "%s\n%.1f m/s\n%.1f m deep\n%d fps" % [
			MovementState.Id.keys()[player.get_state_id()].capitalize(), player.velocity.length(),
			player.water_depth, Engine.get_frames_per_second(),
		]


func _update_marker() -> void:
	var target: Variant = Game.objective_target
	_marker.active = target is Vector3 or (target is Node3D and is_instance_valid(target))
	if _marker.active:
		_marker.point = target if target is Vector3 else (target as Node3D).global_position


func _refresh_abilities() -> void:
	if not is_instance_valid(player):
		return
	for ability in player.abilities.get_abilities():
		var id := ability.definition.id
		if Game.is_unlocked(id) and not _slots.has(id):
			var slot := AbilitySlot.new()
			_abilities.add_child(slot)
			slot.setup(ability)
			_slots[id] = slot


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
	_stamina_bar.value = current / maximum
	var exhausted := player.stamina.is_exhausted
	_stamina_label.visible = exhausted
	if exhausted:
		_stamina_bar.set_colors(Color(0.45, 0.2, 0.05), Color(1.0, 0.62, 0.28))
	else:
		_stamina_bar.set_colors(_stamina_bar.deep, _stamina_bar.bright)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.value = current / maximum


func _on_hurt(hit: HitInfo) -> void:
	_hurt = clampf(0.35 + hit.damage / 40.0, 0.0, 1.0)
	_health_bar.pulse()
	var camera := get_viewport().get_camera_3d()
	var local := camera.global_basis.inverse() * -hit.impulse if camera else Vector3.ZERO
	var side := Vector2(local.x, -local.y + local.z)
	(_vignette.material as ShaderMaterial).set_shader_parameter(&"direction", side.normalized())


func _on_hit_landed(hit: HitInfo) -> void:
	_crosshair.confirm_hit(hit.damage >= 28.0)


func _on_denied(id: StringName, reason: StringName) -> void:
	Audio.play(&"ability_denied")
	if reason == &"stamina":
		_stamina_bar.pulse()
	elif DENIALS.has(reason):
		_show_notice(DENIALS[reason])
	if _slots.has(id):
		_slots[id].flash()


func _on_leap_refused(reason: StringName) -> void:
	Audio.play(&"ability_denied")
	if reason == &"stamina":
		_stamina_bar.pulse()
	_show_notice(LEAP_DENIALS.get(reason, "The sea does not answer"))


func _show_notice(text: String) -> void:
	_notice.text = text
	if _notice_tween:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(1.4)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)


func _show_objective(text: String) -> void:
	var tween := create_tween()
	if _objective.modulate.a > 0.0:
		tween.tween_property(_objective, "modulate:a", 0.0, 0.25)
	if text == "":
		return
	tween.tween_callback(func() -> void: _objective_label.text = text)
	tween.tween_callback(Audio.play.bind(&"ui_objective"))
	tween.tween_property(_objective, "modulate:a", 1.0, 0.5)


func _show_prompt(action: StringName, text: String) -> void:
	_prompt.visible = action != &""
	if _prompt.visible:
		_prompt_key.text = InputPrompt.label(action)
		_prompt_label.text = text


func _show_boss(profile_id: StringName, health: HealthComponent) -> void:
	_forget_boss()
	_boss_health = health
	_boss_name.text = Game.display_name(profile_id)
	_boss_bar.value = health.fraction()
	health.changed.connect(_on_boss_changed)
	_boss.modulate.a = 0.0
	_boss.visible = true
	create_tween().tween_property(_boss, "modulate:a", 1.0, 1.2)


func _on_boss_changed(current: float, maximum: float) -> void:
	_boss_bar.value = current / maximum
	_boss_bar.pulse()


func _forget_boss() -> void:
	if is_instance_valid(_boss_health) and _boss_health.changed.is_connected(_on_boss_changed):
		_boss_health.changed.disconnect(_on_boss_changed)


func _hide_boss() -> void:
	_forget_boss()
	var tween := create_tween()
	tween.tween_property(_boss, "modulate:a", 0.0, 1.2)
	tween.tween_callback(_boss.hide)
