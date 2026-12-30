class_name Encounter
extends Node3D
## A fight in waves. Children named Wave1, Wave2... hold EnemySpawn markers. The
## next wave starts when few enough of the current one are left.

signal started
signal wave_started(number: int)
signal cleared

## Start the next wave when this many enemies remain.
@export var overlap: int = 0
@export var combat_music: StringName = &"mus_combat"
## Restored when the fight ends. Empty leaves the music alone.
@export var after_music: StringName = &""
## Barrier nodes switched on during the fight and off afterwards.
@export var barriers: Array[Node3D] = []

var is_running: bool = false

var _waves: Array[Node] = []
var _wave: int = -1
var _alive: Array[Node3D] = []
var _reminder: float = 0.0


func _ready() -> void:
	_waves = get_children().filter(func(child: Node) -> bool: return child.name.begins_with("Wave"))
	_set_barriers(false)


func begin() -> void:
	if is_running:
		return
	is_running = true
	_wave = -1
	_set_barriers(true)
	if combat_music != &"":
		Audio.music(combat_music, 0.8)
	started.emit()
	_next_wave()


func restore_completed() -> void:
	is_running = false


## Ends the fight at once: whatever still lives breaks down.
func shut_down() -> void:
	_wave = _waves.size()
	for enemy in _alive.duplicate():
		if is_instance_valid(enemy):
			(enemy as Enemy).health.apply(HitInfo.create(9999.0, &"burst", enemy.global_position, Vector3.ZERO, Game.player))
	is_running = false


## Nobody forgets about a fight that is still on.
func _physics_process(delta: float) -> void:
	if not is_running:
		return
	_reminder += delta
	if _reminder < 5.0:
		return
	_reminder = 0.0
	for enemy in _alive:
		if is_instance_valid(enemy) and enemy is Enemy and (enemy as Enemy).state == Enemy.State.IDLE:
			(enemy as Enemy).alert()


## Where the objective marker should point: the nearest living enemy.
func get_marker() -> Node3D:
	var best: Node3D = self
	var best_distance := INF
	for enemy in _alive:
		if not is_instance_valid(enemy) or not is_instance_valid(Game.player):
			continue
		var distance := enemy.global_position.distance_to(Game.player.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _next_wave() -> void:
	_wave += 1
	if _wave >= _waves.size():
		if _alive.is_empty():
			_finish()
		return
	wave_started.emit(_wave + 1)
	for spawn in _waves[_wave].get_children():
		if spawn is EnemySpawn:
			var enemy := (spawn as EnemySpawn).spawn()
			if enemy:
				_alive.append(enemy)
				enemy.connect(&"defeated", _on_defeated.bind(enemy), CONNECT_ONE_SHOT)
	if _alive.is_empty():
		_next_wave()


func _on_defeated(enemy: Node3D) -> void:
	_alive.erase(enemy)
	var more := _wave + 1 < _waves.size()
	if _alive.size() <= (overlap if more else 0):
		_next_wave()


func _finish() -> void:
	is_running = false
	_set_barriers(false)
	if after_music != &"":
		Audio.music(after_music, 3.0)
	cleared.emit()


func _set_barriers(on: bool) -> void:
	for barrier in barriers:
		barrier.visible = on
		barrier.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
