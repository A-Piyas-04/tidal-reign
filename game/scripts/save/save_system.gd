extends Node
## Versioned progress saves with a backup copy. Autoload: SaveSystem.

const VERSION := 1
const REQUIRED: Dictionary[String, int] = {
	"protagonist": TYPE_STRING,
	"level": TYPE_STRING,
	"checkpoint": TYPE_STRING,
	"abilities": TYPE_ARRAY,
	"collectibles": TYPE_ARRAY,
}

## Off while automatic checks play, so they never touch the player's progress.
var is_writing: bool = true
## Test runs use files of their own, so they never touch the player's progress.
var path: String = "user://%s.json" % (test_name("progress") if is_test_run() else "progress")
var backup: String = "user://%s.backup.json" % (test_name("progress") if is_test_run() else "progress")


## True for runs started by the tools, in a small window or without one.
static func is_test_run() -> bool:
	return OS.has_environment("GAME_WINDOWED") or DisplayServer.get_name() == "headless"


## Test runs beside each other must not read each other's files either.
static func test_name(file: String) -> String:
	return "test%s_%s" % [OS.get_environment("GAME_TEST_SLOT"), file]


func has_save() -> bool:
	return not load_progress().is_empty()


## Writes a new file first and swaps it in, so a crash never leaves half a save.
func store(progress: Dictionary) -> bool:
	if not is_writing:
		return true
	var data := progress.duplicate(true)
	data["version"] = VERSION
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if not _read(path).is_empty():
		DirAccess.copy_absolute(path, backup)
	return DirAccess.rename_absolute(path + ".new", path) == OK


## The saved progress, the backup if the main file is damaged, or an empty dictionary.
func load_progress() -> Dictionary:
	var progress := _read(path)
	return progress if not progress.is_empty() else _read(backup)


func _read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(from)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if int(data.get("version", 0)) != VERSION:
		return {}
	for key in REQUIRED:
		if typeof(data.get(key)) != REQUIRED[key]:
			return {}
	return data
