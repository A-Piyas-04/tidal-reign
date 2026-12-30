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
## Edges up to this high are walked over as if they were not there.
@export var step_height: float = 0.36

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
## Holding dive over water pulls the player down this much harder.
@export var dive_gravity_multiplier: float = 2.0
## Falling faster than this over water turns into a dive by itself.
@export var high_dive_speed: float = 12.0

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
## How deep the feet stay while a vortex carries the player.
@export var vortex_float_depth: float = 0.45
@export var surface_speed: float = 4.0
@export var surface_response: float = 4.0
@export var surface_turn_speed: float = 7.0
@export var buoyancy_stiffness: float = 40.0
@export var buoyancy_damping: float = 12.0
@export var surface_jump_velocity: float = 9.8
## Ledges up to this far above the feet are climbed by swimming against them.
@export var climb_out_height: float = 3.0
@export var climb_out_delay: float = 0.18

@export_group("Surfing")
@export var surf_speed: float = 15.0
@export var surf_acceleration: float = 11.0
## Speed lost per second when coasting without sprint.
@export var surf_coast_drag: float = 5.0
## Below this speed the water stops holding the player up.
@export var surf_minimum_speed: float = 6.0
## Radians per second that the path can bend.
@export var surf_steering: float = 2.6
## Speed gained down a wave and lost up it, in m/s for a slope of 1.
@export var surf_slope_speed: float = 24.0
## Running into water deeper than this starts surfing.
@export var surf_start_depth: float = 0.4
@export var launch_velocity: float = 12.5
## Leap when the jump is timed on a wave crest.
@export var crest_launch_velocity: float = 16.0
## Climbing a wave this fast, in m/s, makes its crest worth jumping.
@export var crest_climb: float = 1.4
## Upward speed off a crest, as a share of the climb before it.
@export var crest_throw: float = 1.7
## Shortest time between two such throws.
@export var crest_wait: float = 2.0
## Sideways speed of a dodge while surfing.
@export var surf_cut_speed: float = 15.0

@export_group("Dash")
## Average over the dash: it starts faster and flows into the speed that follows.
@export var ground_dash_speed: float = 9.5
@export var ground_dash_time: float = 0.44
## Upward speed of a dodge that starts in the air, or on the water surface.
@export var air_dash_hop: float = 2.5
@export var surface_dash_hop: float = 7.0
@export var air_dash_gravity: float = 0.45
@export var underwater_dash_speed: float = 20.0
@export var underwater_dash_time: float = 0.28
## Underwater dodges to the side and back are this much slower.
@export var side_dash_factor: float = 0.75
@export var dash_cost: float = 16.0
@export var dash_cooldown: float = 0.55
## Seconds at the start of a dash in which hits miss.
@export var dash_evade_time: float = 0.28
## The dodge keeps facing an enemy this close.
@export var dash_notice_range: float = 14.0
## With no direction held, it goes away from an enemy this close.
@export var dash_retreat_range: float = 7.0

@export_group("Underwater Swimming")
@export var underwater_speed: float = 5.0
@export var underwater_sprint_speed: float = 11.5
## Higher values change direction and speed faster.
@export var underwater_response: float = 4.0
## Higher values stop sooner when there is no input.
@export var underwater_drag: float = 2.5
@export var underwater_turn_speed: float = 9.0
@export var underwater_sprint_cost: float = 20.0

@export_group("Super Jump")
## Feet at least this deep: too deep to surf from.
@export var super_jump_depth: float = 3.0
## Seconds sprint must be held, without a direction, to gather the water.
@export var super_jump_charge: float = 0.8
@export var super_jump_cost: float = 35.0
## Speed up through the water, and on leaving it.
@export var super_jump_rise: float = 30.0
@export var super_jump_velocity: float = 27.0
## Highest clear space above the surface the jump needs.
@export var super_jump_clearance: float = 22.0
## Sideways speed that steering can reach during the flight.
@export var super_jump_drift: float = 11.0
## Seconds before a press on sprint counts as charging.
@export var super_jump_delay: float = 0.12
## How hard letting go of the direction brakes on the way down, in m/s per second.
@export var super_jump_brake: float = 16.0
## Speed over the ground of a leap that began in a direction. With the climb and the
## fall this makes the curve that carries the player onto a ship or a shore.
@export var super_jump_run: float = 11.5
## Share of the charge needed when the player already swims fast.
@export_range(0.1, 1.0) var super_jump_run_charge: float = 0.55
