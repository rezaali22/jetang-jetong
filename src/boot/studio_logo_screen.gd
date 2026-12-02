## Second screen: the RAH Creatives logo on cream, as in the clickable
## prototype. The mark rises into place, an orange line draws out under it,
## then "CREATIVES" fades in, all while the studio jingle plays.
class_name StudioLogoScreen
extends BootScreen

## The mark settles from this scale to 1 as it fades in.
const RISE_FROM_SCALE := 0.97
const RISE_SECONDS := 1.4
const LINE_DELAY := 0.5
const LINE_SECONDS := 1.1
const LINE_HEIGHT := 3.0
const TAGLINE_DELAY := 0.8
const TAGLINE_SECONDS := 1.0
const TAGLINE_SIZE := 22
## Letter spacing of the tagline, as a share of its font size (0.7em).
const TAGLINE_SPACING_EM := 0.7
## The sound's tail that overlaps the fade out.
const SOUND_TAIL_SECONDS := 0.7
## Text size when there is no logo texture.
const FALLBACK_FONT_SIZE := 72

var _mark: Control
var _line: ColorRect
var _tagline: Label


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = config.studio_background
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	center.add_child(column)

	_mark = _make_mark()
	column.add_child(_mark)

	# The line sits in a full-width slot so it can grow from the centre.
	var line_slot := Control.new()
	line_slot.custom_minimum_size = Vector2(config.studio_line_width, LINE_HEIGHT + 38.0)
	line_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(line_slot)
	_line = ColorRect.new()
	_line.color = config.studio_line_color
	_line.size = Vector2(0.0, LINE_HEIGHT)
	_line.position = Vector2(config.studio_line_width * 0.5, 20.0)
	line_slot.add_child(_line)

	_tagline = _make_tagline()
	column.add_child(_tagline)

	var sound_seconds := 0.0
	if config.studio_sound:
		sound_seconds = config.studio_sound.get_length()
	_play_audio(config.studio_sound, config.studio_sound_volume_db)
	_animate(maxf(config.studio_hold_seconds, sound_seconds - SOUND_TAIL_SECONDS))


func _make_mark() -> Control:
	if config.studio_logo == null:
		return make_label(config.studio_name, FALLBACK_FONT_SIZE, JJPalette.INK)
	var mark := TextureRect.new()
	mark.texture = config.studio_logo
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.custom_minimum_size = config.studio_logo_size
	mark.accessibility_name = config.studio_name
	return mark


func _make_tagline() -> Label:
	var label := Label.new()
	label.text = config.studio_tagline
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font := FontVariation.new()
	font.base_font = PlayUi.text_font(600)
	var spacing := roundi(TAGLINE_SIZE * TAGLINE_SPACING_EM)
	font.spacing_glyph = spacing
	var settings := LabelSettings.new()
	settings.font = font
	settings.font_size = TAGLINE_SIZE
	settings.font_color = config.studio_tagline_color
	label.label_settings = settings
	# Glyph spacing trails after the last letter; pad the left to match so the
	# word stays centred under the mark.
	var box := StyleBoxEmpty.new()
	box.content_margin_left = spacing
	label.add_theme_stylebox_override("normal", box)
	return label


func _animate(hold_seconds: float) -> void:
	var reduce_motion := DisplayServer.accessibility_should_reduce_animation() == 1
	_mark.resized.connect(func() -> void: _mark.pivot_offset = _mark.size * 0.5)
	_mark.pivot_offset = _mark.size * 0.5

	if reduce_motion:
		_line.size.x = config.studio_line_width
		_line.position.x = 0.0
	else:
		_mark.modulate.a = 0.0
		_mark.scale = Vector2.ONE * RISE_FROM_SCALE
		_tagline.modulate.a = 0.0
		var intro := create_tween().set_parallel()
		intro.tween_property(_mark, "modulate:a", 1.0, RISE_SECONDS) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro.tween_property(_mark, "scale", Vector2.ONE, RISE_SECONDS) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro.tween_property(_line, "size:x", config.studio_line_width, LINE_SECONDS) \
				.set_delay(LINE_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro.tween_property(_line, "position:x", 0.0, LINE_SECONDS) \
				.set_delay(LINE_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro.tween_property(_tagline, "modulate:a", 1.0, TAGLINE_SECONDS) \
				.set_delay(TAGLINE_DELAY)

	# The cream card is up at once, as in the prototype; only the way out fades.
	# The jingle is not faded: its last notes ring out under the fade.
	_tween = _eased_tween()
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(self, "modulate:a", 0.0, config.fade_seconds)
	_tween.tween_callback(_finish)


func _gui_input(event: InputEvent) -> void:
	if config.allow_skip and _is_tap(event) and _past_skip_guard():
		accept_event()
		_skip()
