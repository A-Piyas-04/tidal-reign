class_name PlayerFeedback
extends Node
## Turns player events into sound, effects and camera response. Gameplay never
## depends on this node, and removing it changes nothing but presentation.

@export var player: Player
## Metres travelled between footsteps, used until the body reports its own.
@export var stride: float = 1.9
@export var stroke_interval: float = 0.95

var _surf_loop: int = 0
var _swim_loop: int = 0
var _travelled: float = 0.0
var _stroke_time: float = 0.0
var _wake: Node3D
var _trail: Node3D
var _next_warning: int = 0


func _ready() -> void:
	player.state_changed.connect(_on_state_changed)
	player.jumped.connect(func() -> void: _act(&"jump", &"jump"))
	player.launched.connect(_on_launched)
	player.dashed.connect(_on_dashed)
	player.landed.connect(_on_landed)
	player.water_entered.connect(_on_water_entered)
	player.water_exited.connect(_on_water_exited)
	player.hurt.connect(_on_hurt)
	player.died.connect(func() -> void: _act(&"death", &"player_death"))
	player.tree_exiting.connect(_stop_loops)
	var stamina: Stamina = player.get_node("Stamina")
	stamina.depleted.connect(func() -> void: Audio.play(&"stamina_empty", player))
	stamina.recovered.connect(func() -> void: Audio.play(&"stamina_ready", player))


func _physics_process(delta: float) -> void:
	Audio.set_underwater(_camera_is_submerged())
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	match player.get_state_id():
		MovementState.Id.GROUND:
			_travelled += speed * delta
			if _travelled >= stride * clampf(speed / 5.5, 0.6, 1.35):
				_travelled = 0.0
				_footstep()
		MovementState.Id.SURF:
			Audio.set_loop(_surf_loop, clampf(speed / 13.0, 0.2, 1.0), clampf(0.8 + speed / 60.0, 0.8, 1.15))
		MovementState.Id.SURFACE, MovementState.Id.UNDERWATER:
			_swim_sounds(delta)


func _swim_sounds(delta: float) -> void:
	var speed := player.velocity.length()
	var fast := player.is_sprinting and speed > 6.0
	if fast and _swim_loop == 0:
		_swim_loop = Audio.start_loop(&"swim_fast_loop", player)
		_trail = _attach(&"swim_trail")
	elif not fast and _swim_loop != 0:
		_stop_swim_loop()
	_stroke_time += delta
	if speed > 1.5 and not fast and _stroke_time >= stroke_interval:
		_stroke_time = 0.0
		Audio.play(&"swim_stroke", player)


func _on_state_changed(previous: MovementState.Id, current: MovementState.Id) -> void:
	if current == MovementState.Id.SURF:
		_surf_loop = Audio.start_loop(&"surf_loop", player)
		_wake = _attach(&"surf_wake")
		Audio.play(&"surf_start", player)
		Fx.spawn(&"splash_small", player.global_position)
	elif previous == MovementState.Id.SURF:
		Audio.stop_loop(_surf_loop)
		_surf_loop = 0
		if _wake:
			_wake.queue_free()
			_wake = null
	if current != MovementState.Id.UNDERWATER and current != MovementState.Id.DASH:
		_stop_swim_loop()


func _on_launched() -> void:
	_act(&"jump", &"launch")
	Fx.spawn(&"launch_burst", player.global_position)
	Fx.shake(0.12)


func _on_dashed(underwater: bool) -> void:
	_act(&"dash", &"dash")
	Fx.spawn(&"dash_burst" if underwater else &"footstep_wet", player.get_aim_point(), -player.facing_direction())


func _on_landed(impact_speed: float) -> void:
	_act(&"land", &"land_hard" if impact_speed > 14.0 else &"land_soft")
	if impact_speed > 14.0:
		Fx.shake(0.2)


func _on_water_entered(speed: float) -> void:
	var heavy := speed > 9.0
	var surface := _surface_point()
	Fx.spawn(&"splash_large" if heavy else &"splash_small", surface)
	Audio.play(&"water_enter_heavy" if heavy else &"water_enter_light", surface)
	if heavy:
		Fx.spawn(&"bubbles_burst", player.get_aim_point())
		Fx.shake(0.12)


func _on_water_exited(speed: float) -> void:
	Audio.play(&"water_exit", player)
	if speed > 6.0:
		Fx.spawn(&"splash_exit", _surface_point())


func _on_hurt(hit: HitInfo) -> void:
	_act(&"hit", &"player_hurt_heavy" if hit.damage >= 20.0 else &"player_hurt")
	Fx.shake(clampf(hit.damage / 50.0, 0.15, 0.6))
	if player.health.fraction() < 0.3 and not player.health.is_dead and Time.get_ticks_msec() > _next_warning:
		_next_warning = Time.get_ticks_msec() + 60_000
		Audio.say(&"low_health")


func _footstep() -> void:
	if player.water_depth > 0.1:
		Audio.play(&"footstep_wade", player)
		Fx.spawn(&"footstep_wet", _surface_point())
		return
	Audio.play(&"footstep_" + _floor_material(), player)


## Level geometry names its material in the "surface" metadata of its body.
func _floor_material() -> String:
	for i in player.get_slide_collision_count():
		var body := player.get_slide_collision(i).get_collider() as Node
		if body and body.has_meta(&"surface"):
			return str(body.get_meta(&"surface"))
	return "rock"


func _surface_point() -> Vector3:
	return player.global_position + Vector3.UP * maxf(player.water_depth, 0.0)


func _camera_is_submerged() -> bool:
	var camera := player.get_viewport().get_camera_3d()
	return camera != null and WaterRegion.depth_at(camera.global_position) > 0.0


func _act(animation: StringName, sound: StringName) -> void:
	if player.presentation.visual:
		player.presentation.visual.play_action(animation)
	Audio.play(sound, player)


func _attach(id: StringName) -> Node3D:
	var effect := EffectLibrary.create(id)
	if effect:
		player.presentation.add_child(effect)
	return effect


func _stop_swim_loop() -> void:
	if _swim_loop != 0:
		Audio.stop_loop(_swim_loop)
		_swim_loop = 0
	if _trail:
		_trail.queue_free()
		_trail = null


func _stop_loops() -> void:
	Audio.stop_loop(_surf_loop)
	_stop_swim_loop()
