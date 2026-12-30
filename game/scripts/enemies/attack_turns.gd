class_name AttackTurns
extends RefCounted
## Limits how many enemies may attack at once, so a group stays readable.

const LIMIT := 2

static var _holders: Array[int] = []


static func request(enemy: Enemy) -> bool:
	_holders = _holders.filter(func(id: int) -> bool: return is_instance_id_valid(id))
	var id := enemy.get_instance_id()
	if _holders.has(id):
		return true
	if _holders.size() >= LIMIT:
		return false
	_holders.append(id)
	return true


static func release(enemy: Enemy) -> void:
	_holders.erase(enemy.get_instance_id())
