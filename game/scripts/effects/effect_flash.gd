class_name EffectFlash
extends OmniLight3D
## A short burst of light inside a [OneShotEffect].

@export var peak: float = 4.0
@export var life: float = 0.25
@export var delay: float = 0.0

## Off when the surroundings do not suit this part.
var wanted: bool = true


func show_age(seconds: float) -> void:
	var age := (seconds - delay) / life
	visible = wanted and age >= 0.0 and age < 1.0
	if visible:
		light_energy = peak * (1.0 - age) * (1.0 - age)
