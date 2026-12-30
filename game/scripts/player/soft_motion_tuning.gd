class_name SoftMotionTuning
extends Resource
## Secondary motion of a character: soft tissue, loose strands and breathing.
## Edit res://resources/characters/soft_motion.tres to change how it feels.

## Overall strength. 0 switches soft tissue off.
@export_range(0.0, 1.5) var amount: float = 1.0
@export var soft_bones: Array[SoftBoneTuning] = []

@export_group("Water")
## Water carries weight and slows every swing.
@export_range(0.0, 1.0) var water_weight: float = 0.15
@export_range(1.0, 5.0) var water_damping: float = 2.2

@export_group("Loose strands")
## First parts of the names of strand chains; "_01_l" and so on follow.
@export var strand_prefix: String = "strand"
## The bone that carries them.
@export var strand_anchor: StringName = &"head"
## Pairs of bones, "from:to", and the radius around them that keeps strands out. Empty means the
## neck and the shoulders.
@export var strand_blockers: Dictionary[String, float] = {}
@export var strand_sides: PackedStringArray = ["l", "r"]
@export_range(1, 6) var strand_joints: int = 3
## Pull back to the combed shape, at the root and at the tip.
@export var strand_stiffness: Vector2 = Vector2(260.0, 45.0)
@export_range(0.0, 20.0) var strand_damping: float = 5.0
## How strongly rushing air (or water) carries strands backwards.
@export_range(0.0, 10.0) var strand_drag: float = 1.6
## Furthest swing away from the combed shape, in degrees.
@export_range(5.0, 120.0) var strand_swing: float = 55.0
## Sharpest bend from one joint to the next, in degrees, so that cloth curves instead of folding.
@export_range(5.0, 180.0) var strand_bend: float = 180.0
@export_range(0.0, 0.15) var neck_radius: float = 0.058
@export_range(0.0, 0.15) var shoulder_radius: float = 0.052

@export_group("Breathing")
@export_range(0.0, 1.5) var breath_depth: float = 0.55
## Breaths per second at rest and after a sprint.
@export var breath_rate: Vector2 = Vector2(0.24, 0.62)
