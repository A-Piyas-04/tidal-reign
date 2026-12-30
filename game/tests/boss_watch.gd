class_name BossWatch
extends RefCounted
## Measures the Sovereign during a fight: how often its visible skin lies inside a
## pillar, and how smoothly it moves.

const TURNS := 24
const LEVELS := 7
## Testing the skin is slow, so it happens on every fifth tick.
const EVERY := 5

var ticks: int = 0
## Tests of the skin, and those that found it more than 0.3 m inside rock.
var tests: int = 0
var inside: int = 0
## The same without the head that has just rammed a pillar.
var inside_by_accident: int = 0
var deepest: float = 0.0
## Ticks in which the turning or the movement reversed abruptly.
var jerks: int = 0
var largest_push: float = 0.0
var by_state: Dictionary[String, int] = {}
var shakes_by_state: Dictionary[String, int] = {}

var _boss: Sovereign
var _model: Node3D
var _skin: PackedVector3Array = []
var _rocks: Array[Dictionary] = []
var _last: Transform3D
var _step: Vector3
var _turn: float = 0.0


func _init(boss: Sovereign) -> void:
	_boss = boss
	_model = boss.visual.get_node("Model")
	var body := _model.find_child("Body", true, false) as MeshInstance3D
	var faces := body.mesh.get_faces()
	for i in range(0, faces.size(), 331):
		_skin.append(body.transform * faces[i])
	for rock: Node3D in boss.get_tree().get_nodes_in_group(Sovereign.PILLAR_GROUP):
		var reach := PackedFloat32Array()
		reach.resize(TURNS * LEVELS)
		for shape: CollisionShape3D in rock.find_children("*", "CollisionShape3D", true, false):
			for corner in shape.shape.get_debug_mesh().get_faces():
				var at := shape.global_transform * corner - rock.global_position
				var slot := _slot(at)
				reach[slot] = maxf(reach[slot], Vector2(at.x, at.z).length())
		_rocks.append({"place": rock.global_position, "reach": reach})
	_last = boss.global_transform
	boss.get_tree().physics_frame.connect(_tick)


static func _slot(at: Vector3) -> int:
	var turn := int(fposmod(atan2(at.x, at.z) / TAU, 1.0) * TURNS) % TURNS
	return clampi(int(at.y / 4.0), 0, LEVELS - 1) * TURNS + turn


## Runs by itself on every tick, whatever the pilot is waiting for.
func _tick() -> void:
	if not is_instance_valid(_boss) or not _boss.is_inside_tree():
		return
	var delta := _boss.get_physics_process_delta_time()
	if _boss.state == Sovereign.State.SLEEP or _boss.state == Sovereign.State.FREED:
		return
	ticks += 1
	var state: String = Sovereign.State.keys()[_boss.state]
	if ticks % EVERY == 0:
		_test_skin(state)
	var step := _boss.global_position - _last.origin
	var turn := angle_difference(_last.basis.get_euler().y, _boss.global_rotation.y)
	var push := (step - _boss.velocity * delta).length()
	largest_push = maxf(largest_push, push)
	# A shake is a change of direction from one tick to the next.
	if turn * _turn < 0.0 and absf(turn - _turn) > 0.012 or step.dot(_step) < 0.0 and (step - _step).length() > 0.12:
		if _boss.state not in [Sovereign.State.LUNGE, Sovereign.State.STUNNED, Sovereign.State.RECOVER] or _boss._time > 0.1:
			jerks += 1
			shakes_by_state[state] = shakes_by_state.get(state, 0) + 1
	_turn = turn
	_step = step
	_last = _boss.global_transform


func _test_skin(state: String) -> void:
	tests += 1
	var depth := 0.0
	var behind_head := 0.0
	var is_near := _boss.steering.overlap(_boss.steering_place(), _boss.global_rotation.y) > -1.5
	for point in _skin if is_near else PackedVector3Array():
		var bent := SovereignSteering.deform(point, _boss.steering.fold, _boss.steering.curl)
		var at := _model.global_transform * bent
		for rock in _rocks:
			var from: Vector3 = at - rock.place
			var out := Vector2(from.x, from.z).length()
			if out > 4.0 or from.y > 25.0:
				continue
			var reach: float = rock.reach[_slot(from)]
			depth = maxf(depth, reach - out)
			if point.z > -5.0:
				behind_head = maxf(behind_head, reach - out)
	deepest = maxf(deepest, depth)
	if depth > 0.3:
		inside += 1
		var is_ram := _boss.state in [Sovereign.State.LUNGE, Sovereign.State.STUNNED] and behind_head <= 0.3
		if not is_ram:
			inside_by_accident += 1
			by_state[state] = by_state.get(state, 0) + 1


func summary() -> String:
	return "skin in rock %.2f %% of %d tests (%.2f %% with rams, deepest %.1f m) %s; %d ticks with %d shakes %s, largest push %.2f m" % [
		100.0 * inside_by_accident / maxi(tests, 1), tests, 100.0 * inside / maxi(tests, 1), deepest, by_state, ticks, jerks, shakes_by_state, largest_push]
