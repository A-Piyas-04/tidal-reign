@tool
class_name UnderwaterLook
extends Resource
## How a stretch of water looks from inside. Assign one to
## [member WaterRegion.underwater_look] or to an [UnderwaterZone].
## Presets are in res://resources/environments/underwater/.

@export_group("Colour")
## Water seen looking up, level and down. Distance fades towards these.
@export var above_color: Color = Color(0.16, 0.7, 0.8)
@export var level_color: Color = Color(0.02, 0.4, 0.55)
@export var below_color: Color = Color(0.01, 0.2, 0.34)
@export var ambient_color: Color = Color(0.5, 0.82, 0.9)
@export var ambient_energy: float = 1.0
## Share of the view lost to the water per metre.
@export_range(0.0, 0.2, 0.001) var fog_density: float = 0.022
## Light lost per metre of depth, for red, green and blue.
@export var depth_absorption: Vector3 = Vector3(0.075, 0.018, 0.01)
@export var exposure: float = 1.0

@export_group("Light")
@export_range(0.0, 3.0) var caustic_strength: float = 0.8
## Caustics and shafts fade out this far below the surface.
@export var light_reach: float = 26.0
@export_range(0.0, 3.0) var shaft_strength: float = 1.0
@export var shaft_color: Color = Color(0.45, 0.9, 1.0)

@export_group("Particles")
@export_range(0.0, 1.0) var particle_amount: float = 0.6
@export var particle_color: Color = Color(0.75, 0.95, 1.0)
@export var glow: float = 0.5
