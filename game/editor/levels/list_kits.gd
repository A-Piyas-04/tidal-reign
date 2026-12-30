extends SceneTree
## Prints size, base and triangle count of every kit piece.

func _initialize() -> void:
	for kit: String in ["industrial", "abyss"]:
		for file in DirAccess.get_files_at("res://scenes/environment/%s" % kit):
			if not file.ends_with(".tscn"):
				continue
			var node := (load("res://scenes/environment/%s/%s" % [kit, file]) as PackedScene).instantiate() as Node3D
			var box := AABB()
			var first := true
			var triangles := 0
			var solids := 0
			for child in node.find_children("*", "MeshInstance3D", true, false):
				var view := child as MeshInstance3D
				var place := Transform3D.IDENTITY
				var up: Node = view
				while up != node and up is Node3D:
					place = (up as Node3D).transform * place
					up = up.get_parent()
				var part := place * view.get_aabb()
				box = part if first else box.merge(part)
				first = false
				for i in view.mesh.get_surface_count():
					triangles += view.mesh.surface_get_array_index_len(i) / 3
			solids = node.find_children("*", "CollisionShape3D", true, false).size()
			print("%s/%s size %.1f %.1f %.1f  low %.1f  centre %.1f %.1f  tris %d  shapes %d" % [kit, file.get_basename(), box.size.x, box.size.y, box.size.z, box.position.y, box.get_center().x, box.get_center().z, triangles, solids])
			node.free()
	quit()
