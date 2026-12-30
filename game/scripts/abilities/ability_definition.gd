class_name AbilityDefinition
extends Resource
## Data for one ability: what the UI shows and the numbers that tune it.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var input_action: StringName

@export_group("Cost")
@export var cooldown: float = 0.3
@export var stamina_cost: float = 0.0
## Stamina per second while held or active.
@export var stamina_drain: float = 0.0

@export_group("Timing")
@export var startup: float = 0.1
@export var active: float = 0.0
@export var recovery: float = 0.2
## Movement speed multiplier while in use.
@export var movement_factor: float = 1.0

@export_group("Effect")
@export var range: float = 30.0
@export var radius: float = 0.3
@export var damage: float = 10.0
@export var force: float = 5.0
@export var stagger: float = 0.0
@export var duration: float = 0.0
@export var speed: float = 0.0
