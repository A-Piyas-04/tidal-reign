class_name BladeSwing
extends Resource
## One hit in the Tidal Blade chain.

@export var animation: StringName = &"blade_1"
@export var damage: float = 18.0
@export var startup: float = 0.12
@export var active: float = 0.12
@export var recovery: float = 0.22
@export var reach: float = 2.4
@export_range(10.0, 360.0) var arc: float = 130.0
## Longest step towards the target as the swing begins, in metres.
@export var lunge: float = 1.7
@export var force: float = 5.0
@export var stagger: float = 0.3
@export var hit_stop: float = 0.03
