class_name EnemyTuning
extends Resource
## Numbers for one enemy type.

@export var health: float = 50.0
## Damage multiplier for each hit category.
@export var resistances: Dictionary[StringName, float] = {}
## 0 is thrown around freely, 1 cannot be moved.
@export_range(0.0, 1.0) var weight: float = 0.2
## Multiplies stagger time. 0 cannot be interrupted.
@export_range(0.0, 2.0) var stagger_factor: float = 1.0
@export var can_be_grasped: bool = true
## Uses armoured impact sounds.
@export var armored: bool = false

@export_group("Movement")
@export var move_speed: float = 4.0
@export var chase_speed: float = 6.0
@export var acceleration: float = 14.0
@export var turn_speed: float = 5.0
@export var preferred_range: Vector2 = Vector2(7.0, 12.0)

@export_group("Senses")
@export var sight_range: float = 32.0
@export var sight_cone: float = 75.0
@export var hearing_range: float = 7.0
## Seconds without seeing the player before giving up.
@export var memory: float = 6.0

@export_group("Attack")
@export var damage: float = 12.0
@export var attack_range: float = 20.0
## Warning time before every attack.
@export var telegraph: float = 0.75
@export var recovery: float = 1.0
@export var attack_interval: Vector2 = Vector2(1.6, 3.0)
@export var projectile_speed: float = 34.0
@export var attack_stagger: float = 0.25
