class_name BossTactics
extends RefCounted
## Fights the Sovereign for a mission pilot: keeps moving, shoots the Crown, dodges
## what is announced, pulls the cable.
##
## With [member is_human] it plays like a person: late, not quite on target, missing
## some warnings, raising the shield now and then, and living on health pickups.

const NOTICED: Array[Sovereign.State] = [
	Sovereign.State.LUNGE_WARN, Sovereign.State.TAIL_WARN, Sovereign.State.ORBS_WARN, Sovereign.State.WHIRL_WARN, Sovereign.State.BEAM_WARN]
const DODGE_CHANCE := 0.7
const SHIELD_CHANCE := 0.25
const AIM_ERROR := 2.5

enum Answer { NONE, DODGE, SHIELD }

var pilot: MissionPilot
var is_human: bool = false
var seen: Dictionary[String, int] = {}
var watch: BossWatch

var _boss: Sovereign
var _player: Player
var _state: Sovereign.State = Sovereign.State.SLEEP
var _ticks: int = 0
var _side: float = 1.0
var _shield_left: int = 0
# What a person does about the attack that was announced, and how late.
var _answer: Answer = Answer.NONE
var _delay: int = 0
var _noise := FastNoiseLite.new()
var _clock: int = 0
var _trail: PackedVector3Array = []


func _init(for_pilot: MissionPilot, human: bool = false) -> void:
	pilot = for_pilot
	is_human = human
	_noise.seed = randi()
	_noise.frequency = 0.011


## One tick of the fight.
func fight() -> void:
	# After a death the level is loaded again; there is nobody to steer until then.
	if not is_instance_valid(pilot.player) or not pilot.player.is_inside_tree() or not pilot.level.is_inside_tree():
		await pilot._ticks(1)
		return
	if not is_instance_valid(_boss) or not _boss.is_inside_tree():
		_meet()
	if _boss.state != _state:
		_state = _boss.state
		_ticks = 0
		var title: String = Sovereign.State.keys()[_state]
		seen[title] = seen.get(title, 0) + 1
		if _state in NOTICED:
			_choose_answer()
	_ticks += 1
	_clock += 1
	_shoot()
	_move()
	await _defend()
	await pilot._ticks(1)


func _meet() -> void:
	_boss = pilot.level.get_node("Boss")
	_player = pilot.player
	_state = Sovereign.State.SLEEP
	_shield_left = 0
	_trail.clear()
	if _boss.state != Sovereign.State.SLEEP:
		watch = BossWatch.new(_boss)


func _choose_answer() -> void:
	_delay = randi_range(15, 21) if is_human else 0
	_answer = Answer.DODGE
	if is_human:
		var roll := randf()
		_answer = Answer.DODGE if roll < DODGE_CHANCE else Answer.NONE
		if roll < DODGE_CHANCE and randf() < SHIELD_CHANCE:
			_answer = Answer.SHIELD


# --- Shooting ---

func _shoot() -> void:
	if _boss.cable.is_loose and pilot._can_see(_boss.cable) and (not is_human or _ticks > 40):
		pilot._hold(&"attack", false)
		pilot._aim(_boss.cable.global_position)
		pilot._hold(&"ability_grasp", _clock % 40 > 8)
		return
	pilot._hold(&"ability_grasp", false)
	pilot._hold(&"aim", _shield_left <= 0)
	var target: Node3D = _boss.crown
	if is_human:
		for orb in _player.get_tree().get_nodes_in_group(&"targets"):
			if orb is ResonanceOrb and (orb as Node3D).global_position.distance_to(_player.global_position) < 11.0:
				target = orb
	var goal := target.global_position
	var distance := _player.global_position.distance_to(goal)
	if target == _boss.crown:
		goal += _boss.velocity * distance / 60.0
	if is_human:
		# A person follows what was there a moment ago, and never quite steadily.
		_trail.append(goal)
		if _trail.size() > 18:
			_trail.remove_at(0)
		goal = _trail[0]
		var reach := distance * tan(deg_to_rad(AIM_ERROR)) * 2.2
		goal += Vector3(_noise.get_noise_2d(_clock, 0), _noise.get_noise_2d(_clock, 300), _noise.get_noise_2d(_clock, 600)) * reach
	pilot._aim(goal)
	# A person also lets go of the trigger to look around.
	var is_resting := is_human and _clock % 200 < 55
	pilot._hold(&"attack", _shield_left <= 0 and not is_resting and pilot._can_see(target))


# --- Not being hit ---

func _defend() -> void:
	_shield_left -= 1
	var vortex := _player.abilities.get_ability(&"vortex") as Vortex
	if vortex.can_activate() and _player.global_position.distance_to(_boss.global_position) < 11.0 and _clock % 30 == 0:
		await pilot._tap(&"ability_vortex")
	pilot._hold(&"shield", _shield_left > 0)
	if _answer == Answer.NONE:
		return
	var length := int(_boss._length * 60.0)
	var must := false
	match _state:
		Sovereign.State.LUNGE_WARN:
			must = _ticks == maxi(int(length * 0.86), _delay)
		Sovereign.State.LUNGE:
			must = is_human and _ticks == _delay
		Sovereign.State.TAIL_WARN:
			must = _ticks == maxi(int(length * 0.7), _delay)
		Sovereign.State.WHIRL, Sovereign.State.BEAM:
			must = _ticks % 75 == 40
		Sovereign.State.ORBS:
			must = _ticks % 90 == 60
	if not must:
		return
	if _answer == Answer.SHIELD:
		_shield_left = 55
	else:
		await pilot._tap(&"dash")


# --- Moving ---

## Circles the bowl at mid height, at a distance where the Crown is easy to hit.
func _move() -> void:
	var middle := _boss.arena.global_position
	var offset := _player.global_position - middle
	var out := Vector2(offset.x, offset.z).length()
	if _clock % 240 == 0:
		_side = -_side
	var pickup := _pickup() if is_human and _player.health.fraction() < 0.5 else null
	if pickup:
		_walk_to(pickup.global_position)
		return
	var away := _player.global_position.distance_to(_boss.global_position)
	var escapes := _state == Sovereign.State.WHIRL and _answer != Answer.NONE
	pilot._hold(&"sprint", escapes)
	pilot._hold(&"move_right", _side > 0.0)
	pilot._hold(&"move_left", _side < 0.0)
	pilot._hold(&"move_forward", not escapes and (away > 25.0 or out > _boss.arena_radius))
	pilot._hold(&"move_back", (escapes or away < 13.0) and out < _boss.arena_radius - 2.0)
	pilot._hold(&"descend", offset.y > 16.0)
	pilot._hold(&"jump", offset.y < 4.0)


## Swims towards a place while looking wherever the aim is.
func _walk_to(goal: Vector3) -> void:
	var offset := goal - _player.get_aim_point()
	var local := Basis(Vector3.UP, pilot.rig.yaw).inverse() * offset
	var flat := Vector2(local.x, local.z).length()
	pilot._hold(&"move_right", local.x > flat * 0.38)
	pilot._hold(&"move_left", local.x < -flat * 0.38)
	pilot._hold(&"move_back", local.z > flat * 0.38)
	pilot._hold(&"move_forward", local.z < -flat * 0.38)
	pilot._hold(&"sprint", true)
	pilot._hold(&"descend", offset.y < -1.0)
	pilot._hold(&"jump", offset.y > 1.0)


func _pickup() -> Node3D:
	var best: Node3D = null
	for node in pilot.level.get_node("Pickups").get_children():
		var pickup := node as Pickup
		if pickup == null or pickup.is_queued_for_deletion() or pickup.kind != Pickup.Kind.HEALTH:
			continue
		var far := pickup.global_position.distance_to(_player.global_position)
		if far < 60.0 and pickup.global_position.distance_to(_boss.arena.global_position) < _boss.arena_radius + 4.0 and (best == null or far < best.global_position.distance_to(_player.global_position)):
			best = pickup
	return best
