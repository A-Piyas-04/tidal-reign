class_name FaceLife
extends SkeletonModifier3D
## Keeps a face alive: blinks, small eye movements and slow drifts of the head.
## Runs after the animation, so it works the same in menus and in play.

const BLINK_CLOSE := 0.07
const BLINK_HOLD := 0.04
const BLINK_OPEN := 0.14
## Lids at rest cover the top of the iris a little.
const RELAXED_LID := 0.10
## A head that hangs further than this (radians) is raised while standing about.
const HANGING := 0.06
const RAISE := 0.75

## The mesh that carries the shapes "blink", "look_x" and "look_y". Without one
## (a masked character) only the head moves.
var face: MeshInstance3D
## 1 while standing about, 0 in action. Blinking goes on either way.
var calm: float = 1.0
## Set when the hero has fallen: the eyes close and stay closed.
var closed: bool = false

var _blink: int = -1
var _look_x: int = -1
var _look_y: int = -1
var _head: int = -1
var _neck: int = -1
var _random := RandomNumberGenerator.new()
var _next_blink: float = 1.5
var _blink_time: float = INF
var _next_look: float = 0.8
var _eyes: Vector2 = Vector2.ZERO
var _eyes_goal: Vector2 = Vector2.ZERO
var _turn: Vector3 = Vector3.ZERO
var _turn_goal: Vector3 = Vector3.ZERO
var _calm: float = 1.0
var _lid: float = RELAXED_LID


func _ready() -> void:
	_random.randomize()
	_head = get_skeleton().find_bone("head")
	_neck = get_skeleton().find_bone("neck_01")
	if face != null:
		_blink = face.find_blend_shape_by_name(&"blink")
		_look_x = face.find_blend_shape_by_name(&"look_x")
		_look_y = face.find_blend_shape_by_name(&"look_y")


func _process_modification_with_delta(delta: float) -> void:
	_calm = lerpf(_calm, calm, 1.0 - exp(-4.0 * delta))
	_look_about(delta)
	_shut_and_open(delta)
	_turn = _turn.lerp(_turn_goal, 1.0 - exp(-1.8 * delta))
	var amount := (_turn + Vector3(_hanging() * RAISE, 0.0, 0.0)) * _calm
	if amount.length_squared() > 1e-7:
		_rotate_bone(_neck, amount * 0.4)
		_rotate_bone(_head, amount * 0.6)


## How far the animated head looks down beyond what is natural.
func _hanging() -> float:
	var skeleton := get_skeleton()
	var turned := skeleton.get_bone_global_pose(_head).basis * skeleton.get_bone_global_rest(_head).basis.inverse()
	return clampf(asin(clampf(-(turned * Vector3.FORWARD).normalized().y, -1.0, 1.0)) - HANGING, 0.0, 0.5)


## Eyes jump first, the head follows slowly and a little less.
func _look_about(delta: float) -> void:
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = _random.randf_range(0.7, 3.2)
		var wide := _random.randf() < 0.3
		_eyes_goal = Vector2(_random.randfn(0.0, 0.22), _random.randfn(-0.02, 0.10))
		if wide:
			_eyes_goal.x = _random.randf_range(0.45, 0.8) * signf(_random.randf() - 0.5)
			_turn_goal = Vector3(_random.randf_range(-0.03, 0.04), _eyes_goal.x * 0.12, _random.randf_range(-0.03, 0.03))
			if _blink_time > 0.6 and _random.randf() < 0.5:  # a wide look often comes with a blink
				_next_blink = minf(_next_blink, 0.05)
		_eyes_goal = _eyes_goal.clampf(-0.9, 0.9)
	_eyes = _eyes.lerp(_eyes_goal * lerpf(0.35, 1.0, _calm), 1.0 - exp(-32.0 * delta))
	_set_shape(_look_x, _eyes.x)
	_set_shape(_look_y, _eyes.y)


func _shut_and_open(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = _random.randf_range(2.0, 6.0) if _random.randf() > 0.12 else 0.32
		_blink_time = 0.0
	_blink_time += delta
	var shut := 0.0
	if _blink_time < BLINK_CLOSE:
		shut = _blink_time / BLINK_CLOSE
	elif _blink_time < BLINK_CLOSE + BLINK_HOLD:
		shut = 1.0
	else:
		shut = 1.0 - smoothstep(0.0, BLINK_OPEN, _blink_time - BLINK_CLOSE - BLINK_HOLD)
	# Lids sink a little when looking down.
	var rest := clampf(RELAXED_LID - _eyes.y * 0.16, 0.0, 0.4)
	if closed:
		_lid = move_toward(_lid, 1.0, delta * 2.0)
	else:
		_lid = maxf(rest, shut)
	_set_shape(_blink, _lid)


func _set_shape(shape: int, amount: float) -> void:
	if shape >= 0:
		face.set_blend_shape_value(shape, amount)


## Turns a bone about the body's own axes: x nods, y turns, z tilts.
func _rotate_bone(bone: int, angles: Vector3) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis.from_euler(angles) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
