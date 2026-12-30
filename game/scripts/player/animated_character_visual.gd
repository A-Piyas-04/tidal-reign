class_name AnimatedCharacterVisual
extends CharacterVisual
## A rigged hero. Blends movement from what the body is doing, plays actions
## over it, and drives glow, wet cloth and loose hair.
##
## Legs keep pace with the ground: every gait is stretched to one cycle per
## second and played at speed / stride length. Strikes, dodges and leaps use the
## whole body. Quick casts use the upper body while moving, so the legs run on.

enum Mode { BODY, MIXED }

## How each action is shown: clip, speed, mode, fade in, fade out.
const ACTIONS: Dictionary[StringName, Array] = {
	&"jump": [&"jump_start", 1.6, Mode.BODY, 0.05, 0.2],
	&"land": [&"jump_land", 1.2, Mode.BODY, 0.06, 0.25],
	&"flip": [&"air_flip", 1.15, Mode.BODY, 0.06, 0.25],
	&"spin": [&"air_spin", 1.15, Mode.BODY, 0.06, 0.25],
	# Dodges are as long as the dash plus the blend into what follows.
	&"dodge_forward": [&"dodge_forward", 1.38, Mode.BODY, 0.1, 0.24],
	&"dodge_back": [&"dodge_back", 1.12, Mode.BODY, 0.09, 0.22],
	&"dodge_left": [&"dodge_left", 1.06, Mode.BODY, 0.09, 0.22],
	&"dodge_right": [&"dodge_right", 1.06, Mode.BODY, 0.09, 0.22],
	&"dodge_swim_forward": [&"dodge_swim_forward", 1.1, Mode.BODY, 0.09, 0.24],
	&"dodge_swim_back": [&"dodge_swim_back", 1.1, Mode.BODY, 0.09, 0.24],
	&"dodge_swim_left": [&"dodge_swim_left", 1.1, Mode.BODY, 0.09, 0.24],
	&"dodge_swim_right": [&"dodge_swim_right", 1.1, Mode.BODY, 0.09, 0.24],
	&"surf_cut_left": [&"surf_cut_left", 1.05, Mode.BODY, 0.09, 0.22],
	&"surf_cut_right": [&"surf_cut_right", 1.05, Mode.BODY, 0.09, 0.22],
	&"hydro_shot": [&"hydro_shot", 1.4, Mode.MIXED, 0.05, 0.2],
	&"hydro_shot_left": [&"hydro_shot_left", 1.4, Mode.MIXED, 0.05, 0.2],
	&"hydro_shot_spin": [&"hydro_shot_spin", 1.1, Mode.BODY, 0.05, 0.2],
	# Played as they were posed, so that hand and water arrive together.
	&"blade_1": [&"blade_1", 1.0, Mode.BODY, 0.1, 0.28],
	&"blade_2": [&"blade_2", 1.0, Mode.BODY, 0.1, 0.28],
	&"blade_3": [&"blade_3", 1.0, Mode.BODY, 0.1, 0.28],
	&"blade_4": [&"blade_4", 1.0, Mode.BODY, 0.1, 0.28],
	&"blade_5": [&"blade_5", 1.0, Mode.BODY, 0.1, 0.32],
	&"blade_swim_1": [&"blade_swim_1", 1.0, Mode.BODY, 0.12, 0.28],
	&"blade_swim_2": [&"blade_swim_2", 1.0, Mode.BODY, 0.12, 0.28],
	&"blade_swim_3": [&"blade_swim_3", 1.0, Mode.BODY, 0.12, 0.28],
	&"blade_swim_4": [&"blade_swim_1", 0.95, Mode.BODY, 0.12, 0.28],
	&"blade_swim_5": [&"blade_swim_5", 1.0, Mode.BODY, 0.12, 0.32],
	&"shield_start": [&"shield_burst", 1.2, Mode.BODY, 0.05, 0.12],
	&"shield_loop": [&"shield_hold", 1.0, Mode.MIXED, 0.12, 0.15],
	&"shield_wave": [&"shield_wave", 1.15, Mode.BODY, 0.04, 0.12],
	&"shield_end": [&"shield_end", 1.0, Mode.MIXED, 0.06, 0.15],
	&"vortex_cast": [&"vortex_cast", 1.3, Mode.BODY, 0.06, 0.15],
	&"vortex_end": [&"vortex_end", 1.25, Mode.BODY, 0.08, 0.25],
	&"grasp_start": [&"grasp_start", 0.95, Mode.MIXED, 0.12, 0.18],
	&"grasp_hold": [&"grasp_hold", 1.0, Mode.MIXED, 0.18, 0.24],
	&"grasp_throw": [&"grasp_throw", 1.1, Mode.BODY, 0.12, 0.3],
	&"surge_cast": [&"surge_cast", 1.0, Mode.BODY, 0.12, 0.32],
	&"super_breach": [&"super_breach", 1.0, Mode.BODY, 0.1, 0.4],
	&"hit": [&"hit", 1.0, Mode.MIXED, 0.04, 0.15],
	&"interact": [&"interact", 1.1, Mode.MIXED, 0.12, 0.25],
}
## Held poses that follow once an action has played, until the next action.
const HOLDS: Dictionary[StringName, StringName] = {
	&"shield_start": &"shield_loop", &"shield_wave": &"shield_loop", &"grasp_start": &"grasp_hold",
}
## Actions that light up the suit.
const QUIET: Array[StringName] = [&"", &"jump", &"land", &"hit", &"interact", &"shield_end"]
const SOCKET_BONES: Dictionary[StringName, StringName] = {
	&"hand_l": &"middle_01_l", &"hand_r": &"middle_01_r", &"chest": &"spine_03", &"head": &"head",
}
const SLOTS: Array[StringName] = [&"body_a", &"body_b", &"upper_a", &"upper_b"]

# Where each gait sits on the ground blend, in m/s.
const WALK_AT := 1.3
const JOG_AT := 7.5
const SPRINT_AT := 10.0
const FAST_SWIM_SPEED := 11.5
const SWIM_SPEED := 5.0
const GRASP_HOLD_LIMIT := 6.0
const DRY_TIME := 14.0
## At this planar speed a jump becomes a long leap.
const LEAP_SPEED := 6.5

@export var model: Node3D
@export var clips: AnimationLibrary
## Clip lengths, events and strides written by the animation build.
@export var clip_data: JSON
## Height of the hips at rest. Fits the shared clips to this body.
@export var hip_height: float = 1.0
## Soft tissue, loose strands and breathing. Empty for a body without them.
@export var soft_motion: SoftMotionTuning
## Bone directions that call for corrective shapes, written by the character build.
@export var joint_shapes: JSON

var _tree: AnimationTree
var _graph: AnimationNodeBlendTree
var _skeleton: Skeleton3D
var _meshes: Array[MeshInstance3D] = []
var _face: FaceLife
var _soft: SoftMotion
var _sockets: Dictionary[StringName, Node3D] = {}
var _data: Dictionary = {}
var _strides: Dictionary = {}

var _branch: StringName = &"menu"
var _gait: float = 0.0
var _swim: float = 0.0
var _climb: float = 0.0
var _leap: float = 0.0
var _crouch: float = 0.0
var _landing: float = 0.0
var _phase: float = 0.0
var _speed: float = 0.0

var _action: StringName = &""
var _action_left: float = 0.0
var _action_on_legs: bool = false
var _slot_flip: bool = false
var _events: Array[Array] = []
var _dead: bool = false
var _was_disabled: bool = false

var _glow_goal: float = 0.0
var _glow: float = 0.0
var _wet: float = 0.0
var _last_yaw: float = 0.0
var _turn: float = 0.0
var _last_velocity: Vector3 = Vector3.ZERO
var _sway: Vector3 = Vector3.ZERO
var _sway_speed: Vector3 = Vector3.ZERO


func _ready() -> void:
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_skeleton.motion_scale = hip_height
	_data = clip_data.data["clips"]
	_strides = clip_data.data["strides"]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)
	for id: StringName in SOCKET_BONES:
		var socket := BoneAttachment3D.new()
		socket.name = String(id).to_pascal_case()
		socket.bone_name = SOCKET_BONES[id]
		_skeleton.add_child(socket)
		_sockets[id] = socket
	_build_tree()
	_face = FaceLife.new()
	_face.name = &"FaceLife"
	_face.face = model.find_child("Face", true, false) as MeshInstance3D
	_skeleton.add_child(_face)
	if soft_motion:
		_soft = SoftMotion.new()
		_soft.name = &"SoftMotion"
		_soft.tuning = soft_motion
		_soft.shapes = joint_shapes.data if joint_shapes else {}
		_soft.meshes = _meshes
		_skeleton.add_child(_soft)  # after the face, so strands follow the turned head
	_last_yaw = global_rotation.y
	# Posed from the first frame, also when the outfit changes in the pause menu.
	_tree.advance(0.0)


func set_motion(state: MovementState.Id, velocity: Vector3, sprinting: bool, delta: float) -> void:
	_speed = velocity.length()
	_update_death(state)
	var planar := Vector2(velocity.x, velocity.z).length()
	_enter(_branch_for(state), state)
	match _branch:
		&"ground":
			_walk(planar, delta)
		&"air":
			_climb = _ease(_climb, clampf(velocity.y / 6.0, -1.0, 1.0), 9.0, delta)
			_leap = _ease(_leap, clampf(planar / LEAP_SPEED, 0.0, 1.0), 5.0, delta)
			_tree.set(&"parameters/air/blend_position", Vector2(_leap, _climb))
		&"swim":
			_paddle(state, sprinting, delta)
		&"surf":
			_ride(planar, delta)
	_advance_action(delta)
	_face.calm = 1.0 if _speed < 0.6 and _action == &"" and not _dead else 0.0
	_face.closed = _dead
	_lean(planar, delta)
	_update_surface(state, velocity, delta)


func play_action(id: StringName) -> void:
	if id == &"death":
		_dead = true
		_was_disabled = false
		_stop_action()
		return
	if id == &"surf_land":
		_landing = 1.0
		return
	if _dead or not ACTIONS.has(id):
		return
	# On the run, the stride flows straight into the leap and out of it.
	if (id == &"land" or id == &"jump") and Vector2(_last_velocity.x, _last_velocity.z).length() > 3.0:
		return
	# A blow does not interrupt a move that is already being played.
	if id == &"hit" and _action != &"" and _action != &"grasp_hold" and _action != &"shield_loop":
		return
	_start(id)


func get_socket(id: StringName) -> Node3D:
	return _sockets.get(id, self)


## Brightness of the cyan inlays from 0 (calm) to 1 (full power). Using an
## ability raises it by itself.
func set_glow(amount: float) -> void:
	_glow_goal = clampf(amount, 0.0, 1.0)


# --- Movement ---------------------------------------------------------------

func _branch_for(state: MovementState.Id) -> StringName:
	if _dead:
		return &"death"
	if stance == &"vortex" and state != MovementState.Id.SURF:
		return &"vortex"
	match state:
		MovementState.Id.SUPER_JUMP:
			return &"dive" if stance == &"super_rise" else &"super_charge"
		MovementState.Id.GROUND:
			return &"ground"
		MovementState.Id.AIR:
			return &"dive" if stance == &"dive" else &"air"
		MovementState.Id.SURFACE, MovementState.Id.UNDERWATER:
			return &"swim"
		MovementState.Id.SURF:
			return &"surf"
		_:  # dashing, staggered or anything new: keep the current footing
			return _branch if _branch != &"menu" and _branch != &"vortex" else &"ground"


func _enter(branch: StringName, state: MovementState.Id) -> void:
	if branch == _branch:
		return
	if branch == &"air":
		# Start from the pose that fits, rather than from the end of the last jump.
		_climb = clampf(_last_velocity.y / 6.0, -1.0, 1.0) if state == MovementState.Id.AIR else 0.0
		_leap = clampf(Vector2(_last_velocity.x, _last_velocity.z).length() / LEAP_SPEED, 0.0, 1.0)
	_branch = branch
	_phase = 0.0
	_tree.set(&"parameters/state/transition_request", String(branch))


func _walk(planar: float, delta: float) -> void:
	_gait = _ease(_gait, planar, 10.0, delta)
	var stride := _stride_at(_gait) * hip_height
	var rate := planar / stride if _gait > 0.6 else 0.4
	rate = clampf(rate, 0.4, 2.2)
	_tree.set(&"parameters/ground/blend_position", _gait)
	_tree.set(&"parameters/ground_rate/scale", rate)
	var before := _phase
	_phase += rate * delta
	if planar > 0.6:
		if int(before) != int(_phase):
			event.emit(&"footstep_l")
		elif int(before + 0.5) != int(_phase + 0.5):
			event.emit(&"footstep_r")


func _stride_at(speed: float) -> float:
	if speed < JOG_AT:
		return lerpf(_strides["walk"], _strides["jog"], clampf(inverse_lerp(WALK_AT, JOG_AT, speed), 0.0, 1.0))
	return lerpf(_strides["jog"], _strides["sprint"], clampf(inverse_lerp(JOG_AT, SPRINT_AT, speed), 0.0, 1.0))


func _paddle(state: MovementState.Id, sprinting: bool, delta: float) -> void:
	var goal := clampf(_speed / 2.5, 0.0, 1.0)
	if state == MovementState.Id.UNDERWATER:
		if sprinting and _speed > SWIM_SPEED:
			goal = 2.0
		# Held upright to fight: tread water instead of swimming strokes.
		if global_basis.y.normalized().y > 0.75 and _is_level():
			goal = minf(goal, 0.25)
	_swim = _ease(_swim, goal, 5.0, delta)
	var idle: float = 1.0 / _length(&"swim_idle")
	var stroke := clampf(_speed / SWIM_SPEED, 0.65, 1.45) / _length(&"swim_forward")
	var kick := clampf(_speed / FAST_SWIM_SPEED, 0.65, 1.35) / _length(&"swim_fast")
	var rate := lerpf(idle, stroke, minf(_swim, 1.0)) if _swim < 1.0 else lerpf(stroke, kick, _swim - 1.0)
	_tree.set(&"parameters/swim/blend_position", _swim)
	_tree.set(&"parameters/swim_rate/scale", rate)


## Sinks lower with speed, in turns and on landing.
func _ride(planar: float, delta: float) -> void:
	_landing = maxf(_landing - delta * 1.8, 0.0)
	var pace := clampf((planar - 9.0) / 9.0, 0.0, 1.0) * 0.55
	var goal := clampf(pace + absf(_turn) * 0.3 + smoothstep(0.0, 0.7, _landing), 0.0, 1.0)
	_crouch = _ease(_crouch, goal, 9.0, delta)
	_tree.set(&"parameters/surf/blend_position", _crouch)
	_tree.set(&"parameters/surf_rate/scale", lerpf(0.75, 1.5, clampf(planar / 16.0, 0.0, 1.0)))


func _is_level() -> bool:
	return absf(_last_velocity.y) < 0.7 * maxf(_speed, 0.1)


## Leans into turns: a sideways lean on foot, a roll along the body in water.
func _lean(planar: float, delta: float) -> void:
	var yaw := global_rotation.y if global_basis.y.y > 0.2 else _last_yaw
	if get_parent_node_3d() is CharacterPresentation:
		yaw = (get_parent_node_3d() as CharacterPresentation).player.facing_yaw
	var rate := clampf(angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), -8.0, 8.0)
	_last_yaw = yaw
	_turn = _ease(_turn, rate, 6.0, delta)
	var pace := clampf(planar / 9.0, 0.0, 1.0)
	var roll := 0.0
	var side := 0.0
	match _branch:
		&"ground":
			side = clampf(_turn * 0.05 * pace, -0.22, 0.22)
		&"surf":
			side = clampf(_turn * 0.2 * pace, -0.62, 0.62)
		&"swim":
			roll = clampf(_turn * 0.22 * pace, -0.8, 0.8)
	model.rotation = Vector3(0.0, _ease(model.rotation.y, roll, 6.0, delta), _ease(model.rotation.z, side, 8.0, delta))


# --- Actions ----------------------------------------------------------------

func _start(id: StringName) -> void:
	var spec := ACTIONS[id]
	var mode: Mode = spec[2]
	var on_legs := mode == Mode.BODY or (_branch == &"ground" and _speed < 1.5) or _branch == &"menu"
	_slot_flip = not _slot_flip
	var next: String = "a" if _slot_flip else "b"
	var last: String = "b" if _slot_flip else "a"
	_fade_out("body_" + last)
	_fade_out("upper_" + last)
	if on_legs:
		_fire("body_" + next, spec[0], spec)
	else:
		_fade_out("body_" + next)
	if mode == Mode.MIXED:
		_fire("upper_" + next, StringName(String(spec[0]) + "_up"), spec)
	else:
		_fade_out("upper_" + next)
	_action = id
	_action_on_legs = on_legs and mode == Mode.MIXED
	var speed: float = spec[1]
	_action_left = GRASP_HOLD_LIMIT if id == &"grasp_hold" else (INF if id == &"shield_loop" else _length(spec[0]) / speed)
	_events.clear()
	for entry: Array in _data[String(spec[0])]["events"]:
		_events.append([float(entry[0]) / speed, StringName(entry[1])])


func _advance_action(delta: float) -> void:
	for i in range(_events.size() - 1, -1, -1):
		_events[i][0] -= delta
		if _events[i][0] <= 0.0:
			event.emit(_events[i][1])
			_events.remove_at(i)
	if _action == &"":
		return
	if _action_on_legs and (_speed > 2.2 or _branch != &"ground"):
		# Moving off mid-action: give the legs back to walking.
		_action_on_legs = false
		_fade_out("body_a")
		_fade_out("body_b")
	_action_left -= delta
	if HOLDS.has(_action) and _action_left < 0.12:
		_start(HOLDS[_action])
	elif _action_left <= 0.0:
		if _action == &"grasp_hold":
			_stop_action()
		_action = &""


func _stop_action() -> void:
	for slot in SLOTS:
		_fade_out(slot)
	_action = &""
	_events.clear()


func _fire(slot: String, clip: StringName, spec: Array) -> void:
	var source := _graph.get_node(StringName(slot + "_clip")) as AnimationNodeAnimation
	var shot := _graph.get_node(StringName(slot)) as AnimationNodeOneShot
	source.animation = clip
	source.timeline_length = _length(clip) / float(spec[1])
	source.loop_mode = Animation.LOOP_LINEAR if _data[String(clip)]["loop"] else Animation.LOOP_NONE
	shot.fadein_time = spec[3]
	shot.fadeout_time = spec[4]
	_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _fade_out(slot: String) -> void:
	if _tree.get("parameters/%s/active" % slot):
		_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func _update_death(state: MovementState.Id) -> void:
	if not _dead:
		return
	if state == MovementState.Id.DISABLED:
		_was_disabled = true
	elif _was_disabled:
		_dead = false


# --- Surface ----------------------------------------------------------------

func _update_surface(state: MovementState.Id, velocity: Vector3, delta: float) -> void:
	var goal := maxf(_glow_goal, 0.0 if _action in QUIET else 1.0)
	if stance == &"vortex" or stance == &"super_charge" or stance == &"super_rise":
		goal = 1.0
	_glow = _ease(_glow, goal, 14.0 if goal > _glow else 3.0, delta)
	var in_water := state == MovementState.Id.SURFACE or state == MovementState.Id.UNDERWATER
	_wet = 1.0 if in_water else maxf(_wet - delta / DRY_TIME, 0.0)
	# Loose hair trails behind the body like a damped spring.
	var inverse := model.global_basis.orthonormalized().inverse()
	var push := inverse * (velocity * -0.0022 + (_last_velocity - velocity) * 0.004)
	if _soft:
		_soft.velocity = velocity
		_soft.in_water = in_water
		_soft.effort = 1.0 if _action not in QUIET else clampf(velocity.length() / SPRINT_AT, 0.0, 1.0)
	_last_velocity = velocity
	_sway_speed += ((push.limit_length(0.028) - _sway) * 90.0 - _sway_speed * 9.0) * delta
	_sway += _sway_speed * delta
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(&"glow", _glow)
		mesh.set_instance_shader_parameter(&"wet", _wet)
		mesh.set_instance_shader_parameter(&"sway", _sway)


func _ease(from: float, to: float, response: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-response * delta))


func _length(clip: StringName) -> float:
	return _data[String(clip)]["length"]


# --- Animation graph --------------------------------------------------------

## state -> body_a -> body_b -> upper_a -> upper_b -> output. Two slots per
## layer let one action fade into the next.
func _build_tree() -> void:
	var player := AnimationPlayer.new()
	player.name = &"Clips"
	add_child(player)
	player.root_node = player.get_path_to(model)
	player.add_animation_library(&"", clips)
	_graph = AnimationNodeBlendTree.new()
	var state := AnimationNodeTransition.new()
	state.xfade_time = 0.22
	_graph.add_node(&"state", state)
	_add_state(state, &"menu", _clip(&"menu_idle"))
	_add_rated(state, &"ground", _blend({0.0: &"idle", WALK_AT: &"walk", JOG_AT: &"jog", SPRINT_AT: &"sprint"}))
	_add_state(state, &"air", _air_blend())
	_add_state(state, &"dive", _clip(&"dive"))
	_add_state(state, &"vortex", _clip(&"vortex_hold"))
	_add_state(state, &"super_charge", _clip(&"super_charge"))
	_add_rated(state, &"swim", _blend({0.0: &"swim_idle", 1.0: &"swim_forward", 2.0: &"swim_fast"}))
	_add_rated(state, &"surf", _blend({0.0: &"surf", 1.0: &"surf_low"}, false))
	_add_state(state, &"death", _clip(&"death"))
	var below := &"state"
	# Blends start and stop gently.
	var ease_curve := Curve.new()
	ease_curve.add_point(Vector2.ZERO)
	ease_curve.add_point(Vector2.ONE)
	for slot in SLOTS:
		var source := _clip(&"idle")
		source.use_custom_timeline = true
		source.stretch_time_scale = true
		_graph.add_node(StringName(slot + "_clip"), source)
		var shot := AnimationNodeOneShot.new()
		shot.fadein_curve = ease_curve
		shot.fadeout_curve = ease_curve
		if slot.begins_with("upper"):
			shot.filter_enabled = true
			_filter_upper_body(shot)
		_graph.add_node(slot, shot)
		_graph.connect_node(slot, 0, below)
		_graph.connect_node(slot, 1, StringName(slot + "_clip"))
		below = slot
	_graph.connect_node(&"output", 0, below)
	_tree = AnimationTree.new()
	_tree.name = &"Tree"
	_tree.tree_root = _graph
	add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true
	_tree.set(&"parameters/state/transition_request", "menu")


func _add_state(state: AnimationNodeTransition, id: StringName, source: AnimationNode) -> void:
	_graph.add_node(id, source)
	_connect_state(state, id, id)


func _add_rated(state: AnimationNodeTransition, id: StringName, source: AnimationNode) -> void:
	_graph.add_node(id, source)
	var rate := StringName(id + "_rate")
	_graph.add_node(rate, AnimationNodeTimeScale.new())
	_graph.connect_node(rate, 0, id)
	_connect_state(state, id, rate)


func _connect_state(state: AnimationNodeTransition, id: StringName, source: StringName) -> void:
	state.add_input(String(id))
	_graph.connect_node(&"state", state.get_input_count() - 1, source)


func _clip(id: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = id
	return node


## Clips along one axis. In step, each lasts one second and stays in phase.
func _blend(points: Dictionary, in_step: bool = true) -> AnimationNodeBlendSpace1D:
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = points.keys().min()
	space.max_space = points.keys().max()
	space.sync = true
	for at: float in points:
		var node := _clip(points[at])
		if in_step:
			node.use_custom_timeline = true
			node.timeline_length = 1.0
			node.stretch_time_scale = true
			node.loop_mode = Animation.LOOP_LINEAR
		space.add_blend_point(node, at, -1, points[at])
	return space


## Poses in the air. Across: from a standing jump to a running leap. Up: from
## falling, over the peak, to rising.
func _air_blend() -> AnimationNodeBlendSpace2D:
	var space := AnimationNodeBlendSpace2D.new()
	space.min_space = Vector2(0.0, -1.0)
	space.max_space = Vector2(1.0, 1.0)
	space.sync = true
	var points: Dictionary[Vector2, StringName] = {
		Vector2(0, 1): &"rising", Vector2(0, 0): &"peak", Vector2(0, -1): &"falling",
		Vector2(1, 1): &"leap_rising", Vector2(1, 0): &"leap_peak", Vector2(1, -1): &"falling",
	}
	for at: Vector2 in points:
		space.add_blend_point(_clip(points[at]), at, -1, StringName("p%d%d" % [at.x, at.y + 1]))
	return space


func _filter_upper_body(node: AnimationNode) -> void:
	var path := String(model.get_path_to(_skeleton))
	var first := _skeleton.find_bone("spine_01")
	for bone in _skeleton.get_bone_count():
		var above := bone
		while above >= 0 and above != first:
			above = _skeleton.get_bone_parent(above)
		if above == first:
			node.set_filter_path(NodePath(path + ":" + _skeleton.get_bone_name(bone)), true)
