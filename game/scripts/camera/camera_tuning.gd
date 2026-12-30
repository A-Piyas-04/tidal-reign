class_name CameraTuning
extends Resource

@export_group("Framing")
@export var distance: float = 5.0
@export var focus_height: float = 1.5
@export var underwater_focus_height: float = 1.0
@export_range(-89.0, 0.0) var minimum_pitch: float = -70.0
@export_range(0.0, 89.0) var maximum_pitch: float = 60.0
@export var starting_pitch: float = -14.0

@export_group("Context")
@export var field_of_view: float = 68.0
## Extra distance and field of view at full surfing or fast swimming speed.
@export var speed_distance: float = 1.6
@export var speed_field_of_view: float = 7.0
@export var full_speed: float = 15.0
## Extra distance and field of view while a super jump gathers and carries the player.
@export var leap_distance: float = 3.4
@export var leap_field_of_view: float = 9.0
@export var aim_distance: float = 2.5
@export var aim_field_of_view: float = 52.0
## Sideways offset while aiming, so the body does not cover the target.
@export var aim_shoulder: float = 0.62
@export_range(0.1, 1.0) var aim_sensitivity: float = 0.6
@export var context_response: float = 9.0

@export_group("Shake")
@export var shake_degrees: float = 2.2
@export var shake_decay: float = 1.7
@export var shake_frequency: float = 22.0

## The slow sway after an enormous blow: degrees, seconds to settle, and how far the view opens.
@export var quake_degrees: float = 2.4
@export var quake_seconds: float = 1.3
@export var quake_field_of_view: float = 5.0

@export_group("Follow")
## Higher values follow more tightly.
@export var horizontal_response: float = 14.0
@export var vertical_response: float = 9.0

@export_group("Look")
## Degrees per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.12
## Degrees per second at full stick.
@export var stick_sensitivity: float = 170.0

@export_group("Collision")
@export var collision_radius: float = 0.25
@export_flags_3d_physics var collision_mask: int = 0b10000001
## How fast the camera moves back out after an obstacle.
@export var recover_response: float = 6.0
## Nearer than y metres to the body the camera begins to see through it, and
## nearer than x it is gone.
@export var body_fade: Vector2 = Vector2(0.95, 1.5)
## Kept between the camera and the water surface, so it never slices the lens.
@export var water_margin: float = 0.45
@export var water_response: float = 12.0
