class_name MovementTuning
extends Resource
## Every movement number in one place. Speeds are m/s, accelerations m/s².
## Depths are measured from the water surface down to the feet.

@export_group("Ground")
@export var ground_speed: float = 5.5
@export var ground_sprint_speed: float = 9.0
@export var ground_acceleration: float = 38.0
@export var ground_deceleration: float = 48.0
@export var ground_turn_speed: float = 13.0
## Stamina per second. The design keeps land movement free.
@export var ground_sprint_cost: float = 0.0
## Speed multiplier when wading as deep as possible.
@export_range(0.1, 1.0) var wade_speed_factor: float = 0.5
@export var floor_snap: float = 0.35

@export_group("Air")
@export var gravity: float = 22.0
@export var fall_gravity_multiplier: float = 1.3
@export var maximum_fall_speed: float = 40.0
@export var jump_velocity: float = 8.5
@export var air_acceleration: float = 14.0
@export var air_drag: float = 2.0
@export var air_turn_speed: float = 6.0
## Seconds after walking off an edge in which a jump still works.
@export var coyote_time: float = 0.1

@export_group("Water Transitions")
## Wading deeper than this starts swimming.
@export var swim_start_depth: float = 1.5
## Standing in water shallower than this ends swimming. The gap to
## swim_start_depth must exceed the full wave height or the state flickers.
@export var swim_stop_depth: float = 1.1
## Rising above this depth reaches the surface.
@export var surfacing_depth: float = 1.6
## Falling in faster than this carries the player underwater.
@export var plunge_speed: float = 14.0
## Rising faster than this leaps out of the water.
@export var breach_speed: float = 6.0
## Vertical speed multiplier for that leap.
@export var breach_boost: float = 1.3
## Free depth needed below the feet to dive.
@export var dive_clearance: float = 1.0
@export var dive_speed: float = 4.5

@export_group("Surface Swimming")
@export var float_depth: float = 1.4
@export var surface_speed: float = 4.0
@export var surface_sprint_speed: float = 7.0
@export var surface_response: float = 4.0
@export var surface_turn_speed: float = 7.0
@export var surface_sprint_cost: float = 14.0
@export var buoyancy_stiffness: float = 40.0
@export var buoyancy_damping: float = 12.0
@export var surface_jump_velocity: float = 9.8

@export_group("Underwater Swimming")
@export var underwater_speed: float = 5.0
@export var underwater_sprint_speed: float = 11.5
## Higher values change direction and speed faster.
@export var underwater_response: float = 4.0
## Higher values stop sooner when there is no input.
@export var underwater_drag: float = 2.5
@export var underwater_turn_speed: float = 9.0
@export var underwater_sprint_cost: float = 20.0
