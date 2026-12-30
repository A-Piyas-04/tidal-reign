class_name EffectShape
extends MeshInstance3D
## A mesh inside a [OneShotEffect]. Its shader animates on the "age" value (0-1).

@export var life: float = 0.6
@export var delay: float = 0.0


func show_age(seconds: float) -> void:
	var age := (seconds - delay) / life
	visible = age >= 0.0 and age < 1.0
	if visible:
		set_instance_shader_parameter(&"age", age)
