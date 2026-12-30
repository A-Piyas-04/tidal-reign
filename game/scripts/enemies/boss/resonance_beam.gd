class_name ResonanceBeam
extends Node3D
## Sweeping beam that pulses. The gaps between pulses, and the pillars, are safe.
## A raised shield splits it; one raised at the right moment throws it back.

## Emitted where a perfectly timed shield met the beam.
signal countered(at: Vector3)

const LENGTH := 130.0
## The front races away from the mouth at this speed.
const FRONT_SPEED := 900.0
const SHIELD_REACH := 1.0
## Lights stand this far apart along the beam.
const LIGHT_GAP := 9.0

@export var warning_line: MeshInstance3D
@export var beam: MeshInstance3D
## Shown where the beam leaves the mouth and where it strikes.
@export var mouth_glow: Node3D
@export var end_glow: Node3D
## Bubbles and lights along the way.
@export var wake: Node3D
@export var scars: ScarTrail
@export var radius: float = 1.1
@export var damage: float = 18.0
@export var pulse_on: float = 0.85
@export var pulse_off: float = 0.6

var is_firing: bool = false
var source: Node3D

var _time: float = 0.0
var _hit_this_pulse: bool = false
var _was_on: bool = false
## How wide open the beam is, from 0 to 1.
var _power: float = 0.0
var _front: float = 0.0
var _charge: float = 0.0
var _rays: Array[GeometryInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _bubbles: GPUParticles3D


func _ready() -> void:
	_rays.append(beam)
	for part in beam.find_children("*", "GeometryInstance3D", true, false):
		_rays.append(part)
	if wake:
		_bubbles = wake.get_node_or_null("Bubbles")
		for light in wake.find_children("*", "OmniLight3D", true, false):
			_lights.append(light)


func start_warning() -> void:
	show()
	is_firing = false
	_power = 0.0
	_charge = 0.0
	warning_line.show()
	mouth_glow.show()
	mouth_glow.scale = Vector3.ONE * 0.2
	beam.hide()
	end_glow.hide()
	_show_wake(false)


func start_firing() -> void:
	is_firing = true
	_time = 0.0
	_was_on = false
	_hit_this_pulse = false
	warning_line.show()


func stop() -> void:
	is_firing = false
	_power = 0.0
	hide()
	_show_wake(false)


## The first moment at or after [param seconds] from now when the beam is on.
func next_pulse(seconds: float) -> float:
	var into := fmod(_time + seconds, pulse_on + pulse_off)
	return seconds if into < pulse_on else seconds + pulse_on + pulse_off - into


## Aims the beam. Call every physics tick while it is visible.
func aim(from: Vector3, direction: Vector3, delta: float) -> void:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * LENGTH, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = hit["position"] if hit else query.to
	var facing: Vector3 = hit["normal"] if hit else -direction
	var player := Game.player
	var nearest := end
	var is_near := false
	if is_firing and is_instance_valid(player):
		nearest = Geometry3D.get_closest_point_to_segment(player.get_aim_point(), from, end)
		is_near = nearest.distance_to(player.get_aim_point()) < radius + 0.35
	var is_split := is_near and player.abilities.is_shielding()
	if is_split:
		end = from + direction * maxf(from.distance_to(nearest) - SHIELD_REACH, 0.5)
		facing = -direction
	var length := maxf(from.distance_to(end), 0.1)
	global_transform = Transform3D(Basis.looking_at(direction).scaled_local(Vector3(1.0, 1.0, length)), from.lerp(end, 0.5))
	mouth_glow.global_position = from
	if not is_firing:
		_charge = minf(_charge + delta / 1.3, 1.0)
		mouth_glow.scale = Vector3.ONE * lerpf(0.2, 1.15, _charge * _charge)
		return
	_time += delta
	var in_pulse := fmod(_time, pulse_on + pulse_off) < pulse_on
	if in_pulse and not _was_on:
		_hit_this_pulse = false
		_front = 0.0
		_strike(from, direction)
	_was_on = in_pulse
	_draw(from, end, facing, in_pulse, delta)
	if in_pulse and hit and not is_split and scars:
		scars.mark(end, facing)
	if in_pulse and is_instance_valid(player):
		var close := 1.0 - smoothstep(1.5, 9.0, nearest.distance_to(player.get_aim_point()))
		Fx.quake(0.38 * close)
		Fx.vibrate(0.2 * close, 0.5 * close, 0.1)
	if not in_pulse or _hit_this_pulse or not is_near:
		return
	_hit_this_pulse = true
	var blow := HitInfo.create(damage, &"boss", nearest, direction * 7.0, source, 0.3)
	player.receive_hit(blow)
	if blow.answer == &"perfect":
		countered.emit(nearest)


func _strike(from: Vector3, direction: Vector3) -> void:
	Fx.spawn(&"beam_strike", from, direction)
	Audio.play(&"boss_beam_strike", from)
	Impact.quake(from, 0.45, 60.0)


## It bursts open at once and dies down more slowly.
func _draw(from: Vector3, end: Vector3, facing: Vector3, in_pulse: bool, delta: float) -> void:
	_power = move_toward(_power, float(in_pulse), delta / (0.07 if in_pulse else 0.22))
	_front += FRONT_SPEED * delta
	beam.visible = _power > 0.01
	for ray in _rays:
		ray.set_instance_shader_parameter(&"power", _power)
		ray.set_instance_shader_parameter(&"front", _front)
	mouth_glow.scale = Vector3.ONE * lerpf(0.6, 1.3, _power)
	var length := from.distance_to(end)
	end_glow.visible = _power > 0.3 and _front >= length
	end_glow.global_transform = Transform3D(Basis.looking_at(-facing, Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT), end)
	if wake == null:
		return
	wake.global_transform = Transform3D(Basis.looking_at(from.direction_to(end)), from.lerp(end, 0.5))
	_show_wake(in_pulse)
	if _bubbles:
		(_bubbles.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.7, 0.7, length * 0.5)
	for i in _lights.size():
		var along := (i + 0.6) * LIGHT_GAP
		_lights[i].visible = _power > 0.02 and along < minf(length, _front)
		_lights[i].position = Vector3(0.0, 0.0, length * 0.5 - along)
		_lights[i].light_energy = 4.5 * _power * randf_range(0.85, 1.0)


func _show_wake(on: bool) -> void:
	if _bubbles:
		_bubbles.emitting = on
	if not on:
		for light in _lights:
			light.visible = light.visible and _power > 0.02
