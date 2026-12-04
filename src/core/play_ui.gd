## The look of the front screens (title buttons, onboarding, menu,
## settings, lobby), taken from the clickable prototype: lilac cards in a
## purple frame, an orange main action, Baloo 2 for headings and Open Sans
## for text, all over a purple sky with rays and temple silhouettes.
##
## Sizes are canvas pixels at the 1280x720 design size. Body text is a
## little larger than in the prototype so it stays readable on a phone.
##
## Static helpers only; the fonts are cached after first use.
##
## Example:
##   var card := PlayUi.card()
##   var go := PlayUi.button("UI_CONTINUE", PlayUi.Kind.PRIMARY)
##   go.pressed.connect(_on_continue)
class_name PlayUi
extends RefCounted

enum Kind {
	## Orange, white text, purple shadow: the one main action.
	PRIMARY,
	## White with a thin lilac border: side actions ("Salin kode").
	SECONDARY,
	## White on a coloured card, text in [member Button.text] colour set by caller.
	ON_COLOR,
	## White with a thick dark-purple border ("Kelola akun").
	OUTLINE,
}

const BG := Color("2a1650")
const RAYS := Color("341a63")
const PURPLE := Color("7b2cbf")
const PURPLE_LIGHT := Color("9d4edd")
const PURPLE_DEEP := Color("3c1361")
## The thick frame around cards.
const FRAME := Color("8e5bd0")
const ORANGE := Color("f06f0e")
## Button orange: white text on it passes WCAG AA (4.6:1).
const ORANGE_DARK := Color("c2510a")
const CARD := Color("f7f3fd")
const INK := Color("1d1035")
## Secondary text on the card colour (9:1).
const MUTED := Color("4a3a6b")
const LINE := Color("cfc6e2")
## Background of segmented controls, setting rows and slider tracks.
const TRACK := Color("eee9f7")
const DOT_OFF := Color("d6ccea")
const DISABLED_BG := Color("e2daf0")
## Text on [constant DISABLED_BG] (4.5:1).
const DISABLED_TEXT := Color("6e6290")
const YELLOW := Color("ffc93c")
const TEAL := Color("2ec4b6")
## The Lawan Bot card and its button text: white on it passes AA (4.7:1).
const TEAL_DARK := Color("128277")
const GREEN := Color("1e7b34")
const RED := Color("c62828")
## Small text on the dark sky.
const ON_DARK_MUTED := Color("c9b8ee")
const WHITE := Color("ffffff")
## Veil between the sky and a card, so the card reads first.
const DIM := Color(0.078, 0.031, 0.157, 0.45)
## Avatar colours, in roster order.
const AVATAR_COLORS: Array[Color] = [
	Color("f06f0e"), Color("2ec4b6"), Color("ffc93c"), Color("e63946"),
	Color("7b2cbf"), Color("3e8fe0"), Color("ff7eb6"), Color("5bba47"),
]

const FONT_DISPLAY_PATH := "res://assets/fonts/Baloo2-Variable.ttf"
const FONT_TEXT_PATH := "res://assets/fonts/OpenSans-Variable.ttf"

const FONT_BODY := 18
const FONT_SMALL := 16
const FONT_BUTTON := 24
const FONT_TITLE := 38
## Touch targets: 56 px is about 5.8 mm on a 6.5" landscape phone.
const TAP := 56
const RADIUS := 16
## Round back/close buttons, and their gap from a card's inner edge.
const CORNER_BUTTON := 48
const CORNER_INSET := 16

static var _fonts: Dictionary = {}


## Baloo 2 at [param weight] (400 to 800), for headings and buttons.
static func display_font(weight: int = 800) -> FontVariation:
	return _font(FONT_DISPLAY_PATH, weight)


## Open Sans at [param weight] (300 to 800), for body text.
static func text_font(weight: int = 700) -> FontVariation:
	return _font(FONT_TEXT_PATH, weight)


static func _font(path: String, weight: int) -> FontVariation:
	var key := "%s@%d" % [path, weight]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load(path)
		var ts := TextServerManager.get_primary_interface()
		f.variation_opentype = {ts.name_to_tag("wght"): weight}
		_fonts[key] = f
	return _fonts[key]


## A rounded box with an optional hard shadow underneath.
static func box(bg: Color, border: Color = Color(0, 0, 0, 0), border_width: int = 0,
		radius: int = RADIUS, shadow: Vector2 = Vector2.ZERO, shadow_color: Color = PURPLE_DEEP) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.anti_aliasing = true
	if shadow != Vector2.ZERO:
		s.shadow_color = shadow_color
		s.shadow_size = 1
		s.shadow_offset = shadow
	return s


## Sets all four content margins of [param s].
static func pad(s: StyleBox, h: float, v: float) -> StyleBox:
	s.content_margin_left = h
	s.content_margin_right = h
	s.content_margin_top = v
	s.content_margin_bottom = v
	return s


## The keyboard-focus ring: a purple outline with a gap around the control.
static func focus_ring(radius: int = RADIUS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = PURPLE
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius + 5)
	s.set_expand_margin_all(5)
	s.anti_aliasing = true
	return s


## The lilac card in a purple frame that holds a screen's content.
static func card(bg: Color = CARD, frame: Color = FRAME) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", pad(box(bg, frame, 6, 28, Vector2(0, 12)), 40, 30))
	return c


## A label in Open Sans. Player-typed text should pass
## [param translate] false so it is never looked up as a key.
## [param wrap] breaks long text into lines; use it only where a container
## gives the label its width (a VBox), never in a row, where it would
## shrink to one letter per line.
static func label(text: String, font_size: int = FONT_BODY, color: Color = INK,
		weight: int = 600, translate: bool = true, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_override("font", text_font(weight))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if not translate:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## A heading in Baloo 2.
static func heading(text: String, font_size: int = FONT_TITLE, color: Color = INK) -> Label:
	var l := label(text, font_size, color)
	l.add_theme_font_override("font", display_font(800))
	return l


## A small section heading in purple ("Suara", "Pengaturan room").
static func section(text: String) -> Label:
	return heading(text, 22, PURPLE)


## A push button in one of the [enum Kind] looks, with press feedback.
static func button(text: String, kind: Kind = Kind.PRIMARY, height: int = TAP) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	style_button(b, kind)
	JJUi.press_feedback(b)
	return b


## Applies a [enum Kind] look to [param b].
static func style_button(b: Button, kind: Kind) -> void:
	var bg := ORANGE_DARK
	var hover := Color("d65a0c")
	var border := Color(0, 0, 0, 0)
	var border_w := 0
	var text := WHITE
	var shadow := Vector2(0, 5)
	var font := display_font(800)
	var font_size := FONT_BUTTON
	match kind:
		Kind.SECONDARY:
			bg = WHITE
			hover = TRACK
			border = LINE
			border_w = 2
			text = INK
			shadow = Vector2.ZERO
			font = text_font(700)
			font_size = FONT_SMALL
		Kind.ON_COLOR:
			bg = WHITE
			hover = Color("fff4ea")
			text = ORANGE_DARK
		Kind.OUTLINE:
			bg = WHITE
			hover = TRACK
			border = PURPLE_DEEP
			border_w = 3
			text = PURPLE_DEEP
			shadow = Vector2.ZERO
			font = text_font(700)
			font_size = FONT_BODY
	var normal := pad(box(bg, border, border_w, RADIUS, shadow), 20, 6)
	var hovered := pad(box(hover, border, border_w, RADIUS, shadow), 20, 6)
	# Pressed: the shadow shrinks, so the button looks pushed in.
	var pressed := pad(box(hover, border, border_w, RADIUS, shadow * 0.3), 20, 6)
	var disabled := pad(box(DISABLED_BG, Color(0, 0, 0, 0), 0, RADIUS), 20, 6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hovered)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", focus_ring())
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	set_button_text_color(b, text)
	b.add_theme_color_override("font_disabled_color", DISABLED_TEXT)
	b.add_theme_constant_override("h_separation", 10)


## Sets every non-disabled text colour of [param b].
static func set_button_text_color(b: Button, color: Color) -> void:
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, color)


## An underlined text link ("Kembalikan ke default", "Keluar room").
static func link(text: String, color: Color = MUTED, font_size: int = FONT_SMALL) -> LinkButton:
	var l := LinkButton.new()
	l.text = text
	l.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	l.focus_mode = Control.FOCUS_ALL
	l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	l.custom_minimum_size = Vector2(0, 44)
	l.add_theme_font_override("font", text_font(700))
	l.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		l.add_theme_color_override(c, color)
	l.add_theme_stylebox_override("focus", focus_ring(6))
	return l


## A toggle chip (decades, years): white when off, orange when chosen.
static func chip(text: String, height: int = 52) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_font_override("font", text_font(700))
	b.add_theme_font_size_override("font_size", FONT_BODY)
	var off := pad(box(WHITE, LINE, 2, 12), 4, 4)
	var hover := pad(box(WHITE, PURPLE_LIGHT, 2, 12), 4, 4)
	var on := pad(box(ORANGE_DARK, Color(0, 0, 0, 0), 0, 12), 4, 4)
	var disabled := pad(box(Color(WHITE, 0.5), Color(LINE, 0.5), 2, 12), 4, 4)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", focus_ring(12))
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(c, INK)
	b.add_theme_color_override("font_pressed_color", WHITE)
	b.add_theme_color_override("font_hover_pressed_color", WHITE)
	b.add_theme_color_override("font_disabled_color", DISABLED_TEXT)
	JJUi.press_feedback(b)
	return b


## A text field: white, lilac border, purple when focused.
static func field(placeholder: String = "") -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = placeholder
	f.custom_minimum_size = Vector2(0, TAP)
	f.caret_blink = true
	f.emoji_menu_enabled = false
	f.add_theme_font_override("font", text_font(700))
	f.add_theme_font_size_override("font_size", 22)
	f.add_theme_color_override("font_color", INK)
	f.add_theme_color_override("font_placeholder_color", Color("6e6290"))
	f.add_theme_color_override("caret_color", PURPLE)
	f.add_theme_color_override("selection_color", Color(PURPLE_LIGHT, 0.35))
	f.add_theme_constant_override("caret_width", 3)
	set_field_error(f, false)
	return f


## Switches a field's border between normal and error red.
static func set_field_error(f: LineEdit, has_error: bool) -> void:
	var normal := pad(box(WHITE, RED if has_error else LINE, 2, 14), 16, 4)
	var focus := pad(box(WHITE, RED if has_error else PURPLE, 3, 14), 16, 4)
	f.add_theme_stylebox_override("normal", normal)
	f.add_theme_stylebox_override("focus", focus)
	f.add_theme_stylebox_override("read_only", normal)


## A square button in the purple "sticker" look holding a drawn icon
## (title bar, menu bar). [param label_key] names it for screen readers.
static func icon_button(icon: PlayIcon.Kind, label_key: String, side: int = TAP) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(side, side)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = label_key
	b.accessibility_name = TranslationServer.translate(label_key)
	var normal := box(PURPLE, PURPLE_DEEP, 4, RADIUS, Vector2(0, 5))
	var hover := box(PURPLE_LIGHT, PURPLE_DEEP, 4, RADIUS, Vector2(0, 5))
	var pressed := box(PURPLE_LIGHT, PURPLE_DEEP, 4, RADIUS, Vector2(0, 2))
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("focus", focus_ring())
	add_icon(b, icon, WHITE, 0.24)
	JJUi.press_feedback(b)
	return b


## A bare chevron that goes back (top left of a card).
## A round corner button for back or close: a pale lilac circle with the
## icon in button orange (4.2:1 on the circle, above the 3:1 for icons).
## Same size everywhere so the X in Settings, the chevron on Kelola Akun
## and the lobby's back read as one family. Place it [constant CORNER_INSET]
## from the card's inner edges.
static func back_button(label_key: String = "UI_BACK", icon: PlayIcon.Kind = PlayIcon.Kind.BACK) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CORNER_BUTTON, CORNER_BUTTON)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = label_key
	b.accessibility_name = TranslationServer.translate(label_key)
	b.add_theme_stylebox_override("normal", box(TRACK, Color(0, 0, 0, 0), 0, 999))
	b.add_theme_stylebox_override("hover", box(DISABLED_BG, Color(0, 0, 0, 0), 0, 999))
	b.add_theme_stylebox_override("pressed", box(DISABLED_BG, Color(0, 0, 0, 0), 0, 999))
	b.add_theme_stylebox_override("hover_pressed", box(DISABLED_BG, Color(0, 0, 0, 0), 0, 999))
	b.add_theme_stylebox_override("focus", focus_ring(999))
	# A 30 px icon box: the X spans 15 px, the chevron 14 x 18.
	add_icon(b, icon, ORANGE_DARK, 0.1875)
	JJUi.press_feedback(b)
	return b


## The prototype's 1280x720 layout, centred: on a tall tablet or a long
## phone the title, card and footer stay together in the middle.
static func make_stage(parent: Control) -> Control:
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_CENTER)
	stage.offset_left = -640
	stage.offset_right = 640
	stage.offset_top = -360
	stage.offset_bottom = 360
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage)
	return stage


## Shrinks [param label]'s text size until the text fits [param max_width]
## (not below [param min_size]); a name still too long ends in "...".
## Sets the label's minimum width to the result, so rows and chips can size
## to it before it is drawn. For player names in fixed spaces.
static func fit_text(label: Label, max_width: float, min_size: int) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	while width > max_width and font_size > min_size:
		font_size -= 1
		width = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.custom_minimum_size.x = ceilf(minf(width, max_width))


## Puts a [PlayIcon] inside [param c], inset by [param inset] of its size.
static func add_icon(c: Control, kind: PlayIcon.Kind, color: Color, inset: float = 0.2) -> PlayIcon:
	var icon := PlayIcon.new(kind, color)
	icon.anchor_left = inset
	icon.anchor_top = inset
	icon.anchor_right = 1.0 - inset
	icon.anchor_bottom = 1.0 - inset
	c.add_child(icon)
	return icon


## A small rounded tag ("2–8 players", "Host").
static func tag(text: String, bg: Color, fg: Color, font_size: int = 14, border: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pad(box(bg, border, 2 if border.a > 0 else 0, 999), 12, 2))
	var l := label(text, font_size, fg, 700)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## The "step 1 of 2" dots: the current step is a long orange pill.
static func step_dots(index: int, count: int, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.accessibility_name = label_text
	for i in count:
		var dot := Panel.new()
		var on := i == index
		dot.custom_minimum_size = Vector2(30 if on else 10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", box(ORANGE if on else DOT_OFF, Color(0, 0, 0, 0), 0, 999))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
	return row


## A volume slider: orange fill, white knob with an orange ring.
static func slider() -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 100.0
	s.step = 1.0
	s.custom_minimum_size = Vector2(0, 44)
	s.focus_mode = Control.FOCUS_ALL
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var track := box(DISABLED_BG, Color(0, 0, 0, 0), 0, 999)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := box(ORANGE, Color(0, 0, 0, 0), 0, 999)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_stylebox_override("focus", focus_ring(999))
	var knob := _knob_texture(28, false)
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", _knob_texture(28, true))
	s.add_theme_icon_override("grabber_disabled", knob)
	return s


## Draws a dashed rounded outline of [param rect] on [param ci] (call from
## its [method CanvasItem._draw]). Used for open seats and the danger zone.
static func draw_dashed_rect(ci: CanvasItem, rect: Rect2, color: Color, width: float = 2.0,
		radius: float = 12.0, dash: float = 7.0, gap: float = 5.0) -> void:
	var r := rect.grow(-width * 0.5)
	var edges := [
		[r.position + Vector2(radius, 0), Vector2(r.end.x - radius, r.position.y)],
		[Vector2(r.end.x, r.position.y + radius), r.end - Vector2(0, radius)],
		[r.end - Vector2(radius, 0), Vector2(r.position.x + radius, r.end.y)],
		[Vector2(r.position.x, r.end.y - radius), r.position + Vector2(0, radius)],
	]
	for e in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var length := a.distance_to(b)
		if length <= 0.0:
			continue
		var dir := (b - a) / length
		var t := 0.0
		while t < length:
			ci.draw_line(a + dir * t, a + dir * minf(t + dash, length), color, width, true)
			t += dash + gap
	ci.draw_arc(r.position + Vector2(radius, radius), radius, PI, PI * 1.5, 8, color, width, true)
	ci.draw_arc(Vector2(r.end.x - radius, r.position.y + radius), radius, -PI * 0.5, 0.0, 8, color, width, true)
	ci.draw_arc(r.end - Vector2(radius, radius), radius, 0.0, PI * 0.5, 8, color, width, true)
	ci.draw_arc(Vector2(r.position.x + radius, r.end.y - radius), radius, PI * 0.5, PI, 8, color, width, true)


static var _knobs: Dictionary = {}


## A round slider knob drawn into a texture: white centre, 4 px orange
## ring and a 3 px dark-purple shadow underneath, as in the prototype.
static func _knob_texture(side: int, highlight: bool) -> Texture2D:
	var key := "%d%s" % [side, highlight]
	if _knobs.has(key):
		return _knobs[key]
	var drop := 3
	var img := Image.create_empty(side, side + drop * 2, false, Image.FORMAT_RGBA8)
	# Centred with room for the shadow below and the same above, so the
	# knob stays centred on the track.
	var c := Vector2(side * 0.5, side * 0.5 + drop)
	var r := side * 0.5 - 0.5
	var ring := 4.0
	var inner := WHITE if not highlight else Color("fff0e3")
	for y in side + drop * 2:
		for x in side:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var col: Color
			if d <= r + 0.5:
				col = ORANGE if d > r - ring else inner
				col.a = clampf(r - d + 0.5, 0.0, 1.0)
				if col.a < 1.0:
					var sh := clampf(r - p.distance_to(c + Vector2(0, drop)) + 0.5, 0.0, 1.0)
					col = Color(PURPLE_DEEP, sh).blend(col)
			else:
				col = Color(PURPLE_DEEP, clampf(r - p.distance_to(c + Vector2(0, drop)) + 0.5, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_knobs[key] = tex
	return tex
