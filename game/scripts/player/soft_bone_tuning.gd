class_name SoftBoneTuning
extends Resource
## How one group of soft-body bones follows the body.

## Names of the bones. Bones the model does not have are ignored.
@export var bones: PackedStringArray = []
## Swings per second. Higher is firmer.
@export_range(1.0, 12.0) var frequency: float = 4.0
## 0 swings on for ever, 1 settles without swinging back.
@export_range(0.05, 1.5) var damping: float = 0.4
## Share of the body's own acceleration that is felt.
@export_range(0.0, 1.0) var inertia: float = 0.5
## Furthest travel in metres: sideways, in and out, up and down. It is
## approached softly and never passed.
@export var limit: Vector3 = Vector3(0.006, 0.004, 0.010)
## Shift in metres when the body hangs upside down.
@export_range(0.0, 0.03) var sag: float = 0.004
