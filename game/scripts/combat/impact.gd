class_name Impact
extends RefCounted
## What a blow feels like: water in the direction of the hit, a shudder of whoever
## took it, a moment of stillness, a kick of the camera and of the controller, and
## the sound of the weight behind it. Every hit goes through here, so all of them
## speak the same language.

enum Weight { LIGHT, HEAVY, FINISHER }

const HEAVY_FROM := 30.0
const FINISHER_FROM := 60.0
## effect, its size, stop in seconds, shake, weak and strong motor, seconds they run.
const FEEL: Dictionary[Weight, Array] = {
	Weight.LIGHT: [&"hit_spray", 0.85, 0.03, 0.10, 0.25, 0.0, 0.07],
	Weight.HEAVY: [&"hit_spray", 1.35, 0.055, 0.2, 0.45, 0.3, 0.12],
	Weight.FINISHER: [&"hit_burst", 1.0, 0.1, 0.38, 0.8, 0.8, 0.22],
}
const SOUNDS: Dictionary[Weight, StringName] = {
	Weight.LIGHT: &"hit_light", Weight.HEAVY: &"hit_heavy", Weight.FINISHER: &"hit_finisher",
}


static func weigh(hit: HitInfo) -> Weight:
	if hit.damage >= FINISHER_FROM:
		return Weight.FINISHER
	return Weight.HEAVY if hit.damage >= HEAVY_FROM else Weight.LIGHT


## The hero struck something that can suffer.
static func dealt(target: Object, hit: HitInfo) -> void:
	if not (target is Enemy or target is BossHurtbox):
		return
	var weight := weigh(hit)
	var feel := FEEL[weight]
	Fx.spawn(feel[0], hit.position, _way(hit), feel[1])
	Audio.play(SOUNDS[weight], hit.position)
	# Many small hits in a row, as in the whirlpool, must not hold up the game.
	if weight != Weight.LIGHT or hit.category == &"blade":
		Fx.hit_stop(feel[2])
	Fx.shake(feel[3])
	Fx.vibrate(feel[4], feel[5], feel[6])


## The hero was struck.
static func taken(player: Player, hit: HitInfo) -> void:
	var strength := clampf(hit.damage / 24.0, 0.35, 1.0)
	Fx.spawn(&"hit_spray", player.get_aim_point(), _way(hit), 0.8 + 0.6 * strength)
	Audio.play(&"player_hit", player)
	Fx.hit_stop(0.035 + 0.045 * strength)
	Fx.shake(clampf(hit.damage / 45.0, 0.2, 0.65))
	Fx.vibrate(0.4 + 0.5 * strength, strength, 0.14 + 0.16 * strength)


## Something huge landed, broke or roared at [param at]. The nearer the hero, the more
## the ground, the view, the controller and the music feel it. [param power] is 0 to 1.
static func quake(at: Vector3, power: float, reach: float = 45.0) -> void:
	if not is_instance_valid(Game.player):
		return
	var near := 1.0 - smoothstep(reach * 0.2, reach, at.distance_to(Game.player.global_position))
	var felt := power * near
	if felt < 0.03:
		return
	Audio.play(&"quake_boom" if power > 0.6 else &"quake_thud", at)
	Audio.hush(0.25 + 0.5 * felt, felt)
	Fx.quake(felt)
	Fx.shake(felt * 0.55)
	Fx.vibrate(0.35 * felt, felt, 0.2 + 0.45 * felt)


static func _way(hit: HitInfo) -> Vector3:
	if hit.impulse.length_squared() > 0.01:
		return hit.impulse
	return -hit.normal
