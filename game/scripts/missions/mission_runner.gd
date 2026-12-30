class_name MissionRunner
extends Node
## Runs a level's steps in order. Restarting from a checkpoint skips every
## earlier step but still applies the unlocks and end calls they made.

signal step_started(step: MissionStep)
signal step_completed(step: MissionStep)
signal mission_completed

@export var level: Node3D
@export var plan: MissionPlan

var steps: Array[MissionStep] = []
var current: MissionStep

var _index: int = -1
var _remaining: Array[Node] = []
var _time_left: float = 0.0
var _lines_left: Dictionary[StringName, bool] = {}


func _ready() -> void:
	set_physics_process(false)
	Audio.line_finished.connect(func(id: StringName) -> void: _lines_left.erase(id))


func begin(checkpoint_id: StringName) -> void:
	steps = plan.steps
	var start := 0
	if checkpoint_id != &"":
		for i in steps.size():
			if steps[i].checkpoint == checkpoint_id:
				start = i
	for i in start:
		_apply_silently(steps[i])
	_start(start)


func _start(index: int) -> void:
	_index = index
	if index >= steps.size():
		current = null
		set_physics_process(false)
		Game.set_objective("")
		mission_completed.emit()
		return
	current = steps[index]
	_remaining.clear()
	for path in current.targets:
		var node := level.get_node_or_null(path)
		if node == null:
			push_error("Mission step '%s': no node at %s" % [current.id, path])
			continue
		_remaining.append(node)
	for ability in current.unlocks:
		Game.unlock(ability)
	if current.checkpoint != &"":
		Game.reach_checkpoint(current.checkpoint)
	if current.music != &"":
		Audio.music(current.music)
	if current.ambience != &"":
		Audio.ambience(current.ambience)
	if current.objective != "":
		Game.set_objective(current.objective)
	_say(current.start_lines)
	if current.hint != "":
		Game.show_hint(current.hint, current.hint_seconds)
	_call_all(current.start_calls)
	_time_left = current.seconds
	_connect_targets()
	_update_marker()
	set_physics_process(true)
	step_started.emit(current)


func _connect_targets() -> void:
	for node in _remaining.duplicate():
		match current.kind:
			MissionStep.Kind.REACH:
				(node as MissionZone).entered.connect(_on_target_done.bind(node), CONNECT_ONE_SHOT)
			MissionStep.Kind.INTERACT:
				(node as Interactable).enabled = true
				(node as Interactable).interacted.connect(_on_target_done.bind(node).unbind(1), CONNECT_ONE_SHOT)
			MissionStep.Kind.DEFEAT:
				(node as Encounter).cleared.connect(_on_target_done.bind(node), CONNECT_ONE_SHOT)
				(node as Encounter).begin()
			MissionStep.Kind.SIGNAL:
				node.connect(&"completed", _on_target_done.bind(node), CONNECT_ONE_SHOT)
	for node in _remaining.duplicate():
		if node is MissionZone and current.kind == MissionStep.Kind.REACH and (node as MissionZone).is_occupied():
			_on_target_done(node)


func _on_target_done(node: Node) -> void:
	_remaining.erase(node)
	_update_marker()


func _physics_process(delta: float) -> void:
	_time_left -= delta
	var done := false
	match current.kind:
		MissionStep.Kind.WAIT:
			done = _time_left <= 0.0
		MissionStep.Kind.TALK:
			done = _lines_left.is_empty()
		_:
			done = _remaining.is_empty()
			_update_marker()
	if done:
		_complete()


func _complete() -> void:
	var step := current
	_say(step.end_lines)
	_call_all(step.end_calls)
	step_completed.emit(step)
	if step.next_level != &"":
		set_physics_process(false)
		_leave(step.next_level)
		return
	_start(_index + 1)


func _leave(next: StringName) -> void:
	Game.player.input.enabled = false
	var ui := level.get_node_or_null("GameUi") as GameUi
	if ui:
		await ui.fade_out(1.2).finished
	Game.checkpoint_id = &""
	Game.go_to_level(next)


func _apply_silently(step: MissionStep) -> void:
	for ability in step.unlocks:
		Game.unlock(ability)
	_call_all(step.end_calls)
	for path in step.targets:
		var node := level.get_node_or_null(path)
		if node is Interactable:
			(node as Interactable).enabled = false
		if node and node.has_method(&"restore_completed"):
			node.call(&"restore_completed")


func _say(lines: Array[StringName]) -> void:
	for line in lines:
		_lines_left[line] = true
		Audio.say(line)


func _call_all(calls: Array[String]) -> void:
	for entry in calls:
		var parts := entry.split(":")
		var node := level.get_node_or_null(parts[0])
		if node and node.has_method(parts[1]):
			node.call(parts[1])
		else:
			push_error("Mission call '%s' has no target" % entry)


## Points at the nearest thing still to do.
func _update_marker() -> void:
	if not current.show_marker:
		Game.objective_target = null
		return
	if not current.marker.is_empty():
		Game.objective_target = level.get_node_or_null(current.marker)
		return
	var best: Node3D = null
	for node in _remaining:
		var place := node as Node3D
		if place and place.has_method(&"get_marker"):
			place = place.call(&"get_marker")
		if place and (best == null or _distance(place) < _distance(best)):
			best = place
	Game.objective_target = best


func _distance(node: Node3D) -> float:
	return node.global_position.distance_to(Game.player.global_position)
