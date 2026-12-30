class_name EffectShape
extends MeshInstance3D
## A mesh inside a [OneShotEffect]. Its shader animates on the "age" value (0-1).

@export var life: float = 0.6
@export var delay: float = 0.0
## For ribbons of the water_arc shader, which run from one end to the other.
@export var is_ribbon: bool = false

## Off when the surroundings do not suit this part.
var wanted: bool = true


func show_age(seconds: float) -> void:
	var age := (seconds - delay) / life
	visible = wanted and age >= 0.0 and age < 1.0
	if visible:
		if is_ribbon:
			set_instance_shader_parameter(&"head", age * 1.7)
			set_instance_shader_parameter(&"fade", 1.0 - smoothstep(0.75, 1.0, age))
		else:
			set_instance_shader_parameter(&"age", age)
