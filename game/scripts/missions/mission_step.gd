class_name MissionStep
extends Resource
## One objective. The runner completes it when its condition is met, then moves on.

enum Kind {
	## Enter the zone node named by target.
	REACH,
	## Use the Interactable nodes named by targets.
	INTERACT,
	## Clear the Encounter named by target.
	DEFEAT,
	## Every node in targets emits "completed".
	SIGNAL,
	## Wait for seconds.
	WAIT,
	## The current dialogue has finished.
	TALK,
}

@export var id: StringName
@export var kind: Kind = Kind.REACH
## Shown on the HUD. Empty keeps the previous objective.
@export var objective: String = ""
## Scene paths relative to the level root. All are needed, in any order.
@export var targets: Array[NodePath] = []
@export var seconds: float = 0.0
## Overrides where the objective marker points.
@export var marker: NodePath
@export var show_marker: bool = true

@export_group("On start")
@export var start_lines: Array[StringName] = []
@export var hint: String = ""
@export var hint_seconds: float = 7.0
@export var unlocks: Array[StringName] = []
@export var checkpoint: StringName = &""
@export var music: StringName = &""
@export var ambience: StringName = &""
## Methods called on nodes: "path:method".
@export var start_calls: Array[String] = []

@export_group("On completion")
@export var end_lines: Array[StringName] = []
@export var end_calls: Array[String] = []
## Leaves the level when this step completes.
@export var next_level: StringName = &""
