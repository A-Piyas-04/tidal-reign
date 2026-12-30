class_name BossEncounter
extends Encounter
## A boss fight as a DEFEAT mission target.

@export var boss: Boss


func begin() -> void:
	if is_running:
		return
	is_running = true
	_set_barriers(true)
	if not boss.freed.is_connected(_finish):
		boss.freed.connect(_finish, CONNECT_ONE_SHOT)
	boss.begin()
	started.emit()


func get_marker() -> Node3D:
	return boss
