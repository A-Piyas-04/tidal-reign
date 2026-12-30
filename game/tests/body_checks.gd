extends Node
## Checks every hero body and costume: bones, clips, soft motion, strands and joint shapes.
##
## python tools/gd.py headless --fixed-fps 60 res://tests/body_checks.tscn [-- --only=male]
## --only=female or --only=male looks at one hero's bodies.

const STEP := 1.0 / 60.0

var failed: int = 0
## Furthest travel seen per soft bone, in the bone's own axes.
var _travel: Dictionary[String, Vector3] = {}
var _stretch: float = 0.0
var _neck_gap: float = INF
var _sharpest: float = 0.0
## What the body was doing when a strand went deepest.
var _doing: String = ""
var _deepest: String = ""
var _is_broken: bool = false
var _shape_peak: Dictionary[String, float] = {}


func _ready() -> void:
	var looks: Dictionary[String, PackedScene] = {}
	for hero: StringName in [&"protagonist_female", &"protagonist_male"]:
		var profile := Game.profile(hero)
		if profile.costumes.is_empty():
			looks[hero] = profile.visual_scene
		for outfit in profile.costumes:
			looks["%s in %s" % [hero, outfit.display_name]] = load(outfit.scene_path)
	var bones: PackedStringArray = []
	var only := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=")
	for title in looks:
		if only != "" and not title.contains("_" + only):
			continue
		print("\n", title)
		var names := await _check(looks[title], title.contains("_female"), title.contains("Stormbreaker"))
		if title.contains("_female"):
			_report(bones.is_empty() or bones == names, "shares its skeleton with the other costume")
			bones = names
	print("\n%s" % ("ALL CHECKS PASSED" if failed == 0 else "%d FAILED" % failed))
	get_tree().quit(1 if failed else 0)


func _check(scene: PackedScene, is_soft: bool, has_cape: bool) -> PackedStringArray:
	_travel.clear()
	_shape_peak.clear()
	_stretch = 0.0
	_neck_gap = INF
	_sharpest = 0.0
	_is_broken = false
	var body := scene.instantiate() as AnimatedCharacterVisual
	add_child(body)
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var names: PackedStringArray = []
	for bone in skeleton.get_bone_count():
		names.append("%s %s" % [skeleton.get_bone_name(bone), skeleton.get_bone_rest(bone).origin.snappedf(0.0001)])
	var lost := 0
	for clip in body.clips.get_animation_list():
		var animation := body.clips.get_animation(clip)
		for track in animation.get_track_count():
			var bone := animation.track_get_path(track).get_concatenated_subnames()
			lost += 1 if bone != "" and skeleton.find_bone(bone) < 0 else 0
	_report(lost == 0, "all %d clips find their bones" % body.clips.get_animation_list().size())
	var soft := skeleton.get_node_or_null("SoftMotion") as SoftMotion
	_report((soft != null and soft.is_useful()) == (is_soft or has_cape), "soft motion is %s" % ("on" if is_soft or has_cape else "off, as this body has no such bones"))
	if soft:
		soft.modification_processed.connect(_measure.bind(skeleton, soft))
	var ground := MovementState.Id.GROUND
	var run := Vector3(0, 0, -10)
	await _play(body, ground, Vector3.ZERO, 1.0)
	_travel.clear()
	await _play(body, ground, run, 1.0)
	_travel.clear()
	await _play(body, ground, run, 1.5)
	var running := _travel.duplicate()
	for move: StringName in AnimatedCharacterVisual.ACTIONS:
		body.play_action(move)
		_doing = move
		await _play(body, ground, run if String(move).contains("dodge") else Vector3.ZERO, 0.9)
	_doing = "moving"
	for state: Array in [[MovementState.Id.AIR, Vector3(0, 9, -8)], [MovementState.Id.AIR, Vector3(0, -22, -8)], [ground, Vector3.ZERO], [MovementState.Id.UNDERWATER, Vector3(0, 0, -11)], [MovementState.Id.SURF, Vector3(9, 3, -16)], [MovementState.Id.SURF, Vector3(-9, -3, -16)]]:
		await _play(body, state[0], state[1], 0.8)
	var usual_gap := _neck_gap
	var usual_place := _deepest
	# Thrown about and turned over at once, as by a blast or a teleport.
	for i in 12:
		body.rotation = Vector3(i * 1.7, i * 2.3, i * 0.9)
		body.position = Vector3(i * 40.0, 0, 0)
		await _play(body, ground, Vector3(60, -40, 50) * (1.0 if i % 2 else -1.0), 0.1)
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO
	if soft:
		_report(not _is_broken, "no pose ever breaks")
		for group in soft.tuning.soft_bones:
			for bone in group.bones:
				var most: Vector3 = _travel[bone]
				var limit := group.limit * soft.tuning.amount
				_report(most.x <= limit.x + 1e-5 and most.y <= limit.y + 1e-5 and most.z <= limit.z + 1e-5, "%-14s stays inside its limits: %s of %s mm, running %s" % [bone, (most * 1000).snappedf(0.1), limit * 1000, ((running[bone] as Vector3) * 1000).snappedf(0.1)])
				var pace: Vector3 = running[bone]
				_report(pace.length() > 0.0008 and pace.x < limit.x * 0.9 and pace.y < limit.y * 0.9 and pace.z < limit.z * 0.9, "%-14s moves while running, but not up against its limits" % bone)
		_report(_stretch < 0.01, "strands keep their length (%.2f %%)" % (_stretch * 100.0))
		if has_cape:
			_report(_sharpest < 60.0, "the cape curves and never folds (%.0f degrees at most)" % _sharpest)
			_report(usual_gap > -0.03, "the cape stays out of the back and legs (%.1f mm at %s; %.1f when thrown about)" % [usual_gap * 1000.0, usual_place, _neck_gap * 1000.0])
		else:
			_report(_neck_gap > -0.004, "strands stay out of the neck (%.1f mm)" % (_neck_gap * 1000.0))
		for key: String in soft.shapes:
			_report(_shape_peak.get(key, 0.0) > 0.15, "shape %-12s is used, up to %.2f" % [key, _shape_peak.get(key, 0.0)])
		await _play(body, ground, Vector3.ZERO, 3.0)
		_travel.clear()
		await _play(body, ground, Vector3.ZERO, 1.0)
		var still := 0.0
		for bone in _travel:
			still = maxf(still, _travel[bone].length())
		_report(still < 0.0015, "comes to rest when she stands (%.2f mm)" % (still * 1000.0))
	body.queue_free()
	await get_tree().process_frame
	return names


func _play(body: AnimatedCharacterVisual, state: MovementState.Id, velocity: Vector3, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		body.set_motion(state, velocity, velocity.length() > 9.0, STEP)
		await get_tree().process_frame


func _measure(skeleton: Skeleton3D, soft: SoftMotion) -> void:
	for group in soft.tuning.soft_bones:
		for name in group.bones:
			var bone := skeleton.find_bone(name)
			var rest := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)) * skeleton.get_bone_rest(bone)
			var away := rest.basis.inverse() * (skeleton.get_bone_global_pose(bone).origin - rest.origin)
			_is_broken = _is_broken or not away.is_finite()
			_travel[name] = (_travel.get(name, Vector3.ZERO) as Vector3).max(away.abs())
	var neck := skeleton.get_bone_global_pose(skeleton.find_bone("neck_01")).origin
	var head := skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin
	for side: String in ["l", "r"]:
		for i in range(2, 4):
			var bone := skeleton.find_bone("%s_%02d_%s" % [soft.tuning.strand_prefix, i, side])
			var at := skeleton.get_bone_global_pose(bone).origin
			var before := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).origin
			var length := skeleton.get_bone_rest(bone).origin.length()
			_is_broken = _is_broken or not at.is_finite()
			_stretch = maxf(_stretch, absf(at.distance_to(before) / length - 1.0))
			if soft.tuning.strand_blockers.is_empty():
				_neck_gap = minf(_neck_gap, at.distance_to(Geometry3D.get_closest_point_to_segment(at, neck, head)) - soft.tuning.neck_radius)
			for pair: String in soft.tuning.strand_blockers:
				var ends := pair.split(":")
				var from := skeleton.get_bone_global_pose(skeleton.find_bone(ends[0])).origin
				var to := skeleton.get_bone_global_pose(skeleton.find_bone(ends[1])).origin
				var gap := at.distance_to(Geometry3D.get_closest_point_to_segment(at, from, to)) - soft.tuning.strand_blockers[pair]
				if gap < _neck_gap:
					_neck_gap = gap
					_deepest = "%s, joint %d_%s in %s" % [_doing, i, side, pair]
			var along := skeleton.get_bone_global_pose(bone).basis.y
			_sharpest = maxf(_sharpest, rad_to_deg(along.angle_to(skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.y)))
	for mesh in soft.meshes:
		for key: String in soft.shapes:
			var index := mesh.find_blend_shape_by_name(key)
			if index >= 0:
				_shape_peak[key] = maxf(_shape_peak.get(key, 0.0), mesh.get_blend_shape_value(index))


func _report(ok: bool, text: String) -> void:
	failed += 0 if ok else 1
	print("  %s  %s" % ["ok   " if ok else "FAIL ", text])
