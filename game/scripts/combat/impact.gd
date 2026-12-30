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
	if not (target is Enemy or target is SovereignHurtbox):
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


static func _way(hit: HitInfo) -> Vector3:
	if hit.impulse.length_squared() > 0.01:
		return hit.impulse
	return -hit.normal
