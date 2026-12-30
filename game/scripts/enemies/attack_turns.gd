class_name AttackTurns
extends RefCounted
## Limits how many enemies may attack at once, so a group stays readable.

## Turns to hand out on Easy, Normal and Hard.
const LIMITS: Array[int] = [1, 2, 3]

static var _holders: Array[int] = []


static func request(enemy: Enemy) -> bool:
	_forget_the_gone()
	var id := enemy.get_instance_id()
	if _holders.has(id):
		return true
	if _holders.size() >= LIMITS[difficulty()]:
		return false
	_holders.append(id)
	return true


static func release(enemy: Enemy) -> void:
	_holders.erase(enemy.get_instance_id())


## True if [param enemy] would get a turn now.
static func is_free(enemy: Enemy) -> bool:
	_forget_the_gone()
	return _holders.has(enemy.get_instance_id()) or _holders.size() < LIMITS[difficulty()]


## 0 easy, 1 normal, 2 hard.
static func difficulty() -> int:
	return clampi(Settings.get_value(&"difficulty"), 0, 2)


static func _forget_the_gone() -> void:
	_holders = _holders.filter(func(id: int) -> bool: return is_instance_id_valid(id))
