class_name PlayerFeedback
extends Node
## Turns player events into sound, effects and camera response. Gameplay never
## depends on this node, and removing it changes nothing but presentation.

const WET_SECONDS := 14.0
## Turning this fast while surfing throws up a wall of spray, in radians per second.
const CARVE_TURN := 1.5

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
var _heartbeat: float = 0.0
var _heard: CharacterVisual
var _body_steps: bool = false
var _wetness: float = 0.0
var _prints: Node3D
var _carve_wait: float = 0.0
var _last_heading: float = 0.0
var _trick: bool = false
var _charge_sound: int = 0
var _coil: Node3D
var _shed_wait: float = 0.0
var _soared: bool = false


func _ready() -> void:
	player.state_changed.connect(_on_state_changed)
	player.jumped.connect(func() -> void: _act(&"jump", &"jump"))
	player.launched.connect(_on_launched)
	player.crested.connect(_on_crested)
	player.dashed.connect(_on_dashed)
	player.super_charging.connect(_on_super_charging)
	player.super_jumped.connect(_on_super_jumped)
	player.super_breached.connect(_on_super_breached)
	player.threatened.connect(func(_attacker: Node3D, _seconds: float) -> void: Audio.play(&"dodge_warning"))
	player.dodged_well.connect(func() -> void:
		Audio.play(&"dodge_perfect", player)
		Fx.vibrate(0.5, 0.0, 0.12))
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
	_warn_when_weak(delta)
	_listen_to_body()
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	match player.get_state_id():
		MovementState.Id.GROUND:
			_travelled += speed * delta
			_wetness = 1.0 if player.water_depth > 0.02 else maxf(_wetness - delta / WET_SECONDS, 0.0)
			if not _body_steps and _travelled >= stride * clampf(speed / 5.5, 0.6, 1.35):
				_travelled = 0.0
				_footstep()
		MovementState.Id.SURF:
			_wetness = 1.0
			Audio.set_loop(_surf_loop, clampf(speed / 13.0, 0.2, 1.0), clampf(0.8 + speed / 60.0, 0.8, 1.15))
			_ride_effects(speed, delta)
		MovementState.Id.SURFACE, MovementState.Id.UNDERWATER:
			_wetness = 1.0
			_swim_sounds(delta)
		MovementState.Id.SUPER_JUMP:
			if _coil and not player.is_rocketing():
				_coil.global_position = player.get_aim_point()
		MovementState.Id.AIR:
			if player.is_soaring():
				_shed_water(delta)


func _warn_when_weak(delta: float) -> void:
	_heartbeat -= delta
	if _heartbeat <= 0.0 and not player.health.is_dead and player.health.fraction() < 0.25:
		_heartbeat = 1.7
		Audio.play(&"ui_low_health")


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
		_last_heading = player.facing_yaw
		if previous == MovementState.Id.AIR:
			_land_on_water()
		else:
			Audio.play(&"surf_start", player)
			Fx.spawn(&"splash_small", player.global_position)
	elif previous == MovementState.Id.SURF:
		Audio.stop_loop(_surf_loop)
		_surf_loop = 0
		if _wake:
			_wake.queue_free()
			_wake = null
	if previous == MovementState.Id.SUPER_JUMP:
		_coil = null
		Audio.stop_loop(_charge_sound, 0.25)
		_charge_sound = 0
	if current != MovementState.Id.UNDERWATER and current != MovementState.Id.DASH:
		_stop_swim_loop()


## The sea winds itself in around the hero.
func _on_super_charging() -> void:
	# Kept as a loop only so that letting go early can fade it out.
	_charge_sound = Audio.start_loop(&"super_charge", player)
	_coil = Fx.spawn(&"super_charge", player.get_aim_point())
	Fx.vibrate(0.3, 0.0, player.tuning.super_jump_charge)


func _on_super_jumped() -> void:
	Audio.play(&"super_launch", player)
	Fx.spawn(&"super_launch", player.global_position)
	Fx.shake(0.45)
	Fx.vibrate(0.8, 0.9, 0.35)
	if _trail == null:
		_trail = _attach(&"swim_trail")


func _on_super_breached() -> void:
	_act(&"super_breach", &"super_breach")
	Fx.spawn(&"super_breach", _surface_point())
	Fx.shake(0.55)
	Fx.vibrate(1.0, 0.7, 0.3)
	_shed_wait = 0.0
	_soared = true


func _shed_water(delta: float) -> void:
	_shed_wait -= delta
	if _shed_wait <= 0.0 and player.velocity.y > -4.0:
		_shed_wait = 0.16
		Fx.spawn(&"super_shed", player.get_aim_point())


## Leaping from the water is never plain: flips and spins take turns.
func _on_launched(from_crest: bool) -> void:
	_trick = not _trick
	_act(&"flip" if _trick else &"spin", &"launch")
	Fx.spawn(&"launch_burst", player.global_position, Vector3.UP, 1.5 if from_crest else 1.0)
	if from_crest:
		Fx.spawn(&"splash_exit", player.global_position, Vector3.UP, 1.4)
	Fx.shake(0.2 if from_crest else 0.12)


func _on_crested() -> void:
	Audio.play(&"water_exit", player)
	Fx.spawn(&"splash_exit", player.global_position)


func _on_dashed(way: StringName, medium: StringName) -> void:
	match medium:
		&"underwater":
			_act(&"dodge_swim_" + way, &"dash")
			Fx.spawn(&"dodge_streaks", player.get_aim_point(), -player.velocity)
		&"surf":
			_act(&"surf_cut_" + way, &"dash")
			_carve(way == DashState.RIGHT, 1.0)
		_:
			_act(&"dodge_" + way, &"dash")
			if medium == &"surface":
				Audio.play(&"water_exit", player)
				Fx.spawn(&"splash_exit", _surface_point())
			else:
				Fx.spawn(&"dodge_water", player.global_position + Vector3.UP * 0.04)
				Fx.spawn(&"dodge_streaks", player.get_aim_point(), -player.velocity)


## The board of water under the feet: its wake, and spray thrown out in turns.
func _ride_effects(speed: float, delta: float) -> void:
	var turn := angle_difference(_last_heading, player.facing_yaw) / maxf(delta, 0.001)
	_last_heading = player.facing_yaw
	_carve_wait -= delta
	if _wake:
		for value: Array in [[&"set_speed", speed], [&"set_turn", turn], [&"set_lean", clampf(turn / 2.6, -1.0, 1.0)]]:
			if _wake.has_method(value[0]):
				_wake.call(value[0], value[1])
	if absf(turn) > CARVE_TURN and speed > 10.0 and _carve_wait <= 0.0:
		_carve_wait = 0.22
		_carve(turn < 0.0, clampf(absf(turn) / 2.6, 0.5, 1.0))


## Spray flies away from the side the body leans to.
func _carve(goes_right: bool, strength: float) -> void:
	var out := player.facing_direction().cross(Vector3.UP) * (-1.0 if goes_right else 1.0)
	Fx.spawn(&"surf_carve", _surface_point(), out + Vector3.UP * 0.6, 0.7 + 0.5 * strength)
	if _wake and _wake.has_method(&"burst"):
		_wake.call(&"burst", strength)


func _land_on_water() -> void:
	var impact := clampf(-player.approach_velocity.y / 14.0, 0.2, 1.0)
	_act(&"surf_land", &"water_enter_heavy" if impact > 0.7 else &"water_enter_light")
	Fx.spawn(&"surf_land", _surface_point(), Vector3.UP, 0.6 + 0.6 * impact)
	Fx.shake(0.18 * impact)
	if _wake and _wake.has_method(&"burst"):
		_wake.call(&"burst", impact)


func _on_landed(impact_speed: float) -> void:
	_soared = false
	_act(&"land", &"land_hard" if impact_speed > 14.0 else &"land_soft")
	if impact_speed > 14.0:
		Fx.shake(0.2)


func _on_water_entered(speed: float) -> void:
	var heavy := speed > 9.0
	var surface := _surface_point()
	var plunged := speed > 11.0 and player.get_state_id() == MovementState.Id.UNDERWATER
	Fx.spawn(&"plunge" if plunged else (&"splash_large" if heavy else &"splash_small"), surface, Vector3.UP, 1.6 if _soared else 1.0)
	if _soared:
		_soared = false
		Fx.shake(0.35)
		Fx.vibrate(0.6, 0.6, 0.2)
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
	Impact.taken(player, hit)
	if player.health.fraction() < 0.3 and not player.health.is_dead and Time.get_ticks_msec() > _next_warning:
		_next_warning = Time.get_ticks_msec() + 60_000
		Audio.say(&"low_health")


## The body says exactly when a foot lands. Until it does, distance decides.
func _on_body_event(id: StringName) -> void:
	if id != &"footstep_l" and id != &"footstep_r":
		return
	_body_steps = true
	if player.get_state_id() == MovementState.Id.GROUND:
		_footstep(id == &"footstep_l")


func _listen_to_body() -> void:
	var visual := player.presentation.visual
	if visual and visual != _heard:
		_heard = visual
		_body_steps = false
		visual.event.connect(_on_body_event)


func _footstep(left: bool = false) -> void:
	if player.water_depth > 0.1:
		Audio.play(&"footstep_wade", player)
		Fx.spawn(&"footstep_wet", _surface_point())
		return
	Audio.play(&"footstep_" + _floor_material(), player)
	if _wetness > 0.05 and player.is_on_floor():
		if not is_instance_valid(_prints):
			_prints = EffectLibrary.create(&"footprints_wet")
			if _prints == null:
				return
			player.get_parent().add_child(_prints)
		_prints.call(&"step", player.global_position, player.facing_direction(), left, _wetness)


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
		# Lets its bubbles fade before it goes.
		if _trail.has_method(&"stop"):
			_trail.call(&"stop")
		else:
			_trail.queue_free()
		_trail = null


func _stop_loops() -> void:
	Audio.stop_loop(_surf_loop)
	Audio.stop_loop(_charge_sound)
	_stop_swim_loop()
