class_name VortexEffect
extends Node3D
## The great whirlpool with the hero in its eye. Move this node to the hero's feet every
## frame; the water keeps up by itself.
##
## set_radius(metres): reach of the pull. set_strength(0-1) fades it in or out.
## set_water(drop, under): drop is the distance from this node down to the surface of the
## water, negative when the surface is above the feet; under is true when the hero dives.
## Without that call the effect asks the level. finish() draws everything in, bursts, emits
## [signal finished] and frees the effect.
##
## The water feels for walls and floors in 16 directions, so it fits rooms and decks.

signal finished

const DIRECTIONS := 16
const COLLAPSE_TIME := 0.35
const BURST_TIME := 0.55
## Time for the last drops to fall.
const LINGER := 1.7
const LEAST_REACH := 2.6
const DEEPEST := 26.0

@export var open_time: float = 0.6
## The effect grows wilder for this long.
@export var build_up: float = 8.0
## Turns a second at the start and at the height of the storm.
@export var spin: Vector2 = Vector2(0.24, 0.42)
## Built for this radius.
@export var built_radius: float = 11.0
@export_flags_3d_physics var solid_mask: int = 1
@export var walls: Array[MeshInstance3D] = []
@export var sea: MeshInstance3D
@export var ground: MeshInstance3D
@export var bodies: Array[MeshInstance3D] = []
## Circling drops, mist and glints, for air and for water.
@export var in_air: Array[GPUParticles3D] = []
@export var in_water: Array[GPUParticles3D] = []
@export var opening: Array[GPUParticles3D] = []
@export var bursting: Array[GPUParticles3D] = []
@export var bursting_in_water: Array[GPUParticles3D] = []
@export var light: OmniLight3D

var _radius: float = 11.0
var _strength: float = 1.0
var _drop: float = 0.0
var _shown_drop: float = 0.0
var _under: bool = false
var _wet: float = 0.0
var _told: bool = false
var _age: float = 0.0
var _turn: float = 0.0
var _ending: float = -1.0
var _burst: bool = false
var _rim: PackedVector2Array = []
var _shown: PackedVector2Array = []
var _next: int = 0
var _solid: Array[bool] = []
var _live: Array[ShaderMaterial] = []
var _sea_material: ShaderMaterial
var _plain: bool = false


func _ready() -> void:
	process_priority = 101
	_radius = built_radius
	_rim.resize(DIRECTIONS)
	_shown.resize(DIRECTIONS)
	_solid.resize(DIRECTIONS)
	# Private copies: every vortex has its own surroundings.
	var copies: Dictionary[Material, ShaderMaterial] = {}
	for part: MeshInstance3D in walls + bodies + [sea, ground]:
		var shared := part.material_override as ShaderMaterial
		if not copies.has(shared):
			copies[shared] = shared.duplicate()
			_live.append(copies[shared])
		part.material_override = copies[shared]
	_sea_material = sea.material_override
	# The lowest quality does without the second wall, the light and most of the drops.
	# Asked by path, because the scripts that build this scene run without autoloads.
	var settings := get_node_or_null(^"/root/Settings")
	_plain = settings != null and int(settings.call(&"get_value", &"quality")) == 0
	_begin.call_deferred()


func _begin() -> void:
	if not is_inside_tree():
		return
	_look_for_water()
	for i in DIRECTIONS:
		_feel(i)
	_shown = _rim.duplicate()
	_shown_drop = _drop
	_wet = float(_under)
	_apply(0.0)
	if not _under:
		for each in opening:
			each.position.y = maxf(-_drop, -DEEPEST) if _drop < 3.0 else 0.0
			each.restart()


func set_radius(metres: float) -> void:
	_radius = metres


func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)


func set_water(height_above_or_below: float, submerged: bool) -> void:
	_told = true
	_drop = height_above_or_below
	_under = submerged


func finish() -> void:
	if _ending < 0.0:
		_ending = 0.0


func _process(delta: float) -> void:
	# Whatever it hangs on, the water does not turn with the hero.
	global_basis = Basis.IDENTITY
	_age += delta
	_look_for_water()
	for i in 2:
		_next = (_next + 1) % DIRECTIONS
		_feel(_next)
	var follow := 1.0 - exp(-delta * 7.0)
	for i in DIRECTIONS:
		_shown[i] = _shown[i].lerp(_clear(i), follow)
	_shown_drop = lerpf(_shown_drop, _drop, 1.0 - exp(-delta * 10.0))
	_wet = move_toward(_wet, float(_under), delta * 3.0)
	if _ending >= 0.0:
		_ending += delta
		if _ending >= COLLAPSE_TIME and not _burst:
			_let_go()
		if _ending >= COLLAPSE_TIME + LINGER:
			finished.emit()
			queue_free()
			return
	_apply(delta)


func _look_for_water() -> void:
	if _told:
		return
	var depth := WaterRegion.depth_at(global_position)
	_drop = clampf(-depth, -30.0, DEEPEST) if depth != -INF else 0.0
	_under = depth > 1.9


## Measures one direction: how far it is open, and how low the floor or sea lies there.
func _feel(index: int) -> void:
	var angle := TAU * index / DIRECTIONS
	var towards := Vector3(cos(angle), 0.0, -sin(angle))
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.5
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + towards * _radius * 1.15, solid_mask))
	var reach := _radius
	if wall:
		reach = clampf(from.distance_to(wall["position"]) + 0.2, LEAST_REACH, _radius)
	var above := from + towards * reach * 0.85
	var water := global_position.y - _drop
	var lowest := maxf(water, global_position.y - DEEPEST)
	var floor_height := lowest
	_solid[index] = false
	if _under:
		floor_height = global_position.y - 4.0
	elif above.y > lowest:
		var found := space.intersect_ray(PhysicsRayQueryParameters3D.create(above, Vector3(above.x, lowest, above.z), solid_mask))
		if found:
			floor_height = (found["position"] as Vector3).y
			_solid[index] = floor_height > lowest - 0.3
	_rim[index] = Vector2(reach, floor_height - global_position.y)


## A single post or railing does not dent the wall.
func _clear(index: int) -> Vector2:
	var before := _rim[(index + DIRECTIONS - 1) % DIRECTIONS]
	var after := _rim[(index + 1) % DIRECTIONS]
	return Vector2(maxf(_rim[index].x, minf(before.x, after.x)), _rim[index].y)


func _apply(delta: float) -> void:
	var grown := clampf(_age / open_time, 0.0, 1.0)
	var fury := smoothstep(0.0, 1.0, clampf(_age / build_up, 0.0, 1.0))
	# It shoots past its size and settles.
	var spread := 1.0 + 1.9 * pow(grown - 1.0, 3.0) + 0.9 * pow(grown - 1.0, 2.0)
	var tall := smoothstep(0.0, 0.55, grown) * (1.0 + 0.35 * sin(grown * PI))
	var shown := _strength * smoothstep(0.0, 0.25, grown)
	var pace := lerpf(spin.x, spin.y, fury) * lerpf(2.2, 1.0, grown)
	var ring_reach := grown * _radius * 1.15
	var ring_light := (1.0 - grown) * 1.4
	var body_shown := shown
	var energy := 1.4 + fury * 1.2 + 0.5 * sin(_age * 5.2) + 5.0 * (1.0 - grown)
	if _ending >= 0.0:
		var drawn := clampf(_ending / COLLAPSE_TIME, 0.0, 1.0)
		var after := clampf((_ending - COLLAPSE_TIME) / BURST_TIME, 0.0, 1.0)
		if after <= 0.0:
			spread = lerpf(1.0, 0.24, drawn * drawn)
			tall = lerpf(1.0, 1.3, drawn)
			energy = 2.5 + drawn * 5.0
			ring_light = 0.0
		else:
			var thrown := 1.0 - pow(1.0 - after, 3.0)
			spread = lerpf(0.24, 1.3, thrown)
			tall = lerpf(1.3, 0.35, after)
			shown *= 1.0 - smoothstep(0.35, 1.0, after)
			ring_reach = thrown * _radius * 1.25
			ring_light = (1.0 - after) * 1.6
			energy = 9.0 * (1.0 - after)
			fury = 1.0
		body_shown = shown * (1.0 - smoothstep(0.0, 0.3, after))
		pace = lerpf(0.5, 1.5, drawn) * (1.0 - after * 0.6)
	_turn += pace * delta
	for material in _live:
		material.set_shader_parameter(&"rim", _shown)
		material.set_shader_parameter(&"turn", _turn)
		material.set_shader_parameter(&"spread", spread)
		material.set_shader_parameter(&"tall", tall)
		material.set_shader_parameter(&"fury", fury)
		material.set_shader_parameter(&"submerged", _wet)
		material.set_shader_parameter(&"strength", shown)
		material.set_shader_parameter(&"ring_reach", ring_reach)
		material.set_shader_parameter(&"ring_light", ring_light)
	for part in bodies:
		part.visible = body_shown > 0.01
	for part in walls:
		part.visible = shown > 0.01 and not (_plain and part != walls[0])
	# Costs a full pass over the picture, so only where there is a floor to cover.
	ground.visible = shown > 0.01 and _wet < 0.99 and _solid.has(true)
	_show_sea(shown)
	var calm := _ending < 0.0 and _strength > 0.05
	var average := 0.0
	for edge in _shown:
		average += edge.x / DIRECTIONS
	for each in in_air:
		each.emitting = calm and _wet < 0.5
		each.amount_ratio = lerpf(0.45, 1.0, fury) * (0.4 if _plain else 1.0)
		each.scale = Vector3(average / built_radius, 1.0, average / built_radius)
	for each in in_water:
		each.emitting = calm and _wet >= 0.5
		each.scale = Vector3(average / built_radius, 1.0, average / built_radius)
	light.light_energy = 0.0 if _plain else energy * _strength


func _show_sea(shown: float) -> void:
	var region := WaterRegion.find_at(global_position)
	# A sea far overhead or far below the reach of the vortex is left alone.
	sea.visible = region != null and shown > 0.01 and _shown_drop < DEEPEST and _shown_drop > -7.0
	if not sea.visible:
		return
	sea.global_position = Vector3(global_position.x, region.global_position.y, global_position.z)
	region.share_waves(_sea_material)


func _let_go() -> void:
	_burst = true
	for each in bursting_in_water if _under else bursting:
		if not _under:
			each.position.y = clampf(-_drop, -2.0, 1.5) if _drop < 2.0 else 0.0
		each.restart()
		each.emitting = true
