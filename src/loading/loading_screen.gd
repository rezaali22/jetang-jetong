## Loading screen, as in the clickable prototype: a random 2.5D scene (night
## market, rocket, playground or amusement park) drawn as chunky pixels under
## CRT scanlines, "Loading..." in big outlined Baloo 2 at the bottom centre,
## a 15-segment bar under it, and the lofi loading theme playing.
##
## The scene is built from separate layers ([LoadingSceneView]): the scene
## itself holds still while its lights twinkle, each on its own beat. Camera
## sway, push-in and the prototype's other motions (wheel, lanterns, swings)
## are in [LoadingConfig] and off by default.
##
## Stays at least [member LoadingConfig.min_seconds]. If
## [member target_scene_path] is set, that scene loads in the background
## meanwhile and replaces the current scene when both are done; otherwise
## [signal finished] is emitted and the owner decides what comes next.
##
## Example:
##   var loading := LoadingScreen.new()
##   loading.config = load("res://assets/data/loading_config.tres")
##   loading.target_scene_path = "res://src/game/round.tscn"
##   add_child(loading)
class_name LoadingScreen
extends Control

signal finished

const PIXEL_SHADER := preload("res://assets/shaders/canvas_loading_pixel.gdshader")
const CRT_SHADER := preload("res://assets/shaders/canvas_loading_crt.gdshader")
## Quietest level the music fades from and to, in dB.
const SILENT_DB := -40.0

## Remembered across screens so the next pick differs from the last one.
static var _last_index: int = -1

var config: LoadingConfig
var target_scene_path: String = ""
## Injectable for tests; a fresh randomised one otherwise.
var rng: RandomNumberGenerator
## Shows this entry instead of a random one (-1). Dev screenshots and tests.
var force_index: int = -1
## Language code ("id", "en", ...). Injectable for tests; the game's
## current language otherwise (Settings, else the phone's).
var language: String = ""
## Starts the scene's loops this many seconds in. Dev screenshots.
var scene_time: float = 0.0

var _elapsed: float = 0.0
var _leaving: bool = false
var _shown: float = 0.0
var _music: AudioStreamPlayer
var _progress := []
var _segments: Array[ColorRect] = []
var _crt: ColorRect
var _view: LoadingSceneView


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if language.is_empty():
		language = TranslationServer.get_locale().get_slice("_", 0)
	_build()
	_start_music()
	if not target_scene_path.is_empty():
		ResourceLoader.load_threaded_request(target_scene_path)


## Picks a background index in [0, count): random, but never [param last]
## when there is more than one to choose from.
static func pick_index(count: int, last: int, random: RandomNumberGenerator) -> int:
	if count <= 1:
		return 0
	var i := random.randi_range(0, count - 2)
	return i + 1 if i >= last and last >= 0 else i


## How full the bar is: the slower of the minimum time and the real load.
static func progress_of(elapsed: float, min_seconds: float, load_fraction: float) -> float:
	var by_time := clampf(elapsed / maxf(min_seconds, 0.001), 0.0, 1.0)
	return minf(by_time, clampf(load_fraction, 0.0, 1.0))


func _build() -> void:
	var text := config.text_default
	var scene: LoadingScene = null
	var entry: LoadingEntry = null
	if not config.entries.is_empty():
		var index := pick_index(config.entries.size(), _last_index, rng)
		if force_index >= 0:
			index = clampi(force_index, 0, config.entries.size() - 1)
		_last_index = index
		entry = config.entries[index]
		text = config.text_for(entry, language)
		if not entry.scene_path.is_empty():
			scene = load(entry.scene_path) as LoadingScene
	if scene == null:
		push_error("LoadingScreen: no scene to show")
		scene = LoadingScene.new()

	var back := ColorRect.new()
	back.color = scene.background
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	_add_scene(scene, entry)
	var line := _make_text(text)
	add_child(line)
	_crt = ColorRect.new()
	_crt.set_anchors_preset(Control.PRESET_FULL_RECT)
	var crt_mat := ShaderMaterial.new()
	crt_mat.shader = CRT_SHADER
	crt_mat.set_shader_parameter("line_alpha", config.crt_line_alpha)
	crt_mat.set_shader_parameter("vignette_alpha", config.crt_vignette_alpha)
	_crt.material = crt_mat
	add_child(_crt)
	add_child(_make_bar(text))
	resized.connect(_fit_crt)
	_fit_crt()

	for child in find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	modulate.a = 0.0
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(self, "modulate:a", 1.0, config.fade_seconds)


## The scene renders into a small viewport, one pixel per
## [member LoadingConfig.pixel_size] design px, then is blown up with nearest
## filtering and posterized: the prototype's pixel filter.
func _add_scene(scene: LoadingScene, entry: LoadingEntry) -> void:
	var px := maxi(config.pixel_size, 1)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(LoadingScene.DESIGN_SIZE / px)
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_view = LoadingSceneView.new()
	_view.scene = scene
	_view.scale = Vector2.ONE / px
	_view.drift = config.camera_drift
	_view.drift_seconds = config.camera_drift_seconds
	_view.push_in = config.camera_push_in
	_view.push_seconds = config.min_seconds
	var motions := config.motions.duplicate()
	if entry:
		motions.append_array(entry.extra_motions)
	_view.motions = motions
	_view.bokeh_float = config.bokeh_float
	if entry and entry.birds > 0:
		var birds := LoadingBirds.new()
		birds.count = entry.birds
		birds.band = entry.birds_band
		birds.color = config.bird_color
		birds.wingspan = config.bird_wingspan
		birds.stroke = config.bird_stroke
		birds.speed = config.bird_speed
		birds.flap_seconds = config.bird_flap_seconds
		birds.first_seconds = config.bird_first_seconds
		birds.gap_seconds = config.bird_gap_seconds
		_view.add_extra(birds, entry.birds_after_layer)
	_view.time = scene_time
	viewport.add_child(_view)

	var shown := TextureRect.new()
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.texture = viewport.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = PIXEL_SHADER
	mat.set_shader_parameter("levels", config.color_levels)
	mat.set_shader_parameter("dither", config.color_dither)
	shown.material = mat
	add_child(shown)


func _make_text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_bottom = -config.text_bottom
	var settings := LabelSettings.new()
	settings.font = PlayUi.display_font(800)
	settings.font_size = config.font_size
	settings.line_spacing = 0.0
	settings.font_color = JJPalette.WHITE
	settings.outline_size = config.text_outline
	settings.outline_color = config.text_ink
	settings.shadow_color = config.text_ink
	settings.shadow_size = config.text_outline
	settings.shadow_offset = Vector2(0, config.text_shadow_drop)
	label.label_settings = settings
	# Baloo 2's line box has room under the baseline that CSS line-height 1
	# does not; drop the label by it so the letters sit where the prototype's do.
	var font := settings.font
	label.offset_bottom += font.get_descent(config.font_size) * 0.5
	return label


func _make_bar(text: String) -> Panel:
	var size_px := config.bar_size
	var bar := Panel.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = -size_px.x * 0.5
	bar.offset_right = size_px.x * 0.5
	bar.offset_top = -config.bar_bottom - size_px.y
	bar.offset_bottom = -config.bar_bottom
	bar.add_theme_stylebox_override("panel", PlayUi.box(config.bar_back, config.bar_rim, config.bar_border, 0))
	bar.accessibility_name = text
	var inset := config.bar_border + config.bar_padding
	var n := maxi(config.bar_segments, 1)
	var inner := size_px - Vector2(inset, inset) * 2.0
	var seg_w := (inner.x - config.bar_gap * (n - 1)) / n
	for i in n:
		var seg := ColorRect.new()
		seg.color = config.bar_fill
		seg.position = Vector2(inset + i * (seg_w + config.bar_gap), inset)
		seg.size = Vector2(seg_w, inner.y)
		seg.visible = false
		bar.add_child(seg)
		_segments.append(seg)
	return bar


## Scanlines are 2 of every 4 design px, so the shader needs screen px per
## design px: the scene's cover scale times the window's stretch.
func _fit_crt() -> void:
	var cover := maxf(size.x / LoadingScene.DESIGN_SIZE.x, size.y / LoadingScene.DESIGN_SIZE.y)
	var stretch := get_global_transform_with_canvas().get_scale().y
	(_crt.material as ShaderMaterial).set_shader_parameter("design_scale", maxf(cover * stretch, 0.1))


func _start_music() -> void:
	if config.music == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = config.music
	_music.bus = GameSettings.MUSIC_BUS
	_music.volume_db = SILENT_DB
	add_child(_music)
	_music.play()
	var t := create_tween()
	t.tween_property(_music, "volume_db", config.music_volume_db, config.fade_seconds * 2.0)


func _process(delta: float) -> void:
	if _leaving:
		return
	_elapsed += delta
	var loaded := 1.0
	var still_loading := false
	if not target_scene_path.is_empty():
		var status := ResourceLoader.load_threaded_get_status(target_scene_path, _progress)
		still_loading = status == ResourceLoader.THREAD_LOAD_IN_PROGRESS
		loaded = float(_progress[0]) if still_loading and not _progress.is_empty() else 1.0
	_shown = lerpf(_shown, progress_of(_elapsed, config.min_seconds, loaded), minf(1.0, delta * 8.0))
	_light(LoadingConfig.lit_segments(_shown, _segments.size()))
	if _elapsed < config.min_seconds or still_loading:
		return
	_light(_segments.size())
	_leave()


func _light(count: int) -> void:
	for i in _segments.size():
		_segments[i].visible = i < count


func _leave() -> void:
	_leaving = true
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(self, "modulate:a", 0.0, config.fade_seconds)
	if _music:
		fade.parallel().tween_property(_music, "volume_db", SILENT_DB, config.fade_seconds)
	await fade.finished
	if _music:
		_music.stop()
		_music.stream = null
	if not target_scene_path.is_empty():
		var scene := ResourceLoader.load_threaded_get(target_scene_path) as PackedScene
		if scene:
			get_tree().change_scene_to_packed(scene)
			return
		push_error("LoadingScreen: could not load %s" % target_scene_path)
	finished.emit()
