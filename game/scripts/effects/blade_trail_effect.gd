class_name BladeTrailEffect
extends Node3D
## The five cuts of the Tidal Blade. Parent it to the hero's presentation node or to
## anything with its origin at the feet; the front is -Z.
##
## swing(index, seconds) plays cut 0 (a full spin at the waist), 1 (rising, from low left
## to high right), 2 (a wide kick at chest height), 3 (two blades winding up round the
## body) or 4 (overhead, down onto the ground in front). seconds is how long the arm
## travels. The water then falls apart for linger seconds.
##
## let_go() leaves the water behind in the world to finish by itself, which looks better
## than freeing the node while it still shows.

const CUTS := 5

@export var linger: float = 0.34
## One node for every cut, holding the strokes of water it is made of.
@export var cuts: Array[Node3D] = []
@export var drops: GPUParticles3D
@export var spray: GPUParticles3D
@export var light: OmniLight3D

var _kind: int = 0
var _age: float = 0.0
var _seconds: float = 0.2
var _leaving: bool = false


## Where the water of a cut is. along goes from 0 to 1 through the stroke and reach from
## 0 at the hand to 1 at the tip. Cuts 3 and 4 have more than one strand. The builder of
## the scene shapes the water with this, and the drops follow it.
static func path(kind: int, strand: int, along: float, reach: float) -> Vector3:
	match kind:
		0:
			var turn := deg_to_rad(105.0 - 410.0 * along)
			var out := lerpf(0.75, 2.45 + 0.35 * along, reach)
			return Vector3(sin(turn) * out, 0.95 + 0.22 * sin(turn) * reach + 0.18 * along, -cos(turn) * out)
		1:
			var turn := deg_to_rad(-125.0 + 235.0 * along)
			var out := lerpf(0.7, 2.65, reach)
			return Vector3(sin(turn) * out, lerpf(1.0, lerpf(0.15, 2.35, smoothstep(0.05, 0.95, along)), 0.35 + 0.65 * reach), -cos(turn) * out)
		2:
			var turn := deg_to_rad(150.0 - 290.0 * along)
			var out := lerpf(0.95, 2.6 + 0.15 * sin(along * PI), reach)
			return Vector3(sin(turn) * out, lerpf(1.0, 0.85 + 0.65 * sin(along * PI), reach), -cos(turn) * out)
		3:
			var turn := deg_to_rad(120.0 - 520.0 * along + 180.0 * strand)
			var out := lerpf(0.65, 1.5 + 1.2 * sin(along * PI * 0.85), reach)
			var at := Vector3(sin(turn) * out, 0.25 + 1.85 * along + 0.15 * reach, -cos(turn) * out)
			return Basis(Vector3.BACK, deg_to_rad(16.0)) * (at - Vector3.UP) + Vector3.UP
		_:
			if strand == 0:
				var turn := deg_to_rad(165.0 - 192.0 * along)
				var out := lerpf(0.75, 2.5, reach)
				return Vector3(0.5 * cos(turn * 0.5) - 0.35, 1.15 + sin(turn) * out, -0.35 - cos(turn) * out)
			# The water runs apart over the ground from where the blade came down.
			var side := 1.0 if strand == 1 else -1.0
			var turn := deg_to_rad(4.0 + 78.0 * along) * side
			var out := lerpf(0.5, 1.75 - 0.35 * along, reach)
			return Vector3(sin(turn) * out, 0.05 + 0.75 * pow(reach, 1.6) * (1.0 - 0.6 * along), -1.7 - cos(turn) * out)


func _ready() -> void:
	set_process(false)
	visible = false


func swing(index: int, seconds: float) -> void:
	_kind = clampi(index, 0, CUTS - 1)
	_seconds = maxf(seconds, 0.05)
	_age = 0.0
	_leaving = false
	for i in cuts.size():
		cuts[i].visible = i == _kind
		for stroke: MeshInstance3D in cuts[i].get_children():
			stroke.set_instance_shader_parameter(&"seed", randf())
	# The presentation node turns about the middle of the body, not the feet.
	var holder := get_parent() as CharacterPresentation
	position = Vector3.DOWN * holder.position.y if holder else Vector3.ZERO
	visible = true
	set_process(true)
	_show()


func let_go() -> void:
	if not is_inside_tree() or not visible:
		queue_free()
		return
	_leaving = true
	_age = maxf(_age, _seconds)
	reparent(get_tree().current_scene if get_tree().current_scene else get_tree().root)


func _process(delta: float) -> void:
	_age += delta
	_show()
	if _age > _seconds + linger + 0.45:
		set_process(false)
		visible = false
		if _leaving:
			queue_free()


## The stroke gathers speed, is fastest near its end, and stops short.
func _show() -> void:
	var way := clampf(_age / _seconds, 0.0, 1.0)
	# An overhead blow waits above the head before it falls.
	var turn := smoothstep(0.0, 1.0, way) if _kind < 4 else pow(way, 2.2)
	var after := clampf((_age - _seconds) / linger, 0.0, 1.0)
	for stroke: MeshInstance3D in cuts[_kind].get_children():
		var lag: float = stroke.get_meta(&"lag", 0.0)
		var head := turn * 1.18 + after * 0.35 - lag
		if stroke.has_meta(&"splash"):
			# The splash on the ground starts when the blade lands.
			head = clampf((_age - _seconds * 0.92) / (linger * 0.55), 0.0, 1.0) * 1.3
		stroke.set_instance_shader_parameter(&"head", head)
		stroke.set_instance_shader_parameter(&"fade", 1.0 - after * after)
	cuts[_kind].visible = after < 1.0
	var throwing := turn > 0.06 and after == 0.0
	drops.emitting = throwing
	spray.emitting = throwing
	var tip := path(_kind, 0, turn, 0.85)
	var ahead := path(_kind, 0, minf(turn + 0.03, 1.0), 0.95) - path(_kind, 0, maxf(turn - 0.03, 0.0), 0.85)
	drops.position = tip
	spray.position = tip
	if throwing and ahead.length_squared() > 0.0001:
		(drops.process_material as ParticleProcessMaterial).direction = ahead.normalized()
	light.position = tip
	light.light_energy = 2.4 * sin(clampf(_age / (_seconds + linger * 0.6), 0.0, 1.0) * PI)
