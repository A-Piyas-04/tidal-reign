class_name RazorfinVisual
extends EnemyVisual
## The razorfin's body: tail beat, banking turns, a jaw that gapes before a charge.

@export var material: ShaderMaterial
@export var model: Node3D

var _skin: CreatureSkin
var _jaw: Node3D
var _open: float = 0.0
var _open_goal: float = 0.0
var _bite_left: float = 0.0
var _last_yaw: float = 0.0
var _bank: float = 0.0


func _ready() -> void:
	_skin = CreatureSkin.new(model, material)
	_jaw = model.find_child("Jaw", true, false)


func set_motion(local_velocity: Vector3, delta: float) -> void:
	var yaw := global_rotation.y
	var turn := clampf(angle_difference(_last_yaw, yaw) / maxf(delta, 0.001) / 3.0, -1.0, 1.0)
	_last_yaw = yaw
	var speed := local_velocity.length()
	_skin.animate(4.0 + speed * 1.15, clampf(0.55 + speed * 0.05, 0.55, 1.35), turn, delta)
	_bank = lerpf(_bank, turn * 0.6, 1.0 - exp(-4.0 * delta))
	model.rotation.z = _bank
	_bite_left -= delta
	var goal := 0.75 if _bite_left > 0.25 else _open_goal * 0.55
	_open = lerpf(_open, goal, 1.0 - exp(-14.0 * delta))
	if _jaw:
		_jaw.rotation.x = -_open


func set_telegraph(amount: float) -> void:
	_open_goal = amount
	_skin.set_telegraph(amount)


func play_action(id: StringName) -> void:
	match id:
		&"attack":
			_bite_left = 0.8
		&"hit", &"stagger":
			_skin.flash()
		&"death":
			_skin.flash()
			_skin.die()
			set_telegraph(0.0)
