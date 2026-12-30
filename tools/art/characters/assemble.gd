extends SceneTree
## Saves the character materials as resources, once their textures are imported:
##   python tools/gd.py headless --script <this file> [-- hero_female hero_female_tide]

const ROOT := "res://assets/characters/"


func _initialize() -> void:
	var here: String = (get_script() as Script).resource_path.get_base_dir()
	var mats: GDScript = load(here + "/materials.gd")
	var only := OS.get_cmdline_user_args()
	for id: String in ["hero_female", "hero_female_tide", "hero_male", "hero_male_storm", "operative"]:
		if not only.is_empty() and id not in only:
			continue
		var set: Dictionary = mats.call("build", id, _texture)
		DirAccess.make_dir_recursive_absolute(ROOT + id + "/materials")
		for key: String in set:
			var error := ResourceSaver.save(set[key], ROOT + id + "/materials/" + key + ".tres")
			if error != OK:
				printerr("cannot save ", id, " ", key, ": ", error)
		print(id, " ", set.size(), " materials")
	quit()


func _texture(file: String) -> Texture2D:
	for owner: String in ["hero_female_tide", "hero_female", "hero_male_storm", "hero_male", "operative"]:
		if file.begins_with(owner):
			return load(ROOT + owner + "/textures/" + file)
	return load(ROOT + "shared/textures/" + file)
