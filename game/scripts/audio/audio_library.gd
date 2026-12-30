class_name AudioLibrary
extends RefCounted
## Finds sound events by id. Everything is loaded in the background at startup, so nothing hitches in play.

const FOLDER := "res://resources/audio_events/"

var _events: Dictionary[StringName, AudioEvent] = {}
var _loading: Dictionary[StringName, bool] = {}
var _warned: Dictionary[StringName, bool] = {}


func _init() -> void:
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			var id := StringName(file.get_basename())
			_loading[id] = true
			ResourceLoader.load_threaded_request(_path(id))


## Takes over whatever has finished loading. Called every frame.
func collect() -> void:
	for id: StringName in _loading.keys():
		if ResourceLoader.load_threaded_get_status(_path(id)) == ResourceLoader.THREAD_LOAD_LOADED:
			_fetch(id)


## Waits for everything, so that nothing is left half loaded when the game closes.
func finish() -> void:
	for id: StringName in _loading.keys():
		_fetch(id)


func ids() -> Array[StringName]:
	var all: Array[StringName] = []
	all.append_array(_events.keys())
	for id in _loading:
		if not _events.has(id):
			all.append(id)
	return all


## The event, or its version for the current hero. Warns once and returns null if there is none.
func find(id: StringName, protagonist: StringName = &"") -> AudioEvent:
	var own := StringName("%s__%s" % [id, protagonist])
	if protagonist != &"" and _has(own):
		return _fetch(own)
	if _has(id):
		return _fetch(id)
	if not _warned.has(id):
		_warned[id] = true
		push_warning("Audio: there is no sound event called '%s'" % id)
	return null


func _has(id: StringName) -> bool:
	return _events.has(id) or _loading.has(id)


func _fetch(id: StringName) -> AudioEvent:
	if not _events.has(id):
		_events[id] = ResourceLoader.load_threaded_get(_path(id)) as AudioEvent
		_loading.erase(id)
	return _events[id]


func _path(id: StringName) -> String:
	return FOLDER + id + ".tres"
