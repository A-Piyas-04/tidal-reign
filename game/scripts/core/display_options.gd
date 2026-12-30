extends Node
## Applies the display settings. Autoload: Display.
## No preset may use motion blur or temporal upscaling, which smears movement.
## With adaptive resolution on, a graphics card that cannot keep up gets fewer
## pixels, step by step, and gets them back once it has room.

const LOW := 0
const MEDIUM := 1
const HIGH := 2

const RENDER_SCALE: Array[float] = [0.7, 0.85, 1.0]
const SHADOW_SIZE: Array[int] = [2048, 4096, 4096]
const MSAA: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
## Pixels of error allowed before a model swaps to a simpler version.
const DETAIL_ERROR: Array[float] = [4.0, 2.0, 1.0]
## Share of each sun's shadow distance that is kept.
const SHADOW_REACH: Array[float] = [0.45, 0.65, 1.0]
const SHADOW_MODE: Array[DirectionalLight3D.ShadowMode] = [
	DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
]
const SHADOW_FILTER: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
]

## Adaptive steps: share of the preset's resolution, and whether the costly
## extras (contact shadows, multisampling, water reflections) go too.
const STEPS: Array[Array] = [[1.0, false], [0.9, false], [1.0, true], [0.88, true], [0.78, true], [0.68, true], [0.6, true]]
const SMALLEST_SCALE := 0.45
const SLOW_FRAME := 1.0 / 57.0
## Graphics card time per frame, in milliseconds, that counts as busy or as idle.
const BUSY_TIME := 13.0
const IDLE_TIME := 10.0
const CHECK_SECONDS := 1.0

var _is_fullscreen: bool = false
var _step: int = 0
var _elapsed: float = 0.0
var _frames: int = 0
var _card_time: float = 0.0
var _calm: float = 0.0
var _raise_wait: float = 6.0
var _since_raise: float = 1000.0
var _settling: float = 3.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	Settings.changed.connect(apply)
	Game.level_ready.connect(func(_id: StringName) -> void: _settling = 3.0)
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	apply()


func _process(delta: float) -> void:
	if not _is_adaptive():
		return
	# Loading and its first frames say nothing about the scene.
	if _settling > 0.0 or delta > 0.25:
		_settling -= delta
		return
	_elapsed += delta
	_frames += 1
	_since_raise += delta
	_card_time += RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())
	if _elapsed < CHECK_SECONDS:
		return
	var frame := _elapsed / _frames
	var card := _card_time / _frames
	_elapsed = 0.0
	_frames = 0
	_card_time = 0.0
	_adapt(frame, card)


func _is_adaptive() -> bool:
	return Settings.get_value(&"adaptive") and DisplayServer.get_name() != "headless" and (not OS.has_environment("GAME_WINDOWED") or OS.has_environment("GAME_ADAPTIVE"))


## Decides on the next step from the average frame time and card time.
func _adapt(frame: float, card: float) -> void:
	var before := _step
	if frame > SLOW_FRAME and card > BUSY_TIME:
		_calm = 0.0
		_step = mini(_step + (2 if card > 26.0 else 1), STEPS.size() - 1)
		# It was raised too early, so be more patient next time.
		if _since_raise < 12.0:
			_raise_wait = minf(_raise_wait * 2.0, 120.0)
	elif card < IDLE_TIME and _step > 0:
		_calm += CHECK_SECONDS
		if _calm >= _raise_wait:
			_calm = 0.0
			_since_raise = 0.0
			_step -= 1
	else:
		_calm = 0.0
	if _step != before:
		_apply_step()


func apply() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var quality := _quality()
	var view := get_tree().root
	_step = 0
	_settling = 1.0
	_apply_step()
	view.fsr_sharpness = 0.4
	view.mesh_lod_threshold = DETAIL_ERROR[quality]
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_4X if quality == HIGH else Viewport.ANISOTROPY_2X
	view.positional_shadow_atlas_size = SHADOW_SIZE[quality]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTER[quality])
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTER[quality])
	var is_high := quality == HIGH
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM if is_high else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 2 if is_high else 1, 30.0, 90.0)
	for sun in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_tune_sun(sun)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.get_value(&"vsync") else DisplayServer.VSYNC_DISABLED)
	_apply_window()


## Everything that changes with the adaptive step.
func _apply_step() -> void:
	var quality := _quality()
	var view := get_tree().root
	var scale := maxf(RENDER_SCALE[quality] * float(STEPS[_step][0]), SMALLEST_SCALE)
	var msaa := Viewport.MSAA_DISABLED if _is_lean() else MSAA[quality]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale
	view.msaa_3d = msaa
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if msaa == Viewport.MSAA_DISABLED else Viewport.SCREEN_SPACE_AA_DISABLED
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_tune(node)
	for node in get_tree().root.find_children("*", "WaterRegion", true, false):
		_tune_water(node)


func _quality() -> int:
	return clampi(Settings.get_value(&"quality"), LOW, HIGH)


func _is_lean() -> bool:
	return STEPS[_step][1]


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
	elif node is DirectionalLight3D:
		_tune_sun.call_deferred(node)
	elif node is WaterRegion:
		_tune_water.call_deferred(node)


## Switches off the costliest effects on lower presets, remembering what each
## environment asked for so the change can be undone.
func _tune(node: WorldEnvironment) -> void:
	if not is_instance_valid(node) or node.environment == null or DisplayServer.get_name() == "headless":
		return
	var environment := node.environment
	if not environment.has_meta(&"wanted"):
		environment.set_meta(&"wanted", [environment.ssao_enabled, environment.ssil_enabled, environment.ssr_enabled, environment.volumetric_fog_enabled])
	var wanted: Array = environment.get_meta(&"wanted")
	var quality := _quality()
	environment.ssao_enabled = wanted[0] and quality >= MEDIUM and not _is_lean()
	environment.ssil_enabled = wanted[1] and quality >= HIGH
	environment.ssr_enabled = wanted[2] and quality >= HIGH
	environment.volumetric_fog_enabled = wanted[3] and quality >= MEDIUM


## Shorter, simpler shadows on lower presets: fewer models are drawn into them.
func _tune_sun(sun: DirectionalLight3D) -> void:
	if not is_instance_valid(sun):
		return
	if not sun.has_meta(&"shadow_reach"):
		sun.set_meta(&"shadow_reach", sun.directional_shadow_max_distance)
	var quality := _quality()
	sun.directional_shadow_max_distance = float(sun.get_meta(&"shadow_reach")) * SHADOW_REACH[quality]
	sun.directional_shadow_mode = SHADOW_MODE[quality]
	sun.directional_shadow_blend_splits = quality == HIGH


func _tune_water(water: WaterRegion) -> void:
	if not is_instance_valid(water):
		return
	if not water.has_meta(&"reflects"):
		water.set_meta(&"reflects", water.screen_reflections)
	water.screen_reflections = water.get_meta(&"reflects") and _quality() >= MEDIUM and not _is_lean()
