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
## Upper limit on that leap, reached by dashing upwards.
@export var maximum_breach_speed: float = 16.0
## Free depth needed below the feet to dive.
@export var dive_clearance: float = 1.0
@export var dive_speed: float = 4.5

@export_group("Surface Swimming")
@export var float_depth: float = 1.4
@export var surface_speed: float = 4.0
@export var surface_response: float = 4.0
@export var surface_turn_speed: float = 7.0
@export var buoyancy_stiffness: float = 40.0
@export var buoyancy_damping: float = 12.0
@export var surface_jump_velocity: float = 9.8

@export_group("Surfing")
@export var surf_speed: float = 15.0
@export var surf_acceleration: float = 11.0
## Speed lost per second when coasting without sprint.
@export var surf_coast_drag: float = 5.0
## Below this speed the water stops holding the player up.
@export var surf_minimum_speed: float = 6.0
## Radians per second that the path can bend.
@export var surf_steering: float = 2.6
@export var surf_cost: float = 9.0
## How strongly wave slopes speed up or slow down the player.
@export var surf_slope_pull: float = 0.7
## Running into water deeper than this starts surfing.
@export var surf_start_depth: float = 0.4
@export var launch_velocity: float = 12.5
@export var launch_cost: float = 14.0

@export_group("Dash")
@export var ground_dash_speed: float = 13.0
@export var ground_dash_time: float = 0.24
@export var underwater_dash_speed: float = 20.0
@export var underwater_dash_time: float = 0.28
@export var dash_cost: float = 16.0
@export var dash_cooldown: float = 0.55
## Seconds at the start of a dash in which hits miss.
@export var dash_evade_time: float = 0.2

@export_group("Underwater Swimming")
@export var underwater_speed: float = 5.0
@export var underwater_sprint_speed: float = 11.5
## Higher values change direction and speed faster.
@export var underwater_response: float = 4.0
## Higher values stop sooner when there is no input.
@export var underwater_drag: float = 2.5
@export var underwater_turn_speed: float = 9.0
@export var underwater_sprint_cost: float = 20.0
