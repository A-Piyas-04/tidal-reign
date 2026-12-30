class_name FoeBars
extends Control
## Small health bars above ordinary enemies. One appears once its enemy joins the
## fight or is hurt, and goes when the enemy is far away, hidden or dead. The final
## boss has its own bar.

const SIZE := Vector2(92.0, 9.0)
const REACH := 32.0
## Seconds a bar stays when the enemy has gone back to being calm.
const LINGER := 4.0


class Entry:
	var enemy: Enemy
	var bar: WaveBar
	var frame: Panel
	var linger: float = 0.0
	var seen: bool = true
	var look_wait: float = 0.0


## By instance id, since an enemy can be gone before its bar is.
var _entries: Dictionary[int, Entry] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The bar of an enemy, or null while it has none to show.
func bar_of(enemy: Enemy) -> WaveBar:
	var entry: Entry = _entries.get(enemy.get_instance_id())
	return entry.bar if entry and entry.frame.modulate.a > 0.05 else null


func _process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node is Enemy and not _entries.has(node.get_instance_id()):
			_add(node)
	for id: int in _entries.keys():
		var entry := _entries[id]
		if not is_instance_valid(entry.enemy) or entry.enemy.is_queued_for_deletion():
			entry.frame.queue_free()
			_entries.erase(id)
		else:
			_show(entry.enemy, entry, delta)


func _add(enemy: Enemy) -> void:
	var entry := Entry.new()
	entry.enemy = enemy
	entry.frame = Panel.new()
	entry.frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := StyleBoxFlat.new()
	paint.bg_color = Color(0.02, 0.04, 0.07, 0.72)
	paint.set_corner_radius_all(4)
	entry.frame.add_theme_stylebox_override(&"panel", paint)
	entry.frame.size = SIZE + Vector2(6, 6)
	entry.frame.modulate.a = 0.0
	entry.bar = WaveBar.new()
	entry.bar.deep = Color(0.5, 0.05, 0.04)
	entry.bar.bright = Color(1.0, 0.36, 0.22)
	entry.bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.bar.position = Vector2(3, 3)
	entry.bar.size = SIZE
	entry.frame.add_child(entry.bar)
	add_child(entry.frame)
	entry.bar.snap(enemy.health.fraction())
	enemy.health.changed.connect(func(current: float, maximum: float) -> void:
		entry.bar.value = current / maximum
		entry.bar.pulse()
		entry.linger = LINGER)
	_entries[enemy.get_instance_id()] = entry


func _show(enemy: Enemy, entry: Entry, delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	entry.linger -= delta
	if enemy.is_alive() and enemy.state != Enemy.State.IDLE:
		entry.linger = maxf(entry.linger, 0.5)
	var place := enemy.get_global_transform_interpolated().origin + Vector3.UP * enemy.bar_height
	var distance := camera.global_position.distance_to(place)
	entry.look_wait -= delta
	if entry.look_wait <= 0.0:
		entry.look_wait = 0.2
		entry.seen = _is_open(camera.global_position, place)
	var wanted := entry.linger > 0.0 and distance < REACH and entry.seen and not camera.is_position_behind(place)
	if not enemy.is_alive():
		# Long enough to see the last of it drain away.
		wanted = wanted and entry.linger > LINGER - 0.7
	entry.frame.modulate.a = move_toward(entry.frame.modulate.a, 1.0 if wanted else 0.0, delta * 5.0)
	entry.frame.visible = entry.frame.modulate.a > 0.0 and not camera.is_position_behind(place)
	if entry.frame.visible:
		var grow := clampf(remap(distance, 6.0, REACH, 1.0, 0.6), 0.6, 1.0)
		entry.frame.scale = Vector2.ONE * grow
		entry.frame.position = camera.unproject_position(place) - entry.frame.size * grow * Vector2(0.5, 1.0)


func _is_open(from: Vector3, to: Vector3) -> bool:
	return Game.get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()
