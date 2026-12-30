extends Node
## Session state shared between levels. Autoload: Game.

signal ability_unlocked(id: StringName)
signal objective_changed(text: String)
signal collectible_found(id: StringName, total: int)
signal checkpoint_reached(id: StringName)
signal player_died
## Short control tip. {action} in the text becomes the player's own button.
signal hint_requested(text: String, seconds: float)
signal prompt_changed(action: StringName, text: String)
signal boss_started(profile_id: StringName, health: HealthComponent)
signal boss_ended
signal level_loading(progress: float)
signal level_ready(level_id: StringName)
signal costume_changed(hero: StringName)

const LEVELS: Dictionary[StringName, String] = {
	&"island": "res://scenes/levels/island/island.tscn",
	&"facility": "res://scenes/levels/facility/facility.tscn",
	&"ship": "res://scenes/levels/ship/ship.tscn",
	&"abyss": "res://scenes/levels/abyss/abyss.tscn",
	&"ending": "res://scenes/menus/ending.tscn",
}
const MAIN_MENU := "res://scenes/menus/main_menu.tscn"
const LOADING_SCREEN := "res://scenes/menus/loading_screen.tscn"
const PROFILE_FOLDER := "res://resources/characters/"

var protagonist_id: StringName = &"protagonist_female"
var level_id: StringName = &""
var checkpoint_id: StringName = &""
var objective: String = ""
var player: Player
## Where the objective marker points: a Vector3, a Node3D, or null for none.
var objective_target: Variant = null

# Kept so that restarting from a checkpoint is quick.
var _loaded_level: PackedScene
var _loaded_id: StringName = &""
var _abilities: Array[StringName] = []
var _collectibles: Array[StringName] = []
## The outfit each hero wears. Heroes without an entry wear their first one.
var _costumes: Dictionary[StringName, StringName] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func profile(id: StringName) -> CharacterProfile:
	var path := PROFILE_FOLDER + id + ".tres"
	return load(path) if ResourceLoader.exists(path) else null


func display_name(id: StringName) -> String:
	var found := profile(protagonist_id if id == &"protagonist" else id)
	return found.display_name if found else ""


## The outfit a hero wears, or null for a hero with only one look.
func costume(hero: StringName) -> CharacterCostume:
	var found := profile(hero)
	return found.costume(_costumes.get(hero, &"")) if found else null


## The body of a hero in the outfit they wear.
func look(found: CharacterProfile) -> PackedScene:
	return found.look(_costumes.get(found.id, &"")) if found else null


## Puts on another outfit. In a running game it is remembered at once.
func wear(hero: StringName, outfit: StringName) -> void:
	_costumes[hero] = outfit
	costume_changed.emit(hero)
	if player and hero == protagonist_id and checkpoint_id != &"":
		var progress := SaveSystem.load_progress()
		if progress.get("protagonist", "") == String(hero):
			progress["costume"] = outfit
			SaveSystem.store(progress)


## Puts on the outfit after the one worn now.
func wear_next(hero: StringName) -> void:
	var outfits := profile(hero).costumes
	if outfits.size() > 1:
		wear(hero, outfits[(outfits.find(costume(hero)) + 1) % outfits.size()].id)


func is_unlocked(id: StringName) -> bool:
	return _abilities.has(id)


func unlock(id: StringName) -> void:
	if not _abilities.has(id):
		_abilities.append(id)
		ability_unlocked.emit(id)


func collect(id: StringName) -> void:
	if not _collectibles.has(id):
		_collectibles.append(id)
		collectible_found.emit(id, _collectibles.size())


func has_collected(id: StringName) -> bool:
	return _collectibles.has(id)


func show_hint(text: String, seconds: float = 6.0) -> void:
	hint_requested.emit(text, seconds)


func set_objective(text: String, target: Variant = null) -> void:
	objective = text
	objective_target = target
	objective_changed.emit(text)


func new_game(chosen: StringName) -> void:
	protagonist_id = chosen
	_abilities.clear()
	_collectibles.clear()
	go_to_level(&"island")


func continue_game() -> bool:
	var progress := SaveSystem.load_progress()
	if progress.is_empty() or not LEVELS.has(StringName(progress["level"])):
		return false
	protagonist_id = StringName(progress["protagonist"])
	# Saves from before there were outfits have no entry: the first one is worn.
	_costumes[protagonist_id] = StringName(str(progress.get("costume", "")))
	_abilities.assign((progress["abilities"] as Array).map(func(id: Variant) -> StringName: return StringName(str(id))))
	_collectibles.assign((progress["collectibles"] as Array).map(func(id: Variant) -> StringName: return StringName(str(id))))
	go_to_level(StringName(progress["level"]), StringName(progress["checkpoint"]))
	return true


func reach_checkpoint(id: StringName) -> void:
	checkpoint_id = id
	SaveSystem.store({
		"protagonist": protagonist_id,
		"costume": costume(protagonist_id).id if costume(protagonist_id) else &"",
		"level": level_id,
		"checkpoint": checkpoint_id,
		"abilities": _abilities,
		"collectibles": _collectibles,
	})
	checkpoint_reached.emit(id)


## Loads a level behind the loading screen. An empty checkpoint starts it fresh.
func go_to_level(id: StringName, checkpoint: StringName = &"") -> void:
	level_id = id
	checkpoint_id = checkpoint
	player = null
	Audio.clear_dialogue()
	get_tree().paused = false
	Engine.time_scale = 1.0
	objective = ""
	objective_target = null
	if _loaded_id == id and _loaded_level:
		_enter_level(_loaded_level)
		return
	_loaded_level = null
	if ResourceLoader.exists(LOADING_SCREEN):
		get_tree().change_scene_to_file(LOADING_SCREEN)
	ResourceLoader.load_threaded_request(LEVELS[id])
	set_process(true)


func _enter_level(scene: PackedScene) -> void:
	get_tree().change_scene_to_packed(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	level_ready.emit(level_id)


func reload_checkpoint() -> void:
	go_to_level(level_id, checkpoint_id)


func quit_to_menu() -> void:
	player = null
	Audio.clear_dialogue()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MAIN_MENU)


func _process(_delta: float) -> void:
	var progress: Array = []
	match ResourceLoader.load_threaded_get_status(LEVELS[level_id], progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			level_loading.emit(progress[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			level_loading.emit(1.0)
			_loaded_level = ResourceLoader.load_threaded_get(LEVELS[level_id])
			_loaded_id = level_id
			_enter_level(_loaded_level)
		_:
			set_process(false)
			push_error("Could not load level '%s'" % level_id)
			quit_to_menu()
