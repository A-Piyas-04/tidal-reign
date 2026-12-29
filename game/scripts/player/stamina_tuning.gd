class_name StaminaTuning
extends Resource

@export var maximum: float = 100.0
## Points regained per second.
@export var regeneration_rate: float = 28.0
## Seconds without spending before regeneration starts.
@export var regeneration_delay: float = 0.8
## Points needed to begin a new sprint.
@export var minimum_to_start: float = 12.0
## After running completely dry, points needed before stamina can be spent again.
@export var exhausted_recovery: float = 30.0
