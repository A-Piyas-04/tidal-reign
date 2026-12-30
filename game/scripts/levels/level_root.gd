class_name LevelRoot
extends Node3D
## Base for every playable level. Places the player at the right checkpoint,
## starts the mission from there, and catches falls.

@export var level_id: StringName
@export var player: Player
@export var mission: MissionRunner
@export var music: StringName = &"mus_explore"
@export var ambience: StringName = &"amb_beach"
@export var fall_limit: float = -120.0


func _ready() -> void:
	Game.level_id = level_id
	Game.player = player
	player.character = Game.profile(Game.protagonist_id)
	Audio.music(music)
	Audio.ambience(ambience)
	var checkpoint := find_checkpoint(Game.checkpoint_id)
	if checkpoint:
		player.teleport(checkpoint.global_position)
		var yaw := checkpoint.global_rotation.y
		player.facing_yaw = yaw
		var rig := get_node_or_null("CameraRig") as ThirdPersonCamera
		if rig:
			rig.yaw = yaw
			rig.snap_to_target()
	if mission:
		mission.begin.call_deferred(Game.checkpoint_id)


## The named checkpoint, or the level's first one.
func find_checkpoint(id: StringName) -> Checkpoint:
	var first: Checkpoint = null
	for node in get_tree().get_nodes_in_group(&"checkpoint"):
		var checkpoint := node as Checkpoint
		if checkpoint.id == id:
			return checkpoint
		if first == null or checkpoint.order < first.order:
			first = checkpoint
	return first


func _physics_process(_delta: float) -> void:
	if player.global_position.y < fall_limit and not player.health.is_dead:
		var checkpoint := find_checkpoint(Game.checkpoint_id)
		player.teleport(checkpoint.global_position if checkpoint else Vector3.UP * 3.0)
