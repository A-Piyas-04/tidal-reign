class_name WaterGrasp
extends Ability
## Holds something with a rope of water, then throws it where the player aims.
##
## Anything in the "graspable" group can be held. It needs begin_grasp() -> bool,
## move_grasped(goal, delta) and end_grasp(throw_velocity). A target that only
## reacts once, such as a lever, returns false from begin_grasp after reacting.

@export var hold_distance: float = 4.5
@export var assist_cone: float = 22.0
## A throw bends towards an enemy this close to the aim, in degrees.
@export var throw_assist: float = 9.0
## The body winds up for this long before the throw leaves the hands.
@export var windup: float = 0.28
## Seconds the body takes to follow the hand fully once it is caught.
@export var take_up: float = 0.55

var _target: Node3D
var _tendril: Node3D
var _loop: int = 0
var _throw_left: float = -1.0
var _held_time: float = 0.0


## The pull of the rope on a body: a spring that is damped so that it swings in once
## and settles. Something heavy answers later and overshoots less.
static func pull(velocity: Vector3, offset: Vector3, weight: float, delta: float) -> Vector3:
	var stiffness := lerpf(62.0, 26.0, clampf(weight, 0.0, 1.0))
	var damping := 2.0 * sqrt(stiffness) * 0.86
	# Taut at a distance: the pull does not grow without end.
	var force := offset.limit_length(5.0) * stiffness - velocity * damping
	return (velocity + force * delta).limit_length(19.0)


func denial_reason() -> StringName:
	var reason := super()
	if reason == &"" and _find_target() == null:
		return &"no_target"
	return reason


func _on_start() -> void:
	_target = _find_target()
	_throw_left = -1.0
	_held_time = 0.0
	controller.animate(&"grasp_start")
	Audio.play(&"grasp_cast", player)
	_tendril = EffectLibrary.create(&"water_tendril")
	if _tendril:
		player.get_parent().add_child(_tendril)


func _on_release() -> void:
	if not is_instance_valid(_target):
		end()
		return
	if _target.call(&"begin_grasp"):
		_loop = Audio.start_loop(&"grasp_loop", _target)
	else:
		_update_tendril()
		_target = null


func _on_tick(delta: float) -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		if _has_released and _elapsed > definition.startup + definition.recovery:
			end()
		return
	_update_tendril()
	if not _has_released:
		return
	var goal := player.get_aim_point() + controller.aim_direction() * hold_distance + Vector3.UP * 0.4
	_held_time += delta
	# Lifts off gently instead of jumping to the hand.
	goal = Targeting.aim_point(_target).lerp(goal, smoothstep(0.0, take_up, _held_time) * 0.85 + 0.15)
	if _throw_left >= 0.0:
		# Drawn back, then hurled.
		_target.call(&"move_grasped", goal - controller.aim_direction() * 1.4 + Vector3.UP * 0.5, delta)
		_throw_left -= delta
		if _throw_left < 0.0:
			_throw()
		return
	_target.call(&"move_grasped", goal, delta)
	var tired := not player.stamina.drain(definition.stamina_drain, delta)
	if tired or not player.input.grasp_held or _elapsed >= definition.duration or player.input.consume(&"attack"):
		_throw_left = windup
		controller.animate(&"grasp_throw")


func _is_done() -> bool:
	return false


func _on_end() -> void:
	if is_instance_valid(_target) and _has_released:
		_target.call(&"end_grasp", Vector3.ZERO)
	_target = null
	Audio.stop_loop(_loop)
	_loop = 0
	if _tendril:
		if _tendril.has_method(&"let_go"):
			_tendril.call(&"let_go")
		else:
			_tendril.queue_free()
		_tendril = null


func _throw() -> void:
	var held := _target
	_target = null
	var from := Targeting.aim_point(held)
	var direction := (controller.aim_point(definition.range * 2.0, held as CollisionObject3D) - from).normalized()
	var enemy := Targeting.find(held, from, direction, definition.range * 2.0, throw_assist)
	if enemy:
		direction = (Targeting.aim_point(enemy) - from).normalized()
	held.call(&"end_grasp", direction * definition.speed)
	Audio.play(&"grasp_throw", player)
	Fx.spawn(&"dash_burst", from, direction)
	Fx.shake(0.15)
	end()


func _find_target() -> Node3D:
	return Targeting.find(
		player, player.get_aim_point(), controller.aim_direction(), definition.range, assist_cone, &"graspable"
	)


func _update_tendril() -> void:
	if _tendril and _tendril.has_method(&"set_endpoints"):
		var hand := controller.hand_position()
		var grip := Targeting.aim_point(_target)
		_tendril.call(&"set_endpoints", hand, grip)
		# Hangs while the body is near and still, and snaps tight when it is dragged.
		var is_taut := _throw_left >= 0.0 or not _has_released
		_tendril.call(&"set_slack", 0.0 if is_taut else clampf(0.55 - (hand.distance_to(grip) - hold_distance) * 0.35, 0.0, 0.6))
