## Loading screen, as in the clickable prototype: a random scene with its
## line ("Udah otw...", "Already on my way..." in English) in big outlined
## Baloo 2 at the bottom right, an orange progress bar under it, and the
## lofi loading theme playing.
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

## The prototype's outline and shadow ink.
const INK := Color("1b1340")
## Text: 12 px stroke, 7 px drop, 48 px from the right, 74 px from the bottom.
const OUTLINE := 12
const SHADOW_DROP := 7
const TEXT_RIGHT := 48.0
const TEXT_BOTTOM := 74.0
## Baloo 2's line box is taller than the prototype's line-height 1; this
## moves the label down so the letters sit where the prototype puts them.
const TEXT_BASELINE_FIX := 40.0
## Progress bar: 360 x 18, 52 px from the right, 36 px from the bottom.
const BAR_SIZE := Vector2(360, 18)
const BAR_RIGHT := 52.0
const BAR_BOTTOM := 36.0
const BAR_BORDER := 3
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

var _elapsed: float = 0.0
var _leaving: bool = false
var _fill: Panel
var _shown: float = 0.0
var _music: AudioStreamPlayer
var _progress := []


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
	var black := ColorRect.new()
	black.color = JJPalette.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var text := config.text_default
	if not config.entries.is_empty():
		var index := pick_index(config.entries.size(), _last_index, rng)
		if force_index >= 0:
			index = clampi(force_index, 0, config.entries.size() - 1)
		_last_index = index
		var entry := config.entries[index]
		bg.texture = entry.background
		text = config.text_for(entry, language)
	add_child(bg)

	var line := _make_text(text, config.font_size)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	line.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	line.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	line.offset_right = -TEXT_RIGHT
	line.offset_bottom = -TEXT_BOTTOM + TEXT_BASELINE_FIX
	add_child(line)

	var bar := Panel.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.offset_left = -BAR_RIGHT - BAR_SIZE.x
	bar.offset_right = -BAR_RIGHT
	bar.offset_top = -BAR_BOTTOM - BAR_SIZE.y
	bar.offset_bottom = -BAR_BOTTOM
	bar.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	bar.add_theme_stylebox_override("panel", PlayUi.box(PlayUi.PURPLE_DEEP, Color(0, 0, 0, 0), 0, 999))
	bar.accessibility_name = text
	add_child(bar)
	_fill = Panel.new()
	_fill.position = Vector2.ZERO
	_fill.size = Vector2(0, BAR_SIZE.y)
	_fill.add_theme_stylebox_override("panel", PlayUi.box(PlayUi.ORANGE, Color(0, 0, 0, 0), 0, 0))
	bar.add_child(_fill)
	# The white rim goes on top, so the fill never covers it.
	var rim := Panel.new()
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var rim_box := PlayUi.box(Color(0, 0, 0, 0), PlayUi.WHITE, BAR_BORDER, 999)
	rim_box.draw_center = false
	rim.add_theme_stylebox_override("panel", rim_box)
	bar.add_child(rim)

	for child in find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	modulate.a = 0.0
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(self, "modulate:a", 1.0, config.fade_seconds)
	_pop_in(line, 0.3)


func _make_text(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var settings := LabelSettings.new()
	settings.font = PlayUi.display_font(800)
	settings.font_size = font_size
	settings.line_spacing = 0.0
	settings.font_color = JJPalette.WHITE
	settings.outline_size = OUTLINE
	settings.outline_color = INK
	settings.shadow_color = INK
	settings.shadow_size = OUTLINE
	settings.shadow_offset = Vector2(0, SHADOW_DROP)
	label.label_settings = settings
	label.resized.connect(func() -> void: label.pivot_offset = label.size * Vector2(0.85, 0.5))
	return label


func _pop_in(label: Label, delay: float) -> void:
	label.scale = Vector2(0.2, 0.2)
	label.modulate.a = 0.0
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(delay)
	t.tween_property(label, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(label, "scale", Vector2.ONE, 0.35)
	t.tween_callback(func() -> void:
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(label, "scale", Vector2(1.04, 1.04), 0.5)
		bob.tween_property(label, "scale", Vector2.ONE, 0.5))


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
	_fill.size.x = BAR_SIZE.x * _shown
	if _elapsed < config.min_seconds or still_loading:
		return
	_fill.size.x = BAR_SIZE.x
	_leave()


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
