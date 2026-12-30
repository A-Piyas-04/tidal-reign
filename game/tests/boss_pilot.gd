class_name BossPilot
extends MissionPilot
## Fights the Sovereign several times from the boss checkpoint and reports how it went.
##
## python tools/gd.py window --fixed-fps 60 --disable-vsync --resolution 160x90 res://tests/boss_run.tscn -- --level=abyss --from=boss [--human] [--tries=3] [--difficulty=1] [--draw]
##
## --human plays like a person (see BossTactics) and does not heal by itself. After a
## death it waits for the game's own restart from the checkpoint.

const FIGHT_LIMIT := 900.0

var _wins: int = 0
var _losses: int = 0
var _is_human: bool = OS.get_cmdline_user_args().has("--human")
var _hits: Dictionary[String, int] = {}


func _ready() -> void:
	# Earlier levels teach these.
	for id in [&"hydro_shot", &"tidal_blade", &"hydro_shield", &"vortex", &"water_grasp", &"leviathan_surge"]:
		Game.unlock(id)
	super()
	is_mortal = is_mortal or _is_human


func _play_level() -> void:
	var tries := int(options.get("tries", "1"))
	Settings.set_value(&"difficulty", int(options.get("difficulty", "1")))
	# Nobody watches: fights run several times faster undrawn. The level itself cannot load that way.
	RenderingServer.render_loop_enabled = OS.get_cmdline_user_args().has("--draw")
	for number in tries:
		while mission.current and mission.current.kind != MissionStep.Kind.DEFEAT:
			await _ticks(1)
		if mission.current == null:
			break
		await _try(number + 1)
		_release_all()
		if failures > 0:
			return
		if number + 1 < tries:
			if not player.health.is_dead:
				Game.reload_checkpoint()
			await _wait_for_level()
	print("\nWON %d OF %d" % [_wins, _wins + _losses])


func _try(number: int) -> void:
	var boss := level.get_node("Boss") as Sovereign
	print("  try %d: boss %d of %d, hero %d, phase %d" % [number, boss.health.current, boss.health.maximum, player.health.current, boss.phase])
	var won := [false]
	var damage := [0.0]
	var ticks := [0]
	_hits.clear()
	player.hurt.connect(func(hit: HitInfo) -> void:
		damage[0] += hit.damage
		var state: String = Sovereign.State.keys()[boss.state]
		_hits[state] = _hits.get(state, 0) + 1)
	boss.freed.connect(func() -> void: won[0] = true)
	boss.phase_changed.connect(func(phase: int) -> void: print("      phase %d after %d s, took %d" % [phase, ticks[0] / 60, damage[0]]))
	var tactics := BossTactics.new(self, _is_human)
	var started := Engine.get_physics_frames()
	while not won[0] and not player.health.is_dead and ticks[0] < FIGHT_LIMIT * 60.0:
		await tactics.fight()
		_heal()
		ticks[0] = Engine.get_physics_frames() - started
	_wins += int(won[0])
	_losses += int(player.health.is_dead)
	failures += int(not won[0] and not player.health.is_dead)
	print("    %s in phase %d after %d s, boss at %d %%, took %d, hits %s" % ["WON " if won[0] else "LOST", boss.phase, ticks[0] / 60, boss.health.fraction() * 100.0, damage[0], _hits])
	print("      attacks %s" % tactics.seen)
	print("      %s" % tactics.watch.summary())
