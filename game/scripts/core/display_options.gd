extends Node
## Applies the display settings. Autoload: Display.
## No preset may use motion blur or temporal upscaling, which smears movement.

const LOW := 0
const MEDIUM := 1
const HIGH := 2

const RENDER_SCALE: Array[float] = [0.7, 0.85, 1.0]
const SHADOW_SIZE: Array[int] = [2048, 4096, 4096]
const MSAA: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
const SHADOW_FILTER: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
]

var _is_fullscreen: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	Settings.changed.connect(apply)
	apply()


func apply() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var quality: int = clampi(Settings.get_value(&"quality"), LOW, HIGH)
	var view := get_tree().root
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if RENDER_SCALE[quality] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = RENDER_SCALE[quality]
	view.fsr_sharpness = 0.4
	view.msaa_3d = MSAA[quality]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == LOW else Viewport.SCREEN_SPACE_AA_DISABLED
	view.positional_shadow_atlas_size = SHADOW_SIZE[quality]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTER[quality])
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTER[quality])
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_tune(node)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.get_value(&"vsync") else DisplayServer.VSYNC_DISABLED)
	_apply_window()


func _apply_window() -> void:
	# Checks run in a window so they never take over the screen.
	var wanted: bool = Settings.get_value(&"fullscreen") and not OS.has_environment("GAME_WINDOWED")
	if wanted == _is_fullscreen:
		return
	_is_fullscreen = wanted
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if wanted else DisplayServer.WINDOW_MODE_WINDOWED)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_tune.call_deferred(node)


## Switches off the costliest effects on lower presets, remembering what each
## environment asked for so the change can be undone.
func _tune(node: WorldEnvironment) -> void:
	if not is_instance_valid(node) or node.environment == null or DisplayServer.get_name() == "headless":
		return
	var environment := node.environment
	if not environment.has_meta(&"wanted"):
		environment.set_meta(&"wanted", [environment.ssao_enabled, environment.ssil_enabled, environment.ssr_enabled, environment.volumetric_fog_enabled])
	var wanted: Array = environment.get_meta(&"wanted")
	var quality: int = Settings.get_value(&"quality")
	environment.ssao_enabled = wanted[0] and quality >= MEDIUM
	environment.ssil_enabled = wanted[1] and quality >= HIGH
	environment.ssr_enabled = wanted[2] and quality >= HIGH
	environment.volumetric_fog_enabled = wanted[3] and quality >= MEDIUM
