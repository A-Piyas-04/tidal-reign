class_name Beacon
extends Interactable
## A tide beacon. It hums and glows until the player shuts it down.

@export var light: Light3D
## Turned off with the light: beams, glowing meshes.
@export var glow: Node3D
@export var spinner: Node3D
## Its children named Glow and Light go dark with it.
@export var model: Node3D

var _loop: int = 0
var _is_on: bool = true


func _ready() -> void:
	super()
	_loop = Audio.start_loop(&"beacon_loop", self)
	interacted.connect(func(_player: Player) -> void: _shut_down())


func _process(delta: float) -> void:
	if spinner and _is_on:
		spinner.rotate_y(delta * 1.8)


func restore_completed() -> void:
	_set_off()


func _shut_down() -> void:
	Audio.play(&"beacon_shutdown", global_position)
	Fx.spawn(&"drone_sparks", global_position + Vector3.UP * 1.4)
	Fx.shake(0.4)
	_set_off()


func _set_off() -> void:
	_is_on = false
	Audio.stop_loop(_loop, 1.2)
	if light:
		create_tween().tween_property(light, "light_energy", 0.0, 0.8)
	if glow:
		glow.hide()
	for part: String in ["Glow", "Light"]:
		var lit := model.get_node_or_null(part) as Node3D if model else null
		if lit:
			lit.hide()


func _exit_tree() -> void:
	Audio.stop_loop(_loop)
