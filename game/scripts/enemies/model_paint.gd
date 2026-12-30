class_name ModelPaint
extends RefCounted
## Swaps the plain materials a model was exported with for finished ones, by name.


static func apply(root: Node, paints: Dictionary[StringName, Material]) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface)
			if original and paints.has(StringName(original.resource_name)):
				mesh.set_surface_override_material(surface, paints[StringName(original.resource_name)])
