class_name GateCourse
extends Node3D
## A run through gates in order, such as buoys on the open sea. Children that are
## MissionZones are the gates. SIGNAL mission target.

signal completed

@export var enabled: bool = false

var _gates: Array[MissionZone] = []
var _next: int = 0


func _ready() -> void:
	for child in get_children():
		if child is MissionZone:
			var gate := child as MissionZone
			gate.entered.connect(_on_entered.bind(_gates.size()))
			_gates.append(gate)
	_refresh()


func enable() -> void:
	enabled = true
	_refresh()


func get_marker() -> Node3D:
	return _gates[mini(_next, _gates.size() - 1)]


func restore_completed() -> void:
	_next = _gates.size()
	_refresh()


func _on_entered(index: int) -> void:
	if not enabled or index != _next:
		return
	_next += 1
	Audio.play(&"checkpoint")
	Fx.spawn(&"unlock_burst", _gates[index].global_position)
	_refresh()
	if _next >= _gates.size():
		completed.emit()


## A gate may have a child called Active that shows it is the next one.
func _refresh() -> void:
	for i in _gates.size():
		var glow := _gates[i].get_node_or_null("Active") as Node3D
		if glow:
			glow.visible = enabled and i == _next
