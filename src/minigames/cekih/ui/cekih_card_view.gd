## One playing card as the design's "Kartu" part (180 x 262 px with its
## thick base): the rank and suit in two corners, a big suit in the middle.
## States: normal; right (a white circle round the suit with the winner's
## tag); wrong (a red cross with the tags of who pressed it, side by side);
## dimmed (the other two cards while the right one shows).
##
## Display only: the view sets what it shows.
##
## Example:
##   var card := CekihCardView.new()
##   card.show_card(CekihRules.Card.new(14, CekihRules.Suit.SPADES))
##   card.mark_right("P1", CekihLook.SLOT_COLORS[0])
##   card.flip_to(next_card, 0.28, func(): print("new face up"))
class_name CekihCardView
extends Control

const SIZE := Vector2(180, 262)
## The face, without the base under it.
const FACE := Vector2(180, 252)
const BORDER := 5.0
const RADIUS := 14.0
const PAPER := Color("fff8e6")
const BASE := Color("b9aee0")
const RED_INK := Color("e0202c")
const BLACK_INK := Color("1a1033")
const CROSS := Color("ff2e3a")
const RING_GLOW := Color(1.0, 0.839, 0.0, 0.8)
## The middle of the big suit, where the circle and the cross sit.
const MIDDLE := Vector2(90, 126)

## The back: a purple panel inside the paper edge, a lattice of small
## diamonds, and a gold medallion with a pink diamond in the middle.
const BACK_INSET := 12.0
const BACK_BG := Color("4a2fa0")
const BACK_LATTICE := Color("6a4fd0")
const BACK_STEP := 22.0

## Ranks up to this show pips; J, Q, K a portrait; the ace one big suit.
const PIP_MAX := 10
## Pip size and the pip grid: columns left/centre/right, rows top to
## bottom (pip centres). Kept clear of the corner "10" (x 15..60).
const PIP := 24.0
const PIP_X := [72.0, 90.0, 108.0]
const PIP_TOP := 48.0
const PIP_BOTTOM := 204.0
## Where the pips of 2..10 sit, as a real deck lays them out: [column
## (-1 left, 0 centre, 1 right), row (0 top .. 1 bottom)]. Pips below the
## middle are drawn upside down.
const PIP_SPOTS := {
	2: [[0, 0.0], [0, 1.0]],
	3: [[0, 0.0], [0, 0.5], [0, 1.0]],
	4: [[-1, 0.0], [1, 0.0], [-1, 1.0], [1, 1.0]],
	5: [[-1, 0.0], [1, 0.0], [0, 0.5], [-1, 1.0], [1, 1.0]],
	6: [[-1, 0.0], [1, 0.0], [-1, 0.5], [1, 0.5], [-1, 1.0], [1, 1.0]],
	7: [[-1, 0.0], [1, 0.0], [0, 0.25], [-1, 0.5], [1, 0.5], [-1, 1.0], [1, 1.0]],
	8: [[-1, 0.0], [1, 0.0], [0, 0.25], [-1, 0.5], [1, 0.5], [0, 0.75], [-1, 1.0], [1, 1.0]],
	9: [[-1, 0.0], [1, 0.0], [-1, 1.0 / 3.0], [1, 1.0 / 3.0], [0, 0.5],
			[-1, 2.0 / 3.0], [1, 2.0 / 3.0], [-1, 1.0], [1, 1.0]],
	10: [[-1, 0.0], [1, 0.0], [0, 1.0 / 6.0], [-1, 1.0 / 3.0], [1, 1.0 / 3.0],
			[-1, 2.0 / 3.0], [1, 2.0 / 3.0], [0, 5.0 / 6.0], [-1, 1.0], [1, 1.0]],
}

## J, Q, K: a double-ended portrait in a framed panel, between the corners.
const PANEL := Rect2(46, 22, 88, 208)
const PANEL_BG := Color("fbeec2")
const SKIN := Color("ffd9b3")
const CHEEK := Color("ff9db0")
const GOLD := Color("ffc93c")
const GEM := Color("00c8e0")
const HAIR := Color("7a3e1d")
const BEARD := Color("ece6d8")
const FEATHER := Color("ff3cc8")
## Robes: red suits in the card's red, black suits in a royal purple.
const ROBE_BLACK := Color("4a2fa0")
## Ink line width of the portrait.
const LINE := 2.5

enum State { NORMAL, RIGHT, WRONG }

## Suit outlines in a 100 x 100 box (the design's SVG paths).
const _SPADE := [[50, 4], ["C", 70, 26, 94, 40, 94, 60], ["C", 94, 74, 83, 82, 71, 82],
		["C", 63, 82, 57, 78, 53, 72], ["C", 54, 82, 58, 90, 66, 96], ["L", 34, 96],
		["C", 42, 90, 46, 82, 47, 72], ["C", 43, 78, 37, 82, 29, 82], ["C", 17, 82, 6, 74, 6, 60],
		["C", 6, 40, 30, 26, 50, 4]]
const _HEART := [[50, 90], ["C", 20, 66, 4, 50, 4, 31], ["C", 4, 16, 15, 6, 28, 6],
		["C", 38, 6, 46, 12, 50, 21], ["C", 54, 12, 62, 6, 72, 6], ["C", 85, 6, 96, 16, 96, 31],
		["C", 96, 50, 80, 66, 50, 90]]
const _DIAMOND := [[50, 3], ["L", 87, 50], ["L", 50, 97], ["L", 13, 50]]
const _CLUB_STEM := [[44, 55], ["Q", 46, 82, 32, 96], ["L", 68, 96], ["Q", 54, 82, 56, 55]]

static var _shapes: Dictionary = {}

## The card in play (what the answer is read from). While a flip runs this
## is already the new card; [member _face] is what is drawn.
var card: CekihRules.Card
## True while the back is up, half-way through a flip.
var face_down: bool = false
var state: State = State.NORMAL
var dimmed: bool = false
## Who the circle or the cross is for: Array of [label, colour].
var _tags: Array = []
## The card drawn on the face side.
var _face: CekihRules.Card


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = MIDDLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param c] as a fresh card: no marks, not dimmed.
func show_card(c: CekihRules.Card) -> void:
	card = c
	_face = c
	face_down = false
	scale.x = 1.0
	state = State.NORMAL
	dimmed = false
	_tags.clear()
	queue_redraw()


## Turns the card over to its back, and over again to [param c], in
## [param seconds] all told (four quarter turns, squashing [member scale]:x).
## [member card] is [param c] at once; marks are cleared at once.
## [param on_face] runs when the new face starts to show. Returns the tween
## (kill or finish it to stop the flip; finishing still runs [param on_face]).
func flip_to(c: CekihRules.Card, seconds: float, on_face: Callable = Callable()) -> Tween:
	var old := _face
	show_card(c)
	_face = old
	var q := seconds * 0.25
	var t := create_tween()
	t.tween_property(self, "scale:x", 0.0, q).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_set_face_down.bind(true))
	t.tween_property(self, "scale:x", 1.0, q).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale:x", 0.0, q).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_reveal.bind(c, on_face))
	t.tween_property(self, "scale:x", 1.0, q).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return t


func _set_face_down(on: bool) -> void:
	face_down = on
	queue_redraw()


func _reveal(c: CekihRules.Card, on_face: Callable) -> void:
	_face = c
	_set_face_down(false)
	if on_face.is_valid():
		on_face.call()


## The circle, with the winner's tag under it.
func mark_right(who: String, color: Color) -> void:
	state = State.RIGHT
	dimmed = false
	_tags = [[who, color]]
	queue_redraw()


## The cross, with [param who]'s tag added beside any already on it.
func mark_wrong(who: String, color: Color) -> void:
	if state == State.RIGHT:
		return
	state = State.WRONG
	for t in _tags:
		if t[0] == who:
			return
	_tags.append([who, color])
	queue_redraw()


## Takes the cross (and its tags) away.
func clear_wrong() -> void:
	if state == State.WRONG:
		state = State.NORMAL
		_tags.clear()
		queue_redraw()


func set_dimmed(on: bool) -> void:
	if dimmed != on:
		dimmed = on
		queue_redraw()


func _draw() -> void:
	# The thick base: lilac, outlined, 10 px under the face.
	draw_style_box(CekihLook.box(CekihLook.INK, RADIUS + BORDER), Rect2(-BORDER, 10 - BORDER, FACE.x + BORDER * 2, FACE.y + BORDER * 2))
	draw_style_box(CekihLook.box(BASE, RADIUS), Rect2(0, 10, FACE.x, FACE.y))
	draw_style_box(CekihLook.box(PAPER, RADIUS, int(BORDER)), Rect2(Vector2.ZERO, FACE))
	var top := CekihLook.box(CekihLook.WHITE, 0)
	top.corner_radius_top_left = int(RADIUS - BORDER)
	top.corner_radius_top_right = int(RADIUS - BORDER)
	draw_style_box(top, Rect2(BORDER, BORDER, FACE.x - BORDER * 2, 8))
	if face_down:
		_draw_back()
		return
	if _face == null:
		return
	var ink := RED_INK if _face.is_red() else BLACK_INK
	if dimmed:
		# The design's opacity 0.5 + grayscale(0.8), over the paper.
		var grey := Color(ink.get_luminance(), ink.get_luminance(), ink.get_luminance())
		ink = PAPER.lerp(ink.lerp(grey, 0.8), 0.5)
	_draw_corner(Vector2(BORDER + 10, BORDER + 10), ink, false)
	_draw_corner(Vector2(FACE.x - BORDER - 10, FACE.y - BORDER - 10), ink, true)
	if _face.rank <= PIP_MAX:
		_draw_pips(ink)
	elif _face.rank < CekihRules.RANK_MAX:
		_draw_face(ink)
	else:
		_draw_ace(ink)
	match state:
		State.RIGHT:
			_draw_ring()
			_draw_tags(BORDER + 146)
		State.WRONG:
			_draw_cross()
			_draw_tags(BORDER + 106)


## The back: purple panel, diamond lattice, gold medallion.
func _draw_back() -> void:
	var panel := Rect2(Vector2(BACK_INSET, BACK_INSET), FACE - Vector2(BACK_INSET, BACK_INSET) * 2.0)
	draw_style_box(CekihLook.box(BACK_BG, RADIUS - 6.0, 3), panel)
	var inner := panel.grow(-8.0)
	var h := BACK_STEP * 0.5
	var y := inner.position.y + h
	var row := 0
	while y + h <= inner.end.y + 0.1:
		var x := inner.position.x + h + (h if row % 2 == 1 else 0.0)
		while x + h <= inner.end.x + 0.1:
			var d := h * 0.55
			draw_colored_polygon(PackedVector2Array([Vector2(x, y - d), Vector2(x + d, y),
					Vector2(x, y + d), Vector2(x - d, y)]), BACK_LATTICE)
			x += BACK_STEP
		y += h
		row += 1
	var medal := Rect2(MIDDLE - Vector2(38, 38), Vector2(76, 76))
	CekihLook.fill_ellipse(self, medal, GOLD)
	CekihLook.ellipse_ring(self, medal, CekihLook.INK, 4.0)
	CekihLook.ellipse_ring(self, medal.grow(-8.0), CekihLook.WHITE, 3.0)
	draw_suit(self, CekihRules.Suit.DIAMONDS, Rect2(MIDDLE - Vector2(22, 22), Vector2(44, 44)),
			FEATHER, CekihLook.INK, 6.0)


## The rank over a small suit, from [param anchor]: the top-left corner, or
## (upside down) the bottom-right one.
func _draw_corner(anchor: Vector2, ink: Color, flipped: bool) -> void:
	var font := CekihLook.bungee()
	var text := CekihRules.rank_text(_face.rank)
	var tw := CekihLook.text_width(font, text, 34)
	var col_w := maxf(tw, 26.0)
	var col_h := 34.0 + 4.0 + 26.0
	var origin := anchor
	if flipped:
		draw_set_transform(anchor - Vector2(col_w, col_h) * 0.5, PI)
		origin = -Vector2(col_w, col_h) * 0.5
	CekihLook.outlined_text(self, font, origin + Vector2((col_w - tw) * 0.5, 0), text, 34, ink, 0)
	draw_suit(self, _face.suit, Rect2(origin + Vector2((col_w - 26) * 0.5, 38), Vector2(26, 26)), ink)
	if flipped:
		draw_set_transform(Vector2.ZERO)


## [param c] as this card shows it: while dimmed, the design's opacity 0.5
## + grayscale(0.8) over the paper (as the ink is).
func _tone(c: Color) -> Color:
	if not dimmed:
		return c
	var l := c.get_luminance()
	return PAPER.lerp(c.lerp(Color(l, l, l), 0.8), 0.5)


## The ace: one big suit, 84 px, outlined (clubs are not), with a shine.
func _draw_ace(ink: Color) -> void:
	var big := Rect2(BORDER + 43, BORDER + 79, 84, 84)
	var outline := _tone(CekihLook.INK)
	draw_suit(self, _face.suit, big, ink, outline if _face.suit != CekihRules.Suit.CLUBS else Color(0, 0, 0, 0), 3.0)
	draw_set_transform(big.position + Vector2(36, 34) * 0.84, deg_to_rad(-30))
	CekihLook.fill_ellipse(self, Rect2(-9 * 0.84, -5 * 0.84, 18 * 0.84, 10 * 0.84), Color(1, 1, 1, 0.55 * (0.5 if dimmed else 1.0)))
	draw_set_transform(Vector2.ZERO)


## 2..10: as many suits as the rank, laid out like a real deck.
func _draw_pips(ink: Color) -> void:
	for spot: Array in PIP_SPOTS.get(_face.rank, []):
		var c := Vector2(PIP_X[int(spot[0]) + 1], lerpf(PIP_TOP, PIP_BOTTOM, spot[1]))
		draw_set_transform(c, PI if spot[1] > 0.5 else 0.0)
		draw_suit(self, _face.suit, Rect2(-PIP * 0.5, -PIP * 0.5, PIP, PIP), ink)
	draw_set_transform(Vector2.ZERO)


## J, Q, K: the figure twice, head up and head down, split by a slanted line.
func _draw_face(ink: Color) -> void:
	var line := _tone(CekihLook.INK)
	draw_style_box(CekihLook.box(_tone(PANEL_BG), 8, 3, line), PANEL)
	var robe := _tone(RED_INK if _face.is_red() else ROBE_BLACK)
	draw_set_transform(PANEL.position)
	_draw_figure(robe, line)
	draw_set_transform(PANEL.end, PI)
	_draw_figure(robe, line)
	draw_set_transform(Vector2.ZERO)
	draw_line(PANEL.position + Vector2(3, 111), PANEL.position + Vector2(PANEL.size.x - 3, 97), line, 3.0, true)
	draw_suit(self, _face.suit, Rect2(PANEL.position + Vector2(8, 8), Vector2(14, 14)), ink)
	draw_suit(self, _face.suit, Rect2(PANEL.end - Vector2(22, 22), Vector2(14, 14)), ink)


## One end of a court card, head up, in the panel's own px (88 wide; its
## bottom edge is the slanted split from (2, 111) to (86, 97)).
func _draw_figure(robe: Color, line: Color) -> void:
	var rank := _face.rank
	if rank == 12:
		# The queen's long hair, behind her shoulders.
		CekihLook.fill_ellipse(self, Rect2(25, 27, 38, 46), _tone(HAIR))
		CekihLook.ellipse_ring(self, Rect2(25, 27, 38, 46), line, LINE)
	_shape([Vector2(2, 111), Vector2(2, 86), Vector2(14, 74), Vector2(30, 67), Vector2(58, 67),
			Vector2(74, 74), Vector2(86, 86), Vector2(86, 97)], robe, line)
	_shape([Vector2(32, 67), Vector2(44, 82), Vector2(56, 67)], _tone(GOLD), line)
	draw_suit(self, _face.suit, Rect2(37, 85, 14, 14), _tone(Color.WHITE))
	draw_rect(Rect2(39, 54, 10, 14), _tone(SKIN))
	var head := Rect2(30, 30, 28, 28)
	CekihLook.fill_ellipse(self, head, _tone(SKIN))
	CekihLook.ellipse_ring(self, head, line, LINE)
	for x in [39.0, 49.0]:
		draw_circle(Vector2(x, 42), 1.9, line, true, -1.0, true)
	for x in [35.0, 53.0]:
		draw_circle(Vector2(x, 48), 2.6, _tone(CHEEK), true, -1.0, true)
	match rank:
		13:
			_shape([Vector2(32, 47), Vector2(56, 47), Vector2(54, 58), Vector2(44, 66), Vector2(34, 58)], _tone(BEARD), line)
			draw_polyline(PackedVector2Array([Vector2(37, 49), Vector2(44, 47), Vector2(51, 49)]), line, 2.0, true)
			_shape([Vector2(29, 34), Vector2(29, 17), Vector2(35, 24), Vector2(39, 12), Vector2(44, 22),
					Vector2(49, 12), Vector2(53, 24), Vector2(59, 17), Vector2(59, 34)], _tone(GOLD), line)
			draw_circle(Vector2(44, 29), 2.6, _tone(RED_INK), true, -1.0, true)
		12:
			draw_arc(Vector2(44, 47), 4.0, PI * 0.15, PI * 0.85, 8, line, 2.0, true)
			_shape([Vector2(32, 34), Vector2(34, 25), Vector2(39, 29), Vector2(44, 19), Vector2(49, 29),
					Vector2(54, 25), Vector2(56, 34)], _tone(GOLD), line)
			draw_circle(Vector2(44, 28), 2.2, _tone(GEM), true, -1.0, true)
		_:
			draw_arc(Vector2(44, 47), 4.0, PI * 0.15, PI * 0.85, 8, line, 2.0, true)
			_shape([Vector2(30, 41), Vector2(31, 32), Vector2(38, 28), Vector2(50, 28), Vector2(57, 32),
					Vector2(58, 41), Vector2(52, 35), Vector2(36, 35)], _tone(HAIR), line)
			_shape([Vector2(58, 29), Vector2(64, 15), Vector2(74, 5), Vector2(68, 19), Vector2(62, 31)], _tone(FEATHER), line)
			var cap := Rect2(26, 21, 38, 14)
			CekihLook.fill_ellipse(self, cap, robe)
			CekihLook.ellipse_ring(self, cap, line, LINE)


## A filled polygon with an ink edge.
func _shape(pts: Array, fill: Color, line: Color) -> void:
	var poly := PackedVector2Array(pts)
	draw_colored_polygon(poly, fill)
	poly.append(poly[0])
	draw_polyline(poly, line, LINE, true)


func _draw_ring() -> void:
	# A 120 px white ring, 9 px wide, outlined both sides, glowing yellow.
	for k in 6:
		draw_arc(MIDDLE, 64.0 + 2.0 * k + 1.0, 0, TAU, 64, Color(RING_GLOW, RING_GLOW.a * (1.0 - k / 6.0) * 0.6), 2.5, true)
	draw_arc(MIDDLE, 62.0, 0, TAU, 64, CekihLook.INK, 4.0, true)
	draw_arc(MIDDLE, 55.5, 0, TAU, 64, CekihLook.WHITE, 9.0, true)
	draw_arc(MIDDLE, 49.0, 0, TAU, 64, CekihLook.INK, 4.0, true)


func _draw_cross() -> void:
	for angle: float in [PI * 0.25, -PI * 0.25]:
		draw_set_transform(MIDDLE, angle)
		draw_style_box(CekihLook.box(CROSS, 13, 4), Rect2(-65, -13, 130, 26))
	draw_set_transform(Vector2.ZERO)


## The players' tags, side by side, centred, tipped -4°, from [param top].
func _draw_tags(top: float) -> void:
	if _tags.is_empty():
		return
	var font := CekihLook.bungee()
	var widths: Array[float] = []
	var total := 0.0
	for t in _tags:
		var w := CekihLook.text_width(font, t[0], 16) + 18.0 + 6.0
		widths.append(w)
		total += w
	total += 4.0 * (_tags.size() - 1)
	draw_set_transform(Vector2(FACE.x * 0.5, top + 16), deg_to_rad(-4))
	var x := -total * 0.5
	for i in _tags.size():
		var r := Rect2(x, -16, widths[i], 32)
		draw_style_box(CekihLook.box(CekihLook.INK, 8), Rect2(r.position + Vector2(0, 3), r.size))
		draw_style_box(CekihLook.box(_tags[i][1], 8, 3), r)
		CekihLook.outlined_text(self, font, r.position + Vector2(12, 8), _tags[i][0], 16, CekihLook.WHITE, 4)
		x += widths[i] + 4.0
	draw_set_transform(Vector2.ZERO)


## Draws [param suit] filling [param rect] in [param ink], with an
## [param outline] of [param width] (in the 100 px box) unless transparent.
static func draw_suit(ci: CanvasItem, suit: CekihRules.Suit, rect: Rect2, ink: Color,
		outline: Color = Color(0, 0, 0, 0), width: float = 0.0) -> void:
	var unit := rect.size / 100.0
	for poly: PackedVector2Array in suit_shapes(suit):
		var pts := PackedVector2Array()
		pts.resize(poly.size())
		for i in poly.size():
			pts[i] = rect.position + poly[i] * unit
		ci.draw_colored_polygon(pts, ink)
		if outline.a > 0.0 and width > 0.0:
			pts.append(pts[0])
			ci.draw_polyline(pts, outline, width * unit.x, true)


## The polygons that make [param suit], in a 100 x 100 box. Made once.
static func suit_shapes(suit: CekihRules.Suit) -> Array:
	if not _shapes.has(suit):
		match suit:
			CekihRules.Suit.SPADES:
				_shapes[suit] = [_path(_SPADE)]
			CekihRules.Suit.HEARTS:
				_shapes[suit] = [_path(_HEART)]
			CekihRules.Suit.DIAMONDS:
				_shapes[suit] = [_path(_DIAMOND)]
			_:
				_shapes[suit] = [_circle(Vector2(50, 27), 21), _circle(Vector2(27, 57), 21),
						_circle(Vector2(73, 57), 21), _path(_CLUB_STEM)]
	return _shapes[suit]


static func _path(spec: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var at := Vector2(spec[0][0], spec[0][1])
	pts.append(at)
	for k in range(1, spec.size()):
		var s: Array = spec[k]
		match s[0]:
			"L":
				at = Vector2(s[1], s[2])
				pts.append(at)
			"Q":
				var c := Vector2(s[1], s[2])
				var e := Vector2(s[3], s[4])
				for i in range(1, 11):
					var t := i / 10.0
					pts.append(at.lerp(c, t).lerp(c.lerp(e, t), t))
				at = e
			"C":
				var c1 := Vector2(s[1], s[2])
				var c2 := Vector2(s[3], s[4])
				var e := Vector2(s[5], s[6])
				for i in range(1, 13):
					pts.append(at.bezier_interpolate(c1, c2, e, i / 12.0))
				at = e
	# A closing point on top of the first breaks the triangulation.
	if pts.size() > 2 and pts[pts.size() - 1].is_equal_approx(pts[0]):
		pts.remove_at(pts.size() - 1)
	return pts


static func _circle(c: Vector2, r: float) -> PackedVector2Array:
	return CekihLook.ellipse(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), 32)
