## The game's menu look, shared by every screen with buttons and fields.
##
## The motif is the logo's lettering: a white "sticker" with a thick ink
## outline and a hard ink shadow underneath. Pressable things (cards, buttons)
## get the shadow so they read as raised; fields are flat because they are
## holes you type into. Yellow is the one accent: the main action and the
## current choice. Red and teal from the logo fail contrast as text on white,
## so error and success text use darker shades of them.
##
## Static helpers only, no state.
##
## Example:
##   var card := JJUi.card()
##   var go := JJUi.button(tr("AUTH_PROFILE_SUBMIT"), JJUi.Kind.PRIMARY)
##   go.pressed.connect(_on_go)
##   card.add_child(go)
class_name JJUi
extends RefCounted

enum Kind { PRIMARY, SECONDARY, GOOGLE, APPLE, LINK, DANGER }

## Ink outline on cards and main buttons.
const OUTLINE := 5
const RADIUS_CARD := 30
const RADIUS_CONTROL := 18
## Hard shadow under raised things (one pixel of blur keeps the edge crisp).
const SHADOW := Vector2(0, 7)
## Touch targets: 72 canvas px is about 7.5 mm on a 6.5" phone in landscape,
## above the 48 dp guideline.
const TAP_HEIGHT := 72
const FIELD_HEIGHT := 66

## Secondary text on white (7:1 against white).
const TEXT_MUTED := Color("4d4770")
## Error text on white; the logo red is too light for text.
const ERROR_TEXT := Color("b3261e")
## Success text on white; the logo teal is too light for text.
const SUCCESS_TEXT := Color("0b6b62")
const FIELD_BG := Color("f3f1fb")
const CHIP_BG := Color("ece9f8")
const ERROR_BG := Color("fde7e4")
const NOTE_BG := Color("fff4d1")
## Google's light-theme button colours (branding guidelines).
const GOOGLE_STROKE := Color("747775")
const GOOGLE_TEXT := Color("1f1f1f")

const FONT_BODY := 22
const FONT_BUTTON := 24
const FONT_TITLE := 40

static var _bold: FontVariation
static var _heavy: FontVariation


## The fallback font made bold, for buttons and labels that must stand out.
static func bold_font() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.8
	return _bold


## The fallback font made extra bold, for titles (same weight as the
## loading screen's line).
static func heavy_font() -> FontVariation:
	if _heavy == null:
		_heavy = FontVariation.new()
		_heavy.base_font = ThemeDB.fallback_font
		_heavy.variation_embolden = 1.2
	return _heavy


## True when the phone asks for less motion; screens skip decorative motion.
## The engine answers 1 (yes), 0 (no) or -1 (unknown); unknown keeps motion.
static func reduce_motion() -> bool:
	return DisplayServer.accessibility_should_reduce_animation() == 1


## A rounded box. [param shadow] of zero draws no shadow.
static func box(bg: Color, border: Color = JJPalette.INK, border_width: int = OUTLINE,
		radius: int = RADIUS_CONTROL, shadow: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.anti_aliasing = true
	if shadow != Vector2.ZERO:
		s.shadow_color = JJPalette.INK
		s.shadow_size = 1
		s.shadow_offset = shadow
	return s


## The keyboard-focus ring: a second ink outline with a gap around the
## control, so it never looks like the control's own border.
static func focus_ring(radius: int = RADIUS_CONTROL) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = JJPalette.INK
	s.set_border_width_all(4)
	s.set_corner_radius_all(radius + 8)
	s.set_expand_margin_all(8)
	s.anti_aliasing = true
	return s


## The white sticker card that holds a screen's form.
static func card() -> PanelContainer:
	var c := PanelContainer.new()
	var s := box(JJPalette.WHITE, JJPalette.INK, 6, RADIUS_CARD, Vector2(0, 12))
	s.content_margin_left = 34
	s.content_margin_right = 34
	s.content_margin_top = 28
	s.content_margin_bottom = 30
	c.add_theme_stylebox_override("panel", s)
	return c


## A label; [param bold] picks the bold font.
static func label(text: String, font_size: int = FONT_BODY, color: Color = JJPalette.INK,
		bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	return l


## A screen title in the heavy font.
static func title(text: String, font_size: int = FONT_TITLE) -> Label:
	var l := label(text, font_size, JJPalette.INK)
	l.add_theme_font_override("font", heavy_font())
	return l


## A button in one of the [enum Kind] looks, with press feedback.
static func button(text: String, kind: Kind = Kind.PRIMARY, height: int = TAP_HEIGHT) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# No wrapping: a button sized to its text would shrink to nothing and
	# wrap every letter. The card is wide enough for every label.
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.add_theme_font_override("font", bold_font())
	b.add_theme_font_size_override("font_size", FONT_BUTTON)
	style_button(b, kind)
	press_feedback(b)
	return b


## Applies a [enum Kind] look to [param b] (also used for toggles and chips).
static func style_button(b: Button, kind: Kind) -> void:
	var bg := JJPalette.YELLOW
	var hover := Color("ffd65e")
	var border := JJPalette.INK
	var border_w := OUTLINE
	var text := JJPalette.INK
	var shadow := SHADOW
	var radius := RADIUS_CONTROL
	match kind:
		Kind.SECONDARY:
			# Lighter than the main action: thinner outline, lower shadow.
			bg = JJPalette.WHITE
			hover = FIELD_BG
			border_w = 3
			shadow = Vector2(0, 4)
		Kind.GOOGLE:
			bg = JJPalette.WHITE
			hover = Color("f2f2f2")
			border = GOOGLE_STROKE
			border_w = 2
			text = GOOGLE_TEXT
			shadow = Vector2.ZERO
		Kind.APPLE:
			bg = JJPalette.BLACK
			hover = Color("262626")
			border = JJPalette.BLACK
			border_w = 2
			text = JJPalette.WHITE
			shadow = Vector2.ZERO
		Kind.LINK:
			bg = Color(1, 1, 1, 0)
			hover = CHIP_BG
			border = Color(1, 1, 1, 0)
			border_w = 0
			shadow = Vector2.ZERO
			# Square corners keep the underline straight.
			radius = 0
		Kind.DANGER:
			bg = JJPalette.RED
			hover = Color("ff6a5c")
	var normal := box(bg, border, border_w, radius, shadow)
	var hovered := box(hover, border, border_w, radius, shadow)
	# Pressed: the shadow shrinks, so the button looks pushed into the card.
	var pressed := box(hover, border, border_w, radius, shadow * 0.3)
	var disabled := box(CHIP_BG, Color(JJPalette.INK, 0.25), maxi(border_w, 2), radius)
	if kind == Kind.LINK:
		# A link reads as text with a thick teal underline, not as a box.
		normal.border_color = JJPalette.TEAL
		normal.border_width_bottom = 4
		hovered.border_color = JJPalette.TEAL
		hovered.border_width_bottom = 4
		pressed.border_color = JJPalette.TEAL
		pressed.border_width_bottom = 4
		disabled = box(Color(1, 1, 1, 0), Color(1, 1, 1, 0), 0)
	for s in [normal, hovered, pressed, disabled]:
		s.content_margin_left = 22
		s.content_margin_right = 22
		s.content_margin_top = 8
		s.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hovered)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", focus_ring())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, text)
	b.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	b.add_theme_constant_override("icon_max_width", 34)
	b.add_theme_constant_override("h_separation", 14)


## Recolours a [constant Kind.LINK] button's text and underline (e.g. the
## error red for a destructive link).
static func tint_link(b: Button, color: Color) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := b.get_theme_stylebox(state) as StyleBoxFlat
		if s:
			s.border_color = color
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, color)


## A toggle chip (decades, years, tabs): pale when off, yellow when chosen.
static func chip(text: String, height: int = TAP_HEIGHT) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", bold_font())
	b.add_theme_font_size_override("font_size", 21)
	var off := box(CHIP_BG, Color(JJPalette.INK, 0.35), 3)
	var hover := box(JJPalette.WHITE, JJPalette.INK, 3)
	var on := box(JJPalette.YELLOW, JJPalette.INK, OUTLINE, RADIUS_CONTROL, Vector2(0, 4))
	var disabled := box(Color(CHIP_BG, 0.5), Color(JJPalette.INK, 0.12), 2)
	for s in [off, hover, on, disabled]:
		s.content_margin_left = 4
		s.content_margin_right = 4
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", focus_ring())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, JJPalette.INK)
	b.add_theme_color_override("font_disabled_color", Color(JJPalette.INK, 0.3))
	press_feedback(b)
	return b


## A text field. [param keyboard] is a [enum LineEdit.VirtualKeyboardType].
static func field(placeholder: String, keyboard: LineEdit.VirtualKeyboardType = LineEdit.KEYBOARD_TYPE_DEFAULT) -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = placeholder
	f.virtual_keyboard_type = keyboard
	f.custom_minimum_size = Vector2(0, FIELD_HEIGHT)
	f.caret_blink = true
	f.emoji_menu_enabled = false
	f.add_theme_font_size_override("font_size", FONT_BUTTON)
	f.add_theme_color_override("font_color", JJPalette.INK)
	# 5.4:1 on the field background (WCAG AA for normal text).
	f.add_theme_color_override("font_placeholder_color", Color("645e85"))
	f.add_theme_color_override("caret_color", JJPalette.INK)
	f.add_theme_color_override("selection_color", Color(JJPalette.YELLOW, 0.6))
	f.add_theme_color_override("font_selected_color", JJPalette.INK)
	f.add_theme_color_override("font_uneditable_color", TEXT_MUTED)
	f.add_theme_constant_override("caret_width", 3)
	set_field_error(f, false)
	return f


## Switches a field's border between normal and error red.
static func set_field_error(f: LineEdit, has_error: bool) -> void:
	var border := ERROR_TEXT if has_error else Color(JJPalette.INK, 0.4)
	var normal := box(FIELD_BG, border, 3)
	var focus := box(JJPalette.WHITE, ERROR_TEXT if has_error else JJPalette.INK, 4)
	for s in [normal, focus]:
		s.content_margin_left = 20
		s.content_margin_right = 20
	f.add_theme_stylebox_override("normal", normal)
	f.add_theme_stylebox_override("focus", focus)
	f.add_theme_stylebox_override("read_only", normal)


## A small coloured note box (warnings, child notice, errors).
static func note(text: String, bg: Color, color: Color = JJPalette.INK) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(bg, Color(JJPalette.INK, 0.2), 2, 14)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", s)
	var l := label(text, 20, color)
	l.name = "Text"
	p.add_child(l)
	return p


## Squashes [param c] while pressed and springs it back on release, so a
## tap is felt even before the action answers. Uses the 4.7 offset
## transform, which containers do not reset.
static func press_feedback(c: BaseButton) -> void:
	c.offset_transform_enabled = true
	c.button_down.connect(func() -> void:
		if not c.disabled:
			_tween_scale(c, Vector2(0.95, 0.95), 0.06))
	c.button_up.connect(func() -> void:
		var t := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "offset_transform_scale", Vector2.ONE, 0.22))


## A quick sideways shake: "no, look here". Skipped under reduced motion;
## the error text and red border still say it.
static func shake(c: Control) -> void:
	if reduce_motion():
		return
	c.offset_transform_enabled = true
	var t := c.create_tween()
	for x in [-14.0, 12.0, -8.0, 5.0, 0.0]:
		t.tween_property(c, "offset_transform_position:x", x, 0.05)


## A pop from small to full size: "this just appeared".
static func pop(c: Control, from: float = 0.6, seconds: float = 0.3) -> void:
	c.offset_transform_enabled = true
	if reduce_motion():
		c.offset_transform_scale = Vector2.ONE
		return
	c.offset_transform_scale = Vector2(from, from)
	var t := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "offset_transform_scale", Vector2.ONE, seconds)


static func _tween_scale(c: Control, to: Vector2, seconds: float) -> void:
	var t := c.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "offset_transform_scale", to, seconds)
