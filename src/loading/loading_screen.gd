## Loading screen: a random background with its line ("Sabar ya...", or
## "Loading..." when the phone is not set to Indonesian).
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

const OUTLINE := 20

## Remembered across screens so the next pick differs from the last one.
static var _last_index: int = -1

var config: LoadingConfig
var target_scene_path: String = ""
## Injectable for tests; a fresh randomised one otherwise.
var rng: RandomNumberGenerator
## Phone language code ("id", "en", ...). Injectable for tests; read from the
## device otherwise.
var language: String = ""

var _elapsed: float = 0.0
var _leaving: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if language.is_empty():
		language = OS.get_locale_language()
	_build()
	if not target_scene_path.is_empty():
		ResourceLoader.load_threaded_request(target_scene_path)


## Picks a background index in [0, count): random, but never [param last]
## when there is more than one to choose from.
static func pick_index(count: int, last: int, random: RandomNumberGenerator) -> int:
	if count <= 1:
		return 0
	var i := random.randi_range(0, count - 2)
	return i + 1 if i >= last and last >= 0 else i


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
		_last_index = index
		var entry := config.entries[index]
		bg.texture = entry.background
		text = config.text_for(entry, language)
	add_child(bg)

	var bottom := _make_text(text, config.font_size)
	bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.anchor_left = 0.3
	bottom.anchor_right = 0.96
	bottom.anchor_top = 0.78
	bottom.anchor_bottom = 0.97
	add_child(bottom)

	for child in get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Fade in, then pop the line in and keep it bobbing.
	modulate.a = 0.0
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(self, "modulate:a", 1.0, config.fade_seconds)
	_pop_in(bottom, 0.3)


func _make_text(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.2
	var settings := LabelSettings.new()
	settings.font = font
	settings.font_size = font_size
	settings.font_color = JJPalette.WHITE
	settings.outline_size = OUTLINE
	settings.outline_color = JJPalette.INK
	settings.shadow_color = Color(JJPalette.INK, 0.6)
	settings.shadow_offset = Vector2(6, 8)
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


func _process(delta: float) -> void:
	if _leaving:
		return
	_elapsed += delta
	if _elapsed < config.min_seconds:
		return
	if not target_scene_path.is_empty():
		var status := ResourceLoader.load_threaded_get_status(target_scene_path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	_leave()


func _leave() -> void:
	_leaving = true
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(self, "modulate:a", 0.0, config.fade_seconds)
	await fade.finished
	if not target_scene_path.is_empty():
		var scene := ResourceLoader.load_threaded_get(target_scene_path) as PackedScene
		if scene:
			get_tree().change_scene_to_packed(scene)
			return
		push_error("LoadingScreen: could not load %s" % target_scene_path)
	finished.emit()
