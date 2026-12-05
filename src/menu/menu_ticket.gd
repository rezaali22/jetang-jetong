## A mode card on the menu drawn as a night-market entry ticket ("Karcis
## Masuk"), from the clickable prototype: a coloured ticket with notched
## corners and a hard ink shadow, a cream panel inside a dotted border with
## a moving picture ([TicketIcon]), the mode's name, a line about it and who
## the ticket is good for; below a dashed perforation, the stub with the
## buttons, and a scissors mark on the tear line.
##
## Pressing a button cuts the stub off: the scissors run along the
## perforation, snipping, while the cut end sags; then the scissors slip
## away and the stub drops, swinging and fading. The button's action
## starts while it falls, and the stub and scissors are back a moment
## later. Under reduced
## motion the stub and scissors only fade.
##
## Shapes are the prototype's 360x480 coordinates.
##
## Example:
##   var ticket := MenuTicket.new(PlayUi.ORANGE, PlayUi.ORANGE_DARK, "000127",
##           TicketIcon.Kind.SOLO, "UI_MENU_SOLO", "UI_MENU_SOLO_BODY", "UI_MENU_TICKET_SOLO")
##   var start := ticket.add_button("UI_MENU_START")
##   start.pressed.connect(func() -> void: ticket.tear(_start_solo))
class_name MenuTicket
extends Control

const SIZE := Vector2(360, 480)
## Where the stub begins: the perforation.
const STUB_Y := 350.0
const INK := Color("3c1361")
const PAPER := Color("fff4e0")
const BODY_TEXT := Color("4a2a6b")
const OUTLINE := 5.0
## The hard shadow under the whole ticket.
const SHADOW_DROP := 10.0
## The ticket's outline above the perforation and the stub's below, from
## the prototype's SVG paths (rounded notches at the corners and the tear).
const TOP_PATH := "360,18 356.5,17.7 353.1,16.6 350,15 347.3,12.7 345,10 343.4,6.9 342.3,3.5 342,0 18,0 17.7,3.5 16.6,6.9 15,10 12.7,12.7 10,15 6.9,16.6 3.5,17.7 0,18 0,334 5.6,335 8.4,336.4 10.9,338.3 13,340.7 14.6,343.4 16,349 344,349 345.4,343.4 347,340.7 349.1,338.3 351.6,336.4 354.4,335 360,334"
const STUB_PATH := "360,366 356.9,365.7 353.9,364.8 349.1,361.7 347,359.3 345.4,356.6 344,351 16,351 14.6,356.6 13,359.3 10.9,361.7 6.1,364.8 3.1,365.7 0,366 0,462 3.5,462.3 6.9,463.4 10,465 12.7,467.3 15,470 16.6,473.1 17.7,476.5 18,480 342,480 342.3,476.5 343.4,473.1 345,470 347.3,467.3 350,465 353.1,463.4 356.5,462.3 360,462"

## Cutting: the scissors run along the perforation from
## [constant CUT_FROM_X] to [constant CUT_TO_X], snipping
## [constant CUT_SNIPS] times; the cut end of the stub sags as they go,
## hanging from the corner not yet cut ([constant STUB_PIVOT]).
const CUT_TIME := 0.26
const CUT_FROM_X := 26.0
const CUT_TO_X := 310.0
const CUT_SNIPS := 3.0
const CUT_SAG_DEG := 3.5
const CUT_SAG_DROP := 2.0
## Once cut, the scissors slip off to the right and fade.
const SCISSORS_OFF_BY := 16.0
const SCISSORS_OFF_TIME := 0.14
## The fall: gathering speed like a dropped thing, swinging further round
## and fading over its last part. The action starts
## [constant ACTION_INTO_FALL] into it, so the next screen comes in while
## the stub is still going; the stub is back [constant TEAR_RESET_AFTER]
## after that.
const FALL_TIME := 0.42
const FALL_BY := Vector2(-24, 300)
const FALL_DEG := 20.0
const FALL_FADE_DELAY := 0.12
const ACTION_INTO_FALL := 0.16
const TEAR_RESET_AFTER := 0.6
const STUB_RETURN_TIME := 0.2
## The stub hangs from its top edge's right end while it is cut.
const STUB_PIVOT := Vector2(344, 1)

var _color: Color
var _dark: Color
var _top: Control
var _stub: Control
var _buttons: VBoxContainer
var _badge: _ScissorsMark
var _torn := false
var _tear: Tween
var _body: Label
var _valid: Label
var _body_key: String
var _valid_key: String
var _params: Dictionary


## [param color] fills the ticket, [param dark] is its text and button-text
## colour. [param title_key], [param body_key] and [param valid_key] are
## translation keys; [param params] fills placeholders such as {max} in the
## body and valid lines, again whenever the language changes.
## [param number] is the printed serial.
func _init(color: Color, dark: Color, number: String, icon: TicketIcon.Kind,
		title_key: String, body_key: String, valid_key: String, params: Dictionary = {}) -> void:
	_color = color
	_dark = dark
	_body_key = body_key
	_valid_key = valid_key
	_params = params
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top(number, icon, title_key)
	_build_stub()
	_badge = _ScissorsMark.new()
	_badge.position = Vector2(CUT_FROM_X, STUB_Y - 12)
	add_child(_badge)
	_retext()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _body:
		_retext()


## The body and valid lines are filled here rather than translated by the
## labels, so their placeholders follow a language change.
func _retext() -> void:
	_body.text = tr(_body_key).format(_params)
	_valid.text = tr(_valid_key).format(_params)


## Adds a button on the stub. The first is the big one; a second is
## smaller, in the ticket's dark colour ("Gabung pakai kode"). Its press
## makes no sound of its own: [method tear] plays the "select" sound at
## once, so a press that only ends a swipe stays silent.
func add_button(text_key: String) -> Button:
	var first := _buttons.get_child_count() == 0
	var b := PlayUi.button(text_key, PlayUi.Kind.ON_COLOR, 60)
	UiSfxPlayer.mark(b, UiSfxPlayer.Kind.NONE)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 27)
	PlayUi.set_button_text_color(b, _dark)
	_trim_button(b)
	if not first:
		# Two buttons share the stub: both get smaller.
		var big := _buttons.get_child(0) as Button
		big.custom_minimum_size.y = 44
		big.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size.y = 36
		b.add_theme_font_size_override("font_size", 17)
		PlayUi.set_button_text_color(b, PlayUi.WHITE)
		var hover := _dark.lightened(0.12)
		b.add_theme_stylebox_override("normal", _button_box(_dark, Vector2(0, 4)))
		b.add_theme_stylebox_override("hover", _button_box(hover, Vector2(0, 4)))
		b.add_theme_stylebox_override("pressed", _button_box(hover, Vector2(0, 1)))
		b.add_theme_stylebox_override("hover_pressed", _button_box(hover, Vector2(0, 1)))
		_buttons.add_theme_constant_override("separation", 9)
	_buttons.add_child(b)
	return b


## The stub is short: no top or bottom padding, so the heights above hold.
static func _trim_button(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s := b.get_theme_stylebox(state)
		if s:
			s.content_margin_top = 0
			s.content_margin_bottom = 0


## True from a press until the stub is back.
func is_torn() -> bool:
	return _torn


## Tears the stub off and runs [param then] once it has fallen away. A
## second press while torn does nothing.
func tear(then: Callable) -> void:
	if _torn:
		return
	_torn = true
	UiSfxPlayer.play_in(get_tree(), UiSfxPlayer.Kind.SELECT)
	if _tear:
		_tear.kill()
	_tear = create_tween()
	if JJUi.reduce_motion():
		_tear.tween_property(_stub, "modulate:a", 0.0, SCISSORS_OFF_TIME)
		_tear.parallel().tween_property(_badge, "modulate:a", 0.0, SCISSORS_OFF_TIME)
		_tear.tween_callback(then)
	else:
		# Cut along the perforation, snipping; the cut end sags behind.
		_tear.tween_property(_badge, "position:x", CUT_TO_X, CUT_TIME) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tear.parallel().tween_method(_badge.set_snip, 0.0, CUT_SNIPS, CUT_TIME)
		_tear.parallel().tween_property(_stub, "rotation", deg_to_rad(CUT_SAG_DEG), CUT_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tear.parallel().tween_property(_stub, "position:y", STUB_Y + CUT_SAG_DROP, CUT_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		# Let go: the scissors slip away and the stub drops.
		_tear.tween_property(_badge, "position:x", CUT_TO_X + SCISSORS_OFF_BY, SCISSORS_OFF_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tear.parallel().tween_property(_badge, "modulate:a", 0.0, SCISSORS_OFF_TIME)
		_tear.parallel().tween_property(_stub, "position", Vector2(0, STUB_Y) + FALL_BY, FALL_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tear.parallel().tween_property(_stub, "rotation", deg_to_rad(FALL_DEG), FALL_TIME) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tear.parallel().tween_property(_stub, "modulate:a", 0.0, FALL_TIME - FALL_FADE_DELAY) \
				.set_delay(FALL_FADE_DELAY)
		_tear.parallel().tween_callback(then).set_delay(ACTION_INTO_FALL)
	_tear.tween_interval(TEAR_RESET_AFTER)
	_tear.tween_callback(mend)


## Puts the stub and scissors back, fading them in, or at once when
## [param instant] (the menu is coming back into view).
func mend(instant: bool = false) -> void:
	if _tear and _tear.is_running():
		_tear.kill()
	_stub.position = Vector2(0, STUB_Y)
	_stub.rotation = 0.0
	_badge.position.x = CUT_FROM_X
	_badge.set_snip(0.0)
	_torn = false
	if instant:
		_stub.modulate.a = 1.0
		_badge.modulate.a = 1.0
		return
	_tear = create_tween().set_parallel()
	_tear.tween_property(_stub, "modulate:a", 1.0, STUB_RETURN_TIME)
	_tear.tween_property(_badge, "modulate:a", 1.0, STUB_RETURN_TIME)


func _build_top(number: String, icon: TicketIcon.Kind, title_key: String) -> void:
	_top = _Piece.new(_parse(TOP_PATH, 0.0), _color, true)
	_top.size = Vector2(SIZE.x, STUB_Y)
	add_child(_top)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(26, 14)
	head.size = Vector2(SIZE.x - 52, 24)
	var admit := _spaced_label("UI_MENU_TICKET_ADMIT", 15, PlayUi.WHITE, 2)
	admit.uppercase = true
	admit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(admit)
	var serial := _spaced_label("No. %s" % number, 15, Color(PlayUi.WHITE, 0.85), 1)
	serial.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(serial)
	_top.add_child(head)

	var panel := VBoxContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = Vector2(40, 70)
	panel.size = Vector2(SIZE.x - 80, STUB_Y - 70 - 28)
	panel.add_theme_constant_override("separation", 0)
	_top.add_child(panel)
	var art := TicketIcon.new(icon)
	art.custom_minimum_size = Vector2(118, 100)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_child(art)
	var title := PlayUi.heading(title_key, 38, _dark)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing", -12)
	panel.add_child(title)
	_body = PlayUi.label("", 15, BODY_TEXT, 700, false, true)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_theme_constant_override("line_spacing", -1)
	panel.add_child(_body)
	var push := Control.new()
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(push)
	# Neither font has a star glyph, so the stars are drawn.
	var valid_row := HBoxContainer.new()
	valid_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	valid_row.alignment = BoxContainer.ALIGNMENT_CENTER
	valid_row.add_theme_constant_override("separation", 6)
	valid_row.add_child(_Star.new(_color))
	_valid = _spaced_label("", 13, _color, 2)
	_valid.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_valid.uppercase = true
	valid_row.add_child(_valid)
	valid_row.add_child(_Star.new(_color))
	panel.add_child(valid_row)


func _build_stub() -> void:
	_stub = _Piece.new(_parse(STUB_PATH, STUB_Y), _color, false)
	_stub.size = Vector2(SIZE.x, SIZE.y - STUB_Y)
	_stub.position = Vector2(0, STUB_Y)
	_stub.pivot_offset = STUB_PIVOT
	add_child(_stub)
	var area := CenterContainer.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.position = Vector2(30, 24)
	area.size = Vector2(SIZE.x - 60, 84)
	_stub.add_child(area)
	_buttons = VBoxContainer.new()
	_buttons.custom_minimum_size.x = area.size.x
	_buttons.add_theme_constant_override("separation", 0)
	area.add_child(_buttons)


## A label in Open Sans 800 with its letters spread by [param spacing] px.
func _spaced_label(text: String, font_size: int, color: Color, spacing: int) -> Label:
	var l := PlayUi.label(text, font_size, color, 800)
	# Built on the font file itself: a variation of a variation loses the
	# inner one's weight.
	var font := FontVariation.new()
	font.base_font = load(PlayUi.FONT_TEXT_PATH)
	var ts := TextServerManager.get_primary_interface()
	font.variation_opentype = {ts.name_to_tag("wght"): 800}
	font.spacing_glyph = spacing
	l.add_theme_font_override("font", font)
	return l


static func _button_box(bg: Color, shadow: Vector2) -> StyleBoxFlat:
	return PlayUi.pad(PlayUi.box(bg, Color(0, 0, 0, 0), 0, PlayUi.RADIUS, shadow), 16, 0) as StyleBoxFlat


## "x,y x,y ..." to points, shifted up by [param top].
static func _parse(path: String, top: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for pair in path.split(" ", false):
		var xy := pair.split(",")
		pts.append(Vector2(float(xy[0]), float(xy[1]) - top))
	return pts


## One part of the ticket: its hard shadow, the coloured shape with an ink
## outline and, above the perforation, the paper panel and the tear line.
class _Piece:
	extends Control

	var _outline: PackedVector2Array
	var _ring: PackedVector2Array
	var _shadow: PackedVector2Array
	var _color: Color
	var _is_top: bool
	var _paper: StyleBoxFlat

	func _init(outline: PackedVector2Array, color: Color, is_top: bool) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_outline = outline
		_ring = outline.duplicate()
		_ring.append(outline[0])
		_shadow = PackedVector2Array()
		for p in outline:
			_shadow.append(p + Vector2(0, SHADOW_DROP))
		_color = color
		_is_top = is_top
		_paper = PlayUi.box(PAPER, Color(0, 0, 0, 0), 0, 10)

	func _draw() -> void:
		draw_colored_polygon(_shadow, INK)
		draw_colored_polygon(_outline, _color)
		draw_polyline(_ring, INK, OUTLINE, true)
		if not _is_top:
			return
		draw_style_box(_paper, Rect2(20, 54, 320, 276))
		_dotted_round_rect(Rect2(28, 62, 304, 260), 7.0, 7.0, 1.5, _color)
		# The perforation: ink dashes along the bottom edge.
		var x := 22.0
		while x < 338.0:
			var end := minf(x + 7.0, 338.0)
			draw_line(Vector2(x, 349), Vector2(end, 349), Color(INK, 0.55), 3.0, true)
			x += 14.0

	## Round dots every [param step] px round a rounded rectangle.
	func _dotted_round_rect(r: Rect2, radius: float, step: float, dot: float, color: Color) -> void:
		var straight_w := r.size.x - radius * 2.0
		var straight_h := r.size.y - radius * 2.0
		var arc := PI * 0.5 * radius
		var total := (straight_w + straight_h) * 2.0 + arc * 4.0
		var count := int(total / step)
		var gap := total / count
		for i in count:
			draw_circle(_round_rect_point(r, radius, i * gap, straight_w, straight_h, arc), dot, color)

	func _round_rect_point(r: Rect2, radius: float, d: float, w: float, h: float, arc: float) -> Vector2:
		var corners := [
			Vector2(r.end.x - radius, r.position.y + radius),
			Vector2(r.end.x - radius, r.end.y - radius),
			Vector2(r.position.x + radius, r.end.y - radius),
			Vector2(r.position.x + radius, r.position.y + radius)]
		var starts := [
			Vector2(r.position.x + radius, r.position.y), Vector2(r.end.x, r.position.y + radius),
			Vector2(r.end.x - radius, r.end.y), Vector2(r.position.x, r.end.y - radius)]
		var dirs := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
		var lengths := [w, h, w, h]
		for side in 4:
			var run: float = lengths[side]
			if d <= run:
				return (starts[side] as Vector2) + (dirs[side] as Vector2) * d
			d -= run
			if d <= arc:
				var a := -PI * 0.5 + side * PI * 0.5 + d / radius
				return (corners[side] as Vector2) + Vector2(cos(a), sin(a)) * radius
			d -= arc
		return starts[0]


## A small five-pointed star beside the "good for" line.
class _Star:
	extends Control

	var _points := PackedVector2Array()
	var _color: Color

	func _init(color: Color) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(12, 12)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_color = color
		for i in 10:
			var r := 6.0 if i % 2 == 0 else 2.6
			var a := -PI * 0.5 + i * PI / 5.0
			_points.append(Vector2(6, 6.5) + Vector2(cos(a), sin(a)) * r)

	func _draw() -> void:
		draw_colored_polygon(_points, _color)


## The scissors on the tear line: a cream disc with an ink pair of scissors.
class _ScissorsMark:
	extends Control

	## Where the blades cross, in the prototype's 24-unit icon.
	const PIVOT := Vector2(13.43, 12)
	## How far each blade turns in to close (they meet just short of flat).
	const CLOSE_ANGLE := 0.5

	## How shut the blades are: 0 open (the resting icon), 1 closed.
	var _shut := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(24, 24)

	## [param snips] counts cuts: each whole number is the blades open, each
	## half the blades shut.
	func set_snip(snips: float) -> void:
		_shut = 0.5 - 0.5 * cos(TAU * snips)
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2(12, 12), 12, PAPER)
		var a := _shut * CLOSE_ANGLE
		# The upper handle carries the blade that points down-right, so it
		# turns up to close; the other turns down.
		_blade(Vector2(6, 6), Vector2(8.5, 7.5), Vector2(20, 18), -a)
		_blade(Vector2(6, 18), Vector2(8.5, 16.5), Vector2(20, 6), a)

	## One half of the scissors: its finger ring and its blade, turned
	## [param angle] about the pivot. Drawn 16 px wide, centred.
	func _blade(ring: Vector2, from: Vector2, to: Vector2, angle: float) -> void:
		var k := 16.0 / 24.0
		var o := Vector2(4, 4)
		var w := 2.4 * k
		var turn := func(p: Vector2) -> Vector2: return o + (PIVOT + (p - PIVOT).rotated(angle)) * k
		draw_arc(turn.call(ring), 3 * k, 0.0, TAU, 20, INK, w, true)
		draw_line(turn.call(from), turn.call(to), INK, w, true)
