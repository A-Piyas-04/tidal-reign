class_name LoadingScreen
extends Control
## Shown while a level loads in the background.

const TIPS: Array[String] = [
	"Sprint into the sea and the water will hold you up.",
	"Launch off a wave crest to reach higher ledges.",
	"Raise your shield just before a hit lands to get stamina back.",
	"Dash through an attack and it will miss.",
	"A dash straight up from underwater throws you clear of the sea.",
	"Water Grasp works on canisters. So does shooting them.",
	"Deep under water, swim fast and jump: the sea throws you across to a ship or a shore.",
	"Dodge as the ring around an enemy closes, and time slows for you.",
	"Stamina returns faster when you do nothing for a moment.",
]
const CHAPTERS: Dictionary[StringName, String] = {
	&"island": "Landfall",
	&"facility": "Blackwater",
	&"ship": "The Resolute",
	&"abyss": "The Sovereign",
	&"ending": "Slack Tide",
}

@onready var _chapter: Label = %Chapter
@onready var _tip: Label = %Tip
@onready var _bar: WaveBar = %Bar


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_chapter.text = CHAPTERS.get(Game.level_id, "")
	_tip.text = TIPS.pick_random()
	_bar.snap(0.0)
	Game.level_loading.connect(func(progress: float) -> void: _bar.value = progress)
