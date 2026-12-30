extends Node
## Every wheel and switch that turns must turn in its own plane, like a steering
## wheel, and never tumble end over end.
##
## python tools/gd.py headless --fixed-fps 60 res://tests/valve_checks.tscn

const LEVELS: Array[String] = ["island", "facility", "ship", "abyss"]

var _failures: int = 0


func _ready() -> void:
	SaveSystem.is_writing = false
	var found := 0
	for id in LEVELS:
		var level := (load("res://scenes/levels/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
		for control: TurningControl in level.find_children("*", "TurningControl", true, false):
			found += 1
			_check_wheel(id, level, control)
		level.free()
	if found == 0:
		_failures += 1
	print("\n%s" % ("ALL CHECKS PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures))
	get_tree().quit(mini(_failures, 1))


func _check_wheel(id: String, level: Node, control: TurningControl) -> void:
	var where := "%s %s" % [id, control.name]
	if control.wheel == null:
		_failures += 1
		print("  FAIL  %s has nothing to turn" % where)
		return
	var box := AABB()
	for mesh: MeshInstance3D in control.wheel.find_children("*", "MeshInstance3D", true, false) + ([control.wheel] if control.wheel is MeshInstance3D else []):
		var to_wheel := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node != control.wheel:
			to_wheel = node.transform * to_wheel
			node = node.get_parent() as Node3D
		box = box.merge(to_wheel * mesh.get_aabb()) if box.has_volume() else to_wheel * mesh.get_aabb()
	# A wheel is thinnest along its axle.
	var axle := Vector3.ZERO
	axle[box.size.min_axis_index()] = 1.0
	var spin := Basis.from_euler(control.turn_degrees * (PI / 180.0) * 0.1)
	var wobble := rad_to_deg((spin * axle).angle_to(axle))
	var place := Transform3D.IDENTITY
	var step: Node = control
	while step != level:
		if step is Node3D:
			place = (step as Node3D).transform * place
		step = step.get_parent()
	var passed := wobble < 1.0 and control.turn_degrees != Vector3.ZERO
	_failures += 0 if passed else 1
	print("  %s  %s turns in its own plane  [size %.2v, wobble %.0f degrees, at %.1v, front %.2v]" % ["ok  " if passed else "FAIL", where, box.size, wobble, place.origin, place.basis.z])
