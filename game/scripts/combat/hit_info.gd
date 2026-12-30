class_name HitInfo
extends RefCounted
## Everything a target needs to react to one hit.

var damage: float = 0.0
var impulse: Vector3 = Vector3.ZERO
var position: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
## projectile, blade, spear, burst, grasp, counter, bullet, bite, shock or boss.
var category: StringName = &"projectile"
## Seconds of stagger against a target with no resistance.
var stagger: float = 0.0
## What the shield did with it: "blocked", "perfect", or empty when it was not stopped.
var answer: StringName = &""
## Who did it, or null when they are gone: a bullet can outlive its shooter.
var source: Node3D:
	get:
		return source if is_instance_valid(source) else null


static func create(damage_amount: float, kind: StringName, at: Vector3, push: Vector3, from: Variant, stagger_time: float = 0.0) -> HitInfo:
	var hit := HitInfo.new()
	hit.damage = damage_amount
	hit.category = kind
	hit.position = at
	hit.impulse = push
	hit.normal = -push.normalized() if push.length_squared() > 0.001 else Vector3.UP
	hit.source = from if is_instance_valid(from) else null
	hit.stagger = stagger_time
	return hit


## The same hit with its damage multiplied.
func scaled(factor: float) -> HitInfo:
	var hit := HitInfo.create(damage * factor, category, position, impulse, source, stagger)
	hit.normal = normal
	return hit


## Delivers a hit to any body that accepts one. Returns true if it took effect.
static func deliver(target: Object, hit: HitInfo) -> bool:
	if is_instance_valid(target) and target.has_method(&"receive_hit"):
		var took_effect: bool = target.call(&"receive_hit", hit)
		if took_effect and is_instance_valid(hit.source) and hit.source is Player:
			(hit.source as Player).hit_landed.emit(hit)
			Impact.dealt(target, hit)
		return took_effect
	return false
