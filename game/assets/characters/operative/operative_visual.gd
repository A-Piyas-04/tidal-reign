class_name OperativeVisual
extends EnemyVisual
## The armed operative's body. Legs follow the ground in any direction while
## the upper body carries the rifle: low when calm, shouldered in a fight. On top
## of the clips the head turns to what he looks at, and the chest brings the rifle
## to bear, both only as far as a person can. What the rifle points at is read
## back from the finished pose, so shots leave along the barrel.

const WALK_AT := 1.8
const RUN_AT := 6.0
## The barrel in the space of the right hand bone.
const BARREL := Vector3(-0.0994, 0.9945, -0.0331)
const SPINE: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]
## How far the head turns on the chest, and the chest on the hips, in degrees.
const HEAD_LIMIT := Vector2(68.0, 40.0)
const CHEST_LIMIT := Vector2(45.0, 48.0)
## Share of a look that the chest joins in with.
const CHEST_SHARE := 0.45
## Speed a full blow gives the back, in radians per second, and the spring that catches it.
const JOLT := 20.0
const JOLT_SPRING := 9.0
const ACTIONS: Dictionary[StringName, Array] = {
	# clip, speed, fade in, fade out, whole body
	&"alert": [&"rifle_alert", 1.0, 0.08, 0.15, false],
	&"attack": [&"rifle_melee", 1.15, 0.06, 0.18, false],
	&"hit": [&"hit", 1.1, 0.04, 0.15, false],
	&"stagger": [&"stagger", 1.0, 0.06, 0.25, true],
}

@export var model: Node3D
@export var clips: AnimationLibrary
@export var clip_data: JSON
@export var hip_height: float = 1.0
## Muzzle position in the space of the right hand bone.
@export var muzzle_offset: Vector3 = Vector3.ZERO

var _tree: AnimationTree
var _graph: AnimationNodeBlendTree
var _skeleton: Skeleton3D
var _meshes: Array[MeshInstance3D] = []
var _muzzle: Node3D
var _data: Dictionary = {}
var _strides: Dictionary = {}
var _move: Vector2 = Vector2.ZERO
var _ready_amount: float = 0.0
var _is_rifle_up: bool = false
var _hand: int = -1
var _head: int = -1
var _neck: int = -1
var _head_rest: Basis = Basis.IDENTITY
var _last_yaw: float = 0.0
var _turn_rate: float = 0.0
var _look_at: Vector3 = Vector3.INF
var _look_pace: float = 3.0
var _chest_joins: bool = false
## Where the eyes point, as yaw and pitch from the hips.
var _gaze: Vector2 = Vector2.ZERO
var _gaze_amount: float = 0.0
var _chest: Vector2 = Vector2.ZERO
var _aim_at: Vector3 = Vector3.INF
var _aim_pace: float = 6.0
## Where the rifle is brought to bear, as yaw and pitch from the hips.
var _bearing: Vector2 = Vector2.ZERO
var _aim_amount: float = 0.0
var _posed_yaw: float = 0.0
## 1 as a blow lands, back to 0 as he recovers. Meanwhile he does not hold his aim.
var _knock: float = 0.0
var _knock_time: float = 0.4
## How the blow bends his back, as yaw and pitch, on a spring.
var _jolt: Vector2 = Vector2.ZERO
var _jolt_speed: Vector2 = Vector2.ZERO
var _flash: float = 0.0
var _telegraph: float = 0.0
var _dead: bool = false


func _ready() -> void:
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_skeleton.motion_scale = hip_height
	_data = clip_data.data["clips"]
	_strides = clip_data.data["strides"]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)
	var hand := BoneAttachment3D.new()
	hand.bone_name = &"hand_r"
	_skeleton.add_child(hand)
	_muzzle = Marker3D.new()
	_muzzle.position = muzzle_offset
	hand.add_child(_muzzle)
	_hand = _skeleton.find_bone("hand_r")
	_head = _skeleton.find_bone("head")
	_neck = _skeleton.find_bone("neck_01")
	_head_rest = _skeleton.get_bone_global_rest(_head).basis.orthonormalized().inverse()
	_build_tree()
	var posture := Posture.new()
	posture.visual = self
	_skeleton.add_child(posture)


## Turns the head towards a point. The chest follows part of the way if asked.
func look_at_point(point: Vector3, pace: float = 7.0, chest_joins: bool = false) -> void:
	_look_at = point
	_look_pace = pace
	_chest_joins = chest_joins


## Head and eyes return to what the clips do.
func look_ahead() -> void:
	_look_at = Vector3.INF
	_look_pace = 3.0
	_chest_joins = false


## Shoulders the rifle, or lowers it.
func raise_rifle(up: bool) -> void:
	if up and not _is_rifle_up and not _dead:
		_play(ACTIONS[&"alert"])
	_is_rifle_up = up
	if not up:
		_aim_at = Vector3.INF


## Brings the raised rifle to bear on a point. [param pace] is how quickly it settles.
func aim_at_point(point: Vector3, pace: float = 6.0) -> void:
	if _aim_at == Vector3.INF:
		_bearing = _angles(_to_skeleton(get_rifle_direction()))
	_aim_at = point
	_aim_pace = pace


func stop_aiming() -> void:
	_aim_at = Vector3.INF


## True once the rifle is shouldered.
func is_rifle_up() -> bool:
	return _ready_amount > 0.95


## Where the barrel points now, in world space.
func get_rifle_direction() -> Vector3:
	return (_muzzle.get_parent() as Node3D).global_basis.orthonormalized() * BARREL


## Where the eyes point now, in world space.
func get_gaze() -> Vector3:
	return global_basis.orthonormalized() * _direction(_gaze * _gaze_amount)


## 1 if he looks over his left shoulder, -1 over his right, 0 if about ahead.
func look_side() -> float:
	return signf(_gaze.x) if absf(_gaze.x) > 0.3 else 0.0


func set_motion(local_velocity: Vector3, delta: float) -> void:
	_flash = maxf(_flash - delta * 6.0, 0.0)
	_show_surface()
	if _dead:
		return
	_ready_amount = move_toward(_ready_amount, 1.0 if _is_rifle_up else 0.0, delta * (3.6 if _is_rifle_up else 1.6))
	_tree.set(&"parameters/carry/blend_amount", smoothstep(0.0, 1.0, _ready_amount))
	var yaw := global_rotation.y
	_turn_rate = lerpf(_turn_rate, angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), 1.0 - exp(-12.0 * delta))
	_last_yaw = yaw
	var goal := Vector2(local_velocity.x, -local_velocity.z)
	# Turning on the spot is done with small steps, not like a turntable.
	if goal.length() < 0.5 and absf(_turn_rate) > 0.25:
		goal.x -= signf(_turn_rate) * clampf(absf(_turn_rate) * 0.7, 0.75, 1.5)
	_move = _move.lerp(goal, 1.0 - exp(-9.0 * delta))
	var speed := _move.length()
	var stride := lerpf(_strides["walk"], _strides["run"], clampf(inverse_lerp(WALK_AT, RUN_AT, _move.y), 0.0, 1.0)) * hip_height
	_tree.set(&"parameters/move/blend_position", _move)
	_tree.set(&"parameters/pace/scale", clampf(speed / stride, 0.3, 2.0))


func play_action(id: StringName) -> void:
	if _dead:
		return
	match id:
		&"alert":
			# The head turns first; the rifle comes up when he is told to.
			pass
		&"fire":
			_tree.set(&"parameters/recoil/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		&"death":
			_dead = true
			_flash = 1.0
			set_telegraph(0.0)
			_tree.set(&"parameters/state/transition_request", "death")
			for slot: String in ["upper", "body", "recoil"]:
				_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			_tree.set(&"parameters/hold/blend_amount", 0.0)
		_:
			if id == &"hit" or id == &"stagger":
				_flash = 1.0
				_knock = 1.0
				_knock_time = 0.75 if id == &"stagger" else 0.4
			if ACTIONS.has(id):
				_play(ACTIONS[id])


func _flash_body() -> void:
	_flash = 1.0


func show_hit(push: Vector3, strength: float) -> void:
	super(push, strength)
	var way := _to_skeleton(push).normalized()
	_jolt_speed += Vector2(-way.x, way.z) * JOLT * strength


func set_telegraph(amount: float) -> void:
	_telegraph = amount


func get_muzzle() -> Vector3:
	return _muzzle.global_position


# --- Head, chest and rifle on top of the clips ---

## Runs after the clips have posed the skeleton.
func _pose_upper_body(delta: float) -> void:
	var yaw := global_rotation.y
	# Head and rifle stay on what they point at while the feet turn below them.
	var turned := angle_difference(_posed_yaw, yaw)
	_posed_yaw = yaw
	if _dead:
		return
	_gaze.x = clampf(_gaze.x - turned, -PI, PI)
	_bearing.x -= turned
	_knock = maxf(_knock - delta / _knock_time, 0.0)
	_pose_chest(delta)
	_pose_head(delta)
	_bend_back(delta)


## The blow travels through his back and springs out again.
func _bend_back(delta: float) -> void:
	delta = minf(delta, 0.05)
	_jolt_speed += -_jolt * JOLT_SPRING * JOLT_SPRING * delta
	_jolt_speed *= exp(-JOLT_SPRING * 0.8 * delta)
	_jolt = (_jolt + _jolt_speed * delta).limit_length(deg_to_rad(45.0))
	_twist(SPINE.map(func(bone: StringName) -> int: return _skeleton.find_bone(bone)), 0.0, _jolt)


func _pose_chest(delta: float) -> void:
	var hand := _skeleton.get_bone_global_pose(_hand)
	var held := _angles(hand.basis.orthonormalized() * BARREL)
	var look := Vector2.ZERO
	if _look_at != Vector3.INF and _chest_joins:
		look = _look_angles() * Vector2(CHEST_SHARE, 0.2)
	_chest = _chest.lerp(_within(look, CHEST_LIMIT), 1.0 - exp(-4.5 * delta))
	var is_aiming := _aim_at != Vector3.INF and _is_rifle_up
	_aim_amount = move_toward(_aim_amount, 1.0 if is_aiming else 0.0, delta * 3.5)
	if is_aiming:
		var offset := _skeleton.to_local(_aim_at) - _skeleton.to_local(get_muzzle())
		if offset.length() < 1.4:
			# Too near for the barrel to line up; point from the shoulder instead.
			offset = _skeleton.to_local(_aim_at) - Vector3(0.0, 1.35, 0.0)
		var wanted := _angles(offset)
		var ease := 1.0 - exp(-_aim_pace * delta)
		var step := Vector2(angle_difference(_bearing.x, wanted.x), wanted.y - _bearing.y) * ease
		_bearing += step.limit_length(4.0 * delta)
	var weight := smoothstep(0.0, 1.0, _aim_amount) * (1.0 - smoothstep(0.0, 0.5, _knock))
	var aim := Vector2(angle_difference(held.x, _bearing.x), _bearing.y - held.y)
	var twist := _chest.lerp(_within(aim, CHEST_LIMIT), weight)
	_twist(SPINE.map(func(bone: StringName) -> int: return _skeleton.find_bone(bone)), held.x, twist)


func _pose_head(delta: float) -> void:
	var pose := _skeleton.get_bone_global_pose(_head)
	var facing := _angles(pose.basis.orthonormalized() * _head_rest * Vector3.FORWARD)
	var chest_yaw := _angles(_skeleton.get_bone_global_pose(_hand).basis.orthonormalized() * BARREL).x if _aim_amount > 0.5 else _chest.x
	var is_looking := _look_at != Vector3.INF
	_gaze_amount = move_toward(_gaze_amount, 1.0 if is_looking else 0.0, delta * 4.0)
	if is_looking:
		var wanted := _look_angles()
		wanted.x = clampf(wanted.x, chest_yaw - deg_to_rad(HEAD_LIMIT.x), chest_yaw + deg_to_rad(HEAD_LIMIT.x))
		wanted.y = clampf(wanted.y, -deg_to_rad(HEAD_LIMIT.y), deg_to_rad(HEAD_LIMIT.y))
		var step := (wanted - _gaze) * (1.0 - exp(-_look_pace * delta))
		_gaze += step.limit_length(8.0 * delta)
	var turn := Vector2(angle_difference(facing.x, _gaze.x), _gaze.y - facing.y) * smoothstep(0.0, 1.0, _gaze_amount) * (1.0 - smoothstep(0.0, 0.6, _knock))
	_twist([_neck, _head], facing.x, turn)


## Angles from the hips to what he looks at. Something behind him is approached
## round the side he already looks to, so the head never flicks across.
func _look_angles() -> Vector2:
	var angles := _angles(_skeleton.to_local(_look_at) - Vector3(0.0, 1.62, 0.0))
	if absf(angles.x) > deg_to_rad(140.0) and absf(_gaze.x) > 0.3 and signf(angles.x) != signf(_gaze.x):
		angles.x += TAU * signf(_gaze.x)
	return angles


## Shares a turn out over a chain of bones, first to last.
func _twist(bones: Array, from_yaw: float, turn: Vector2) -> void:
	if turn.length_squared() < 0.000001:
		return
	var side := Vector3.RIGHT.rotated(Vector3.UP, from_yaw)
	var whole := Quaternion(Vector3.UP, turn.x) * Quaternion(side, turn.y)
	var part := Basis(Quaternion.IDENTITY.slerp(whole, 1.0 / bones.size()))
	for bone: int in bones:
		var pose := _skeleton.get_bone_global_pose(bone)
		_skeleton.set_bone_global_pose(bone, Transform3D(part * pose.basis, pose.origin))


func _to_skeleton(direction: Vector3) -> Vector3:
	return _skeleton.global_basis.orthonormalized().inverse() * direction


## Yaw (left is positive) and pitch of a direction, measured from straight ahead.
static func _angles(direction: Vector3) -> Vector2:
	var way := direction.normalized()
	return Vector2(atan2(-way.x, -way.z), asin(clampf(way.y, -1.0, 1.0)))


static func _direction(angles: Vector2) -> Vector3:
	return Basis.from_euler(Vector3(angles.y, angles.x, 0.0)) * Vector3.FORWARD


static func _within(angles: Vector2, limit: Vector2) -> Vector2:
	return Vector2(clampf(angles.x, -deg_to_rad(limit.x), deg_to_rad(limit.x)), clampf(angles.y, -deg_to_rad(limit.y), deg_to_rad(limit.y)))


func _show_surface() -> void:
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(&"glow", 0.0 if _dead else _telegraph)
		mesh.set_instance_shader_parameter(&"flash", _flash)


func _play(spec: Array) -> void:
	var slot: String = "body" if spec[4] else "upper"
	var source := _graph.get_node(StringName(slot + "_clip")) as AnimationNodeAnimation
	var shot := _graph.get_node(StringName(slot)) as AnimationNodeOneShot
	source.animation = spec[0]
	source.timeline_length = float(_data[String(spec[0])]["length"]) / float(spec[1])
	shot.fadein_time = spec[2]
	shot.fadeout_time = spec[3]
	_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## legs or death -> rifle carried by the upper body -> recoil -> upper -> body.
func _build_tree() -> void:
	var player := AnimationPlayer.new()
	add_child(player)
	player.root_node = player.get_path_to(model)
	player.add_animation_library(&"", clips)
	_graph = AnimationNodeBlendTree.new()
	var move := AnimationNodeBlendSpace2D.new()
	move.min_space = Vector2(-4.0, -4.0)
	move.max_space = Vector2(4.0, RUN_AT)
	move.sync = true
	move.auto_triangles = true
	for point: Array in [
		[Vector2.ZERO, &"stand"], [Vector2(0.0, WALK_AT), &"walk"], [Vector2(0.0, RUN_AT), &"run"],
		[Vector2(-WALK_AT, 0.0), &"walk_left"], [Vector2(WALK_AT, 0.0), &"walk_right"], [Vector2(0.0, -WALK_AT), &"walk_back"],
	]:
		move.add_blend_point(_clip(point[1], 1.0, true), point[0], -1, point[1])
	_graph.add_node(&"move", move)
	_graph.add_node(&"pace", AnimationNodeTimeScale.new())
	_graph.connect_node(&"pace", 0, &"move")
	var state := AnimationNodeTransition.new()
	state.xfade_time = 0.12
	state.add_input("alive")
	state.add_input("death")
	_graph.add_node(&"state", state)
	_graph.add_node(&"death", _clip(&"death"))
	_graph.connect_node(&"state", 0, &"pace")
	_graph.connect_node(&"state", 1, &"death")
	_graph.add_node(&"low", _clip(&"rifle_idle"))
	_graph.add_node(&"aim", _clip(&"rifle_aim"))
	_graph.add_node(&"carry", AnimationNodeBlend2.new())
	_graph.connect_node(&"carry", 0, &"low")
	_graph.connect_node(&"carry", 1, &"aim")
	var hold := AnimationNodeBlend2.new()
	hold.filter_enabled = true
	_filter_upper_body(hold)
	_graph.add_node(&"hold", hold)
	_graph.connect_node(&"hold", 0, &"state")
	_graph.connect_node(&"hold", 1, &"carry")
	var below := &"hold"
	for entry: Array in [[&"recoil", _clip(&"rifle_fire")], [&"upper", _clip(&"hit", 1.0)], [&"body", _clip(&"stagger", 1.0)]]:
		var shot := AnimationNodeOneShot.new()
		shot.fadein_time = 0.02
		shot.fadeout_time = 0.08
		if entry[0] != &"body":
			shot.filter_enabled = true
			_filter_upper_body(shot)
		var source := StringName(String(entry[0]) + "_clip")
		_graph.add_node(entry[0], shot)
		_graph.add_node(source, entry[1])
		_graph.connect_node(entry[0], 0, below)
		_graph.connect_node(entry[0], 1, source)
		below = entry[0]
	_graph.connect_node(&"output", 0, below)
	_tree = AnimationTree.new()
	_tree.tree_root = _graph
	add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true
	_tree.set(&"parameters/state/transition_request", "alive")
	_tree.set(&"parameters/hold/blend_amount", 1.0)
	# Members of a group should not move in unison.
	_tree.advance(randf() * 3.0)


## A clip, optionally stretched to a fixed length in seconds.
func _clip(id: StringName, seconds: float = 0.0, loops: bool = false) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = id
	if seconds > 0.0:
		node.use_custom_timeline = true
		node.timeline_length = seconds
		node.stretch_time_scale = true
		node.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	return node


func _filter_upper_body(node: AnimationNode) -> void:
	var path := String(model.get_path_to(_skeleton))
	var first := _skeleton.find_bone("spine_02")
	for bone in _skeleton.get_bone_count():
		var above := bone
		while above >= 0 and above != first:
			above = _skeleton.get_bone_parent(above)
		if above == first:
			node.set_filter_path(NodePath(path + ":" + _skeleton.get_bone_name(bone)), true)


## Calls back once the clips have been applied, before the skin is drawn.
class Posture:
	extends SkeletonModifier3D

	var visual: OperativeVisual

	func _process_modification_with_delta(delta: float) -> void:
		visual._pose_upper_body(delta)
