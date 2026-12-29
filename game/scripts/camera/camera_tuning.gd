class_name CameraTuning
extends Resource

@export_group("Framing")
@export var distance: float = 5.0
@export var focus_height: float = 1.5
@export var underwater_focus_height: float = 1.0
@export_range(-89.0, 0.0) var minimum_pitch: float = -70.0
@export_range(0.0, 89.0) var maximum_pitch: float = 60.0
@export var starting_pitch: float = -14.0

@export_group("Follow")
## Higher values follow more tightly.
@export var horizontal_response: float = 14.0
@export var vertical_response: float = 9.0

@export_group("Look")
## Degrees per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.12
## Degrees per second at full stick.
@export var stick_sensitivity: float = 170.0
@export var invert_y: bool = false

@export_group("Collision")
@export var collision_radius: float = 0.25
@export_flags_3d_physics var collision_mask: int = 1
## How fast the camera moves back out after an obstacle.
@export var recover_response: float = 6.0
## Kept between the camera and the water surface, so it never slices the lens.
@export var water_margin: float = 0.45
@export var water_response: float = 12.0
