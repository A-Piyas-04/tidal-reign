extends Node
## Versioned progress saves with a backup copy. Autoload: SaveSystem.

const VERSION := 1
const PATH := "user://progress.json"
const BACKUP := "user://progress.backup.json"
const REQUIRED: Dictionary[String, int] = {
	"protagonist": TYPE_STRING,
	"level": TYPE_STRING,
	"checkpoint": TYPE_STRING,
	"abilities": TYPE_ARRAY,
	"collectibles": TYPE_ARRAY,
}


func has_save() -> bool:
	return not load_progress().is_empty()


## Writes a new file first and swaps it in, so a crash never leaves half a save.
func store(progress: Dictionary) -> bool:
	var data := progress.duplicate(true)
	data["version"] = VERSION
	var file := FileAccess.open(PATH + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if not _read(PATH).is_empty():
		DirAccess.copy_absolute(PATH, BACKUP)
	return DirAccess.rename_absolute(PATH + ".new", PATH) == OK


## The saved progress, the backup if the main file is damaged, or an empty dictionary.
func load_progress() -> Dictionary:
	var progress := _read(PATH)
	return progress if not progress.is_empty() else _read(BACKUP)


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if int(data.get("version", 0)) != VERSION:
		return {}
	for key in REQUIRED:
		if typeof(data.get(key)) != REQUIRED[key]:
			return {}
	return data
