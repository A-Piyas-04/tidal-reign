class_name SoftMotion
extends SkeletonModifier3D
## Secondary motion on top of the animation: soft tissue on springs, loose
## strands with collision, breathing, and the shapes that correct bent joints.
##
## Everything is simulated around the body's origin with the axes of the world,
## so turning and tumbling are felt, while the journey through the level only
## counts through changes of speed. Teleporting therefore never whips anything.

const STEP := 1.0 / 120.0
const MAX_STEPS := 8
## Largest change of speed felt at once, in m/s.
const JOLT := 2.5
const GRAVITY := 9.8


class SoftBone:
	var bone: int
	var tuning: SoftBoneTuning
	var offset := Vector3.ZERO
	var speed := Vector3.ZERO
	var last := Vector3.ZERO
	var last_speed := Vector3.ZERO


class Strand:
	var bones: PackedInt32Array = []
	## Joints and tip at rest, seen from the bone that carries them.
	var rest: PackedVector3Array = []
	var at: PackedVector3Array = []
	var speed: PackedVector3Array = []


class JointShape:
	var name: StringName
	var bone: int
	var way: Vector3
	var target: Vector3
	var reach: float
	var value: float = -1.0


var tuning: SoftMotionTuning
## Which bone direction calls for which corrective shape, from the character build.
var shapes: Dictionary = {}
## The meshes that carry the shapes.
var meshes: Array[MeshInstance3D] = []

## World velocity of the body.
var velocity: Vector3 = Vector3.ZERO
var in_water: bool = false
## 0 at rest, 1 at full exertion. Breathing follows slowly.
var effort: float = 0.0

var _soft: Array[SoftBone] = []
var _strands: Array[Strand] = []
var _joints: Array[JointShape] = []
var _breath_shape: Dictionary[MeshInstance3D, int] = {}
var _shape_index: Dictionary[StringName, Array] = {}
var _head: int = -1
## Carries the strands: the head, or the back for a cape.
var _anchor: int = -1
var _neck: int = -1
var _shoulders: Array[Vector2i] = []
var _capsules: PackedVector3Array = []
var _radii: PackedFloat32Array = []
var _blockers: Array[Vector2i] = []
var _felt: Vector3 = Vector3.ZERO
var _breath: float = 0.0
var _effort: float = 0.0
var _started: bool = false


func _ready() -> void:
	var skeleton := get_skeleton()
	_head = skeleton.find_bone("head")
	_anchor = skeleton.find_bone(tuning.strand_anchor)
	_neck = skeleton.find_bone("neck_01")
	for side: String in ["l", "r"]:
		_shoulders.append(Vector2i(skeleton.find_bone("clavicle_" + side), skeleton.find_bone("upperarm_" + side)))
	for group in tuning.soft_bones:
		for name in group.bones:
			var bone := skeleton.find_bone(name)
			if bone >= 0:
				var soft := SoftBone.new()
				soft.bone = bone
				soft.tuning = group
				_soft.append(soft)
	for side in tuning.strand_sides:
		_add_strand(skeleton, side)
	for pair: String in tuning.strand_blockers:
		var ends := pair.split(":")
		_blockers.append(Vector2i(skeleton.find_bone(ends[0]), skeleton.find_bone(ends[1])))
		_radii.append(tuning.strand_blockers[pair])
	if _blockers.is_empty():
		_radii = [tuning.neck_radius, tuning.shoulder_radius, tuning.shoulder_radius]
	_find_shapes(skeleton)


## True when this body has anything to move.
func is_useful() -> bool:
	return not (_soft.is_empty() and _strands.is_empty() and _joints.is_empty())


## Forgets all motion, for a body that has just appeared somewhere else.
func reset() -> void:
	_started = false


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var turn := skeleton.get_global_transform_interpolated().basis.orthonormalized()
	_bend_joints(skeleton)
	_breathe(delta)
	if delta <= 0.0:
		return
	var before := _felt
	_felt = _felt.lerp(velocity, 1.0 - exp(-28.0 * delta)) if _started else velocity
	var jolt := (_felt - before).limit_length(JOLT)
	for soft in _soft:
		_swing(skeleton, soft, turn, jolt, delta)
	if not _strands.is_empty():
		_place_capsules(skeleton)
	for strand in _strands:
		_blow(skeleton, strand, turn, jolt, delta)
	_started = true


# --- Soft tissue --------------------------------------------------------------

func _swing(skeleton: Skeleton3D, soft: SoftBone, turn: Basis, jolt: Vector3, delta: float) -> void:
	var group := soft.tuning
	var pose := skeleton.get_bone_global_pose(soft.bone)
	var at := turn * pose.origin
	if not _started:
		soft.last = at
		soft.last_speed = Vector3.ZERO
		soft.offset = Vector3.ZERO
		soft.speed = Vector3.ZERO
	var speed := (at - soft.last) / delta
	speed = soft.last_speed.lerp(speed, 1.0 - exp(-45.0 * delta))
	soft.speed -= ((speed - soft.last_speed).limit_length(JOLT) + jolt) * group.inertia
	soft.last = at
	soft.last_speed = speed
	# Weight shifts with the way the body is held; upright is already in the model.
	var frame := turn * pose.basis
	var upright := frame * skeleton.get_bone_global_rest(soft.bone).basis.inverse() * Vector3.DOWN
	var rest := (Vector3.DOWN - upright) * 0.5 * group.sag * (tuning.water_weight if in_water else 1.0)
	var pull := TAU * group.frequency
	var drag := 2.0 * group.damping * pull * (tuning.water_damping if in_water else 1.0)
	var steps := clampi(ceili(delta / STEP), 1, MAX_STEPS)
	var step := minf(delta / steps, STEP * 2.0)
	for i in steps:
		soft.speed = (soft.speed + (rest - soft.offset) * pull * pull * step) / (1.0 + drag * step)
		soft.offset += soft.speed * step
	var local := frame.inverse() * soft.offset
	for axis in 3:
		var limit := maxf(group.limit[axis], 0.0001)
		local[axis] = limit * tanh(local[axis] / limit)
	# Past twice the limit nothing more can be stored up, so it settles at once.
	soft.offset = soft.offset.limit_length(maxf(group.limit.length(), 0.001) * 2.0)
	pose.origin += pose.basis * local * tuning.amount
	skeleton.set_bone_global_pose(soft.bone, pose)


# --- Loose strands --------------------------------------------------------------

func _add_strand(skeleton: Skeleton3D, side: String) -> void:
	var strand := Strand.new()
	var from_anchor := skeleton.get_bone_global_rest(_anchor).affine_inverse() if _anchor >= 0 else Transform3D.IDENTITY
	for i in tuning.strand_joints:
		var bone := skeleton.find_bone("%s_%02d_%s" % [tuning.strand_prefix, i + 1, side])
		if bone < 0:
			return
		strand.bones.append(bone)
		strand.rest.append(from_anchor * skeleton.get_bone_global_rest(bone).origin)
	var last := skeleton.get_bone_global_rest(strand.bones[-1])
	var length := strand.rest[-1].distance_to(strand.rest[-2])
	strand.rest.append(from_anchor * (last.origin + last.basis.y.normalized() * length))
	strand.at.resize(strand.rest.size())
	strand.speed.resize(strand.rest.size())
	_strands.append(strand)


func _blow(skeleton: Skeleton3D, strand: Strand, turn: Basis, jolt: Vector3, delta: float) -> void:
	var anchor := Transform3D(turn, Vector3.ZERO) * skeleton.get_bone_global_pose(_anchor)
	var count := strand.rest.size()
	var goal := PackedVector3Array()
	for point in strand.rest:
		goal.append(anchor * point)
	if not _started:
		strand.at = goal.duplicate()
		strand.speed.fill(Vector3.ZERO)
	var steps := clampi(ceili(delta / STEP), 1, MAX_STEPS)
	var step := minf(delta / steps, STEP * 2.0)
	var drag := tuning.strand_drag * (3.0 if in_water else 1.0)
	var weight := Vector3.DOWN * GRAVITY * (tuning.water_weight if in_water else 1.0)
	# The combed shape already holds its own weight while the body is upright.
	var combed := (anchor.basis * skeleton.get_bone_global_rest(_anchor).basis.inverse()) * Vector3.DOWN * GRAVITY
	var root := strand.at[0]
	var sharpest := deg_to_rad(tuning.strand_bend)
	for n in steps:
		strand.at[0] = root.lerp(goal[0], float(n + 1) / steps)
		for i in range(1, count):
			var share := float(i) / (count - 1)
			var stiff := lerpf(tuning.strand_stiffness.x, tuning.strand_stiffness.y, share)
			var speed := strand.speed[i] - jolt / steps
			speed += ((goal[i] - strand.at[i]) * stiff + weight - combed * (tuning.water_weight if in_water else 1.0) + (-_felt - speed) * drag * share) * step
			speed /= 1.0 + tuning.strand_damping * step
			var to := strand.at[i] + speed * step
			# Never longer than it is, nor further round than it may swing, nor inside the body.
			var length := goal[i].distance_to(goal[i - 1])
			var way := (to - strand.at[i - 1]).normalized()
			var combed_way := (goal[i] - goal[i - 1]).normalized()
			var angle := combed_way.angle_to(way)
			var most := deg_to_rad(tuning.strand_swing) * (0.5 + 0.5 * share)
			if angle > most:
				way = combed_way.slerp(way, most / angle)
			if i > 1:
				var before := (strand.at[i - 1] - strand.at[i - 2]).normalized()
				var bend := before.angle_to(way)
				if bend > sharpest:
					way = before.slerp(way, sharpest / bend)
			to = strand.at[i - 1] + way * length
			for again in 6:
				var clear := _keep_out(turn, to)
				if clear == to:
					break
				to = strand.at[i - 1] + (clear - strand.at[i - 1]).normalized() * length
			strand.speed[i] = (to - strand.at[i]) / step
			strand.at[i] = to
	var back := turn.inverse()
	for i in strand.bones.size():
		var pose := skeleton.get_bone_global_pose(strand.bones[i])
		var way := (back * (strand.at[i + 1] - strand.at[i])).normalized()
		var axis := pose.basis.y.normalized()
		if axis.dot(way) < 0.99999:
			pose.basis = Basis(Quaternion(axis, way)) * pose.basis
			skeleton.set_bone_global_pose(strand.bones[i], pose)


## Neck and shoulders push strands aside. The face is kept clear by the swing limit.
func _keep_out(turn: Basis, point: Vector3) -> Vector3:
	for i in _capsules.size() / 2:
		point = _outside(point, turn * _capsules[i * 2], turn * _capsules[i * 2 + 1], _radii[i])
	return point


## Neck first, then the shoulders, as pairs of ends seen from the body.
func _place_capsules(skeleton: Skeleton3D) -> void:
	_capsules.clear()
	for pair in _blockers:
		_capsules.append(skeleton.get_bone_global_pose(pair.x).origin)
		_capsules.append(skeleton.get_bone_global_pose(pair.y).origin)
	if not _blockers.is_empty():
		return
	if _neck < 0 or _head < 0:
		return
	_capsules.append(skeleton.get_bone_global_pose(_neck).origin)
	_capsules.append(skeleton.get_bone_global_pose(_head).origin)
	for pair in _shoulders:
		if pair.x >= 0 and pair.y >= 0:
			_capsules.append(skeleton.get_bone_global_pose(pair.x).origin)
			_capsules.append(skeleton.get_bone_global_pose(pair.y).origin)


func _outside(point: Vector3, from: Vector3, to: Vector3, radius: float) -> Vector3:
	var near := Geometry3D.get_closest_point_to_segment(point, from, to)
	var away := point - near
	var distance := away.length()
	return near + away * (radius / distance) if distance < radius and distance > 0.0001 else point


# --- Shapes ---------------------------------------------------------------------

func _find_shapes(skeleton: Skeleton3D) -> void:
	for mesh in meshes:
		if mesh.mesh is not ArrayMesh:
			continue
		var breath := mesh.find_blend_shape_by_name(&"breathe")
		if breath >= 0:
			_breath_shape[mesh] = breath
		for key: String in shapes:
			var index := mesh.find_blend_shape_by_name(key)
			if index >= 0:
				if not _shape_index.has(StringName(key)):
					_shape_index[StringName(key)] = []
				_shape_index[StringName(key)].append([mesh, index])
	for key: StringName in _shape_index:
		var info: Dictionary = shapes[String(key)]
		var joint := JointShape.new()
		joint.name = key
		joint.bone = skeleton.find_bone(info["bone"])
		var child := skeleton.find_bone(info["child"])
		if joint.bone < 0 or child < 0:
			continue
		joint.way = skeleton.get_bone_rest(child).origin.normalized()
		var target: Array = info["target"]
		joint.target = Vector3(target[0], target[1], target[2]).normalized()
		joint.reach = (skeleton.get_bone_rest(joint.bone).basis * joint.way).normalized().angle_to(joint.target)
		_joints.append(joint)


func _bend_joints(skeleton: Skeleton3D) -> void:
	for joint in _joints:
		var way := skeleton.get_bone_pose_rotation(joint.bone) * joint.way
		var value := clampf(1.0 - way.angle_to(joint.target) / joint.reach, 0.0, 1.0)
		if absf(value - joint.value) < 0.004:
			continue
		joint.value = value
		for entry: Array in _shape_index[joint.name]:
			(entry[0] as MeshInstance3D).set_blend_shape_value(entry[1], value)


func _breathe(delta: float) -> void:
	_effort = lerpf(_effort, effort, 1.0 - exp(-(0.8 if effort > _effort else 0.25) * delta))
	_breath = fposmod(_breath + delta * lerpf(tuning.breath_rate.x, tuning.breath_rate.y, _effort) * (0.6 if in_water else 1.0), 1.0)
	# In a little quicker than out, with a rest before the next breath.
	var wave := smoothstep(0.0, 0.38, _breath) * (1.0 - smoothstep(0.42, 0.92, _breath))
	for mesh in _breath_shape:
		mesh.set_blend_shape_value(_breath_shape[mesh], wave * tuning.breath_depth * lerpf(1.0, 1.5, _effort))
