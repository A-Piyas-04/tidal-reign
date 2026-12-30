class_name EnemySpawn
extends Marker3D
## Where one enemy appears. Its -Z is the way the enemy first faces.

@export var enemy: PackedScene
@export var delay: float = 0.0
## Points an enemy walks or swims between before it notices the player.
@export var patrol: Array[NodePath] = []
## Appear already hunting the player.
@export var alerted: bool = true


func spawn() -> Node3D:
	if enemy == null:
		return null
	var created := enemy.instantiate() as Enemy
	created.patrol_points.assign(patrol.map(func(path: NodePath) -> Vector3: return (get_node(path) as Node3D).global_position))
	created.starts_alerted = alerted
	created.wake_delay = delay
	add_child(created)
	created.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), global_position)
	created.reset_physics_interpolation()
	return created
