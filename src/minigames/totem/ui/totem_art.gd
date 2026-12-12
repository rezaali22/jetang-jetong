## TOTEM's drawing, ported from the prototype's canvas code: the shipping
## containers (from the baked atlas, [member TotemConfig.crates]), the little
## cargo ship under each totem, the nose-picking cowgirl (a 2D stand-in for
## Koboi), the X and O marks with a player's name chip, and the fonts and
## colours the screens share.
##
## Every draw takes [param xf], the transform the caller draws under; the
## helpers draw under xf * their own placement and leave xf set.
##
## Example:
##   TotemArt.crate(self, cfg.crates, 1, 0, Vector2(100, 200))
##   TotemArt.hull(self, Transform2D(), Vector2(640, 496), 188.0, TotemArt.SLOT[0])
##   var hand := TotemArt.girl(self, Transform2D(), Vector2(640, 496), {"arm": "nose"})
class_name TotemArt
extends RefCounted

const INK := Color("0b0620")
const SKIN := Color("ffd9b8")
const HAIR := Color("ff6fb1")
const CREAM := Color("fbeec2")
const YELLOW := Color("ffe14a")
const GOLD := Color("ffc93c")
const CYAN := Color("00e5ff")
const PINK := Color("ff3cc8")
const PURPLE := Color("7b2cbf")
const PURPLE_DEEP := Color("3c1361")
const ORANGE := Color("f06f0e")
const ORANGE_DARK := Color("c2510a")
const PANEL := Color("f7f3fd")
const MUTED := Color("6b5a8a")
const WRONG := Color("ff3b3b")
## Lane colours (the dingdong buttons): red, blue, green.
const LANE: Array[Color] = [Color("ff3b3b"), Color("2f86ff"), Color("2fd968")]
## Seat colours P1..P8: main, light, dark.
const SLOT: Array[Color] = [Color("e8261c"), Color("2a7de1"), Color("2fb43a"), Color("e8a012"),
	Color("8a3ce0"), Color("ff3cc8"), Color("12b5b0"), Color("d9c21a")]
const SLOT_LIGHT: Array[Color] = [Color("ff7a5c"), Color("7fb6ff"), Color("8ae68f"), Color("ffd36b"),
	Color("c49bff"), Color("ff9be6"), Color("7fe9e5"), Color("fff07a")]
const SLOT_DARK: Array[Color] = [Color("a3120c"), Color("16479a"), Color("17731f"), Color("9c6608"),
	Color("561f99"), Color("a61583"), Color("0a6e6b"), Color("8a7a08")]
## Bots wear grey: light, main, dark.
const BOT: Array[Color] = [Color("a3abc8"), Color("59607a"), Color("2e3344")]

## A container, in design px.
const BOX := Vector2(148, 40)
## The atlas: 4 wear variants across, 3 colours down; each cell is the box
## plus 6 px all round, baked at [constant ATLAS_SCALE]x.
const ATLAS_PAD := 6.0
const ATLAS_SCALE := 2.0
const VARIANTS := 4
## The cargo ship, in design px below its deck: the keel, and the
## waterline it floats at.
const HULL_H := 52.0
const WATERLINE := 30.0
## The stern bridge's width, the clear deck between it and the totem, and
## the stern behind it. The hull is as long again on the bow side, so the
## totem stands in its middle with open deck at both ends.
const BRIDGE_W := 26.0
const BRIDGE_GAP := 9.0
const STERN := 6.0
## The hull's width at scale 1 (the deck, without the flare of the bow).
const HULL_W := BOX.x + 2.0 * (BRIDGE_GAP + BRIDGE_W + STERN)

const FONT_BUNGEE := "res://assets/fonts/Bungee-Regular.ttf"
const FONT_BALOO := "res://assets/fonts/Baloo2-Variable.ttf"
const FONT_OPEN_SANS := "res://assets/fonts/OpenSans-Variable.ttf"
const FONT_LILITA := "res://assets/fonts/LilitaOne-Regular.ttf"
const FONT_SILKSCREEN := "res://assets/fonts/Silkscreen-Bold.ttf"

static var _fonts := {}
static var _unit_circle := PackedVector2Array()
static var _hull_cache := {}


## A font by path, loaded once.
static func font(path: String) -> Font:
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


static func bungee() -> Font:
	return font(FONT_BUNGEE)


static func lilita() -> Font:
	return font(FONT_LILITA)


static func silkscreen() -> Font:
	return font(FONT_SILKSCREEN)


## Baloo 2 at [param weight].
static func baloo(weight: int = 800) -> Font:
	return _weighted(FONT_BALOO, weight)


## Open Sans at [param weight].
static func open_sans(weight: int = 700) -> Font:
	return _weighted(FONT_OPEN_SANS, weight)


static func _weighted(path: String, weight: int) -> Font:
	var k := "%s@%d" % [path, weight]
	if not _fonts.has(k):
		var f := FontVariation.new()
		f.base_font = load(path)
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[k] = f
	return _fonts[k]


## A seat's colours: light, main, dark (grey for bots).
static func seat_colors(slot: int, is_bot: bool) -> Array[Color]:
	if is_bot:
		return BOT
	var i := clampi(slot - 1, 0, SLOT.size() - 1)
	return [SLOT_LIGHT[i], SLOT[i], SLOT_DARK[i]]


# --- Shapes ---------------------------------------------------------------------


## An ellipse round [param c] with radii [param r], as a polygon.
static func ellipse(c: Vector2, r: Vector2) -> PackedVector2Array:
	if _unit_circle.is_empty():
		for i in 28:
			var a := TAU * i / 28.0
			_unit_circle.append(Vector2(cos(a), sin(a)))
	var out := PackedVector2Array()
	out.resize(_unit_circle.size())
	for i in _unit_circle.size():
		out[i] = c + _unit_circle[i] * r
	return out


static func fill_ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	ci.draw_colored_polygon(ellipse(c, r), col)


static func stroke_ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color, w: float) -> void:
	var pts := ellipse(c, r)
	pts.append(pts[0])
	ci.draw_polyline(pts, col, w, true)


## A filled ellipse with an ink edge.
static func blob(ci: CanvasItem, c: Vector2, r: Vector2, fill: Color, edge_w: float = 2.0) -> void:
	fill_ellipse(ci, c, r, fill)
	stroke_ellipse(ci, c, r, INK, edge_w)


## The points of a quadratic curve from [param a] to [param b] bent toward [param m].
static func quad(a: Vector2, m: Vector2, b: Vector2, steps: int = 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		out.append(a.lerp(m, t).lerp(m.lerp(b, t), t))
	return out


## A rounded box ([param radius]) filled [param fill], optionally edged.
static func round_box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, edge: Color = Color(0, 0, 0, 0),
		edge_w: int = 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	if edge_w > 0:
		sb.set_border_width_all(edge_w)
		sb.border_color = edge
	ci.draw_style_box(sb, r)


## Text with an ink outline [param stroke] px wide, its baseline at [param base].
static func outlined(ci: CanvasItem, f: Font, base: Vector2, text: String, fs: int, col: Color, stroke: int,
		edge: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	if stroke > 0:
		ci.draw_string_outline(f, base, text, align, width, fs, stroke, edge)
	ci.draw_string(f, base, text, align, width, fs, col)


# --- Containers -------------------------------------------------------------------


## Container [param color] (0 red KMTK, 1 blue MERSEK, 2 green EVERGRIN) in
## wear [param variant], its top-left at [param top_left].
static func crate(ci: CanvasItem, atlas: Texture2D, color: int, variant: int, top_left: Vector2,
		modulate: Color = Color.WHITE) -> void:
	if atlas == null:
		ci.draw_rect(Rect2(top_left, BOX), LANE[clampi(color, 0, 2)])
		return
	var cell := (BOX + Vector2.ONE * ATLAS_PAD * 2.0)
	var src := Rect2(Vector2(posmod(variant, VARIANTS) * cell.x, clampi(color, 0, 2) * cell.y) * ATLAS_SCALE, cell * ATLAS_SCALE)
	ci.draw_texture_rect_region(atlas, Rect2(top_left - Vector2.ONE * ATLAS_PAD, cell), src, modulate)


# --- The cargo ship -----------------------------------------------------------------


## The cargo ship under a totem: deck at [param deck] (its middle),
## [param w] wide, a stripe in the seat colour [param col]. The hull reaches
## [constant HULL_H] below the deck and floats with its waterline (the white
## boot-top line) [constant WATERLINE] below it: dark plating above, red
## antifouling below, a raised bow with a bulb under the water. With room
## (w >= [constant HULL_W]) the bridge, funnel and mast stand at the stern,
## clear of the totem, and a foremast at the bow.
static func hull(ci: CanvasItem, xf: Transform2D, deck: Vector2, w: float, col: Color) -> void:
	ci.draw_set_transform_matrix(xf * Transform2D(0.0, deck))
	var parts := _hull_parts(w)
	var l := -w * 0.5
	var r := w * 0.5
	var wl := WATERLINE
	var roomy := w >= HULL_W - 0.5
	if roomy:
		_bridge(ci, -BOX.x * 0.5 - BRIDGE_GAP - BRIDGE_W, col)
		# Foremast with its lamp, on the open foredeck.
		ci.draw_rect(Rect2(r - 16, -30, 1.6, 24), Color("5a606c"))
		ci.draw_rect(Rect2(r - 20, -24, 9.6, 1.2), Color("5a606c"))
		fill_ellipse(ci, Vector2(r - 15.2, -31), Vector2(1.6, 1.6), Color("ffe9a8"))
		round_box(ci, Rect2(r - 30, -10, 9, 5), 1.5, Color("3a4150"))
	var body: PackedVector2Array = parts[0]
	CekihLook.gradient_polygon(ci, body, Rect2(l - 4, -8, w + 18, wl + 8),
			CekihLook.gradient(PackedColorArray([Color("50607e"), Color("2b3650"), Color("19203a")]), PackedFloat32Array([0.0, 0.25, 1.0])))
	for piece: PackedVector2Array in parts[1]:
		ci.draw_colored_polygon(piece, Color("9a2f22"))
	for piece: PackedVector2Array in parts[4]:
		ci.draw_colored_polygon(piece, Color(0, 0, 0, 0.28))
	for piece: PackedVector2Array in parts[2]:
		ci.draw_colored_polygon(piece, Color("eef1f5"))
	for piece: PackedVector2Array in parts[3]:
		ci.draw_colored_polygon(piece, col)
	# Plate seams, the hawse pipe and the draft marks at the bow, the name.
	var i := l + 22.0
	while i < r - 10.0:
		ci.draw_rect(Rect2(i, 1.5 - (i - l) / (w + 10.0) * 6.0, 1.0, wl - 4.0 + (i - l) / (w + 10.0) * 6.0), Color(0, 0, 0, 0.22))
		i += 24.0
	fill_ellipse(ci, Vector2(r - 4, 2.5), Vector2(3.2, 2.2), Color("0b0e16"))
	ci.draw_line(Vector2(r - 4, 4.5), Vector2(r - 2, 12), Color(0.3, 0.12, 0.08, 0.6), 1.2, true)
	for k in 5:
		ci.draw_rect(Rect2(r - 6.5, wl - 9.0 + k * 3.6, 2.6, 0.9), Color(1, 1, 1, 0.7))
	ci.draw_string(open_sans(800), Vector2(-BOX.x * 0.5 + 4, 20.0), "JJ LINES", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.94, 0.95, 0.98, 0.85))
	var edge := body.duplicate()
	edge.append(body[0])
	ci.draw_polyline(edge, Color(0.02, 0.03, 0.06, 0.95), 1.4, true)
	# The deck edge catching the light, then the rail.
	ci.draw_line(Vector2(l + 1, -1.2), Vector2(r + 9, -6.4), Color(0.75, 0.82, 0.95, 0.55), 1.1, true)
	var rail := Color(0.9, 0.92, 0.96, 0.8)
	var rail_l := (-BOX.x * 0.5 - BRIDGE_GAP) if roomy else l + 1.0
	ci.draw_line(Vector2(rail_l, -6 - (rail_l - l) / (w + 10.0) * 5.5), Vector2(r + 8, -11.5), rail, 0.9, true)
	var px := rail_l + 1.0
	while px < r + 7.0:
		var yy := -1.5 - (px - l) / (w + 10.0) * 5.5
		ci.draw_line(Vector2(px, yy), Vector2(px, yy - 4.8), rail, 0.8, true)
		px += 7.0
	ci.draw_set_transform_matrix(xf)


## The stern superstructure, its left edge at [param bx] on the deck (y 0):
## a white block of cabins with a row of windows per deck, an orange
## lifeboat, the wheelhouse with its glass and wings on top, the funnel in
## the seat colour [param col], and the mast with its radar.
static func _bridge(ci: CanvasItem, bx: float, col: Color) -> void:
	var bw := BRIDGE_W
	var levels := 7
	var lh := 7.0
	var top := -levels * lh
	var steel := Color("2d323c")
	# Mast and radar, behind the funnel.
	ci.draw_rect(Rect2(bx + 19.5, top - 24, 1.4, 20), Color("5a606c"))
	ci.draw_rect(Rect2(bx + 15.5, top - 20, 9.4, 1.2), Color("5a606c"))
	ci.draw_rect(Rect2(bx + 18.0, top - 26, 4.4, 1.6), Color("e8ebf0"))
	# Funnel: steel, the seat band, a black top.
	ci.draw_rect(Rect2(bx + 3, top - 16, 11, 16), steel)
	ci.draw_rect(Rect2(bx + 3, top - 12, 11, 5), col)
	ci.draw_rect(Rect2(bx + 3, top - 12, 3, 5), Color(1, 1, 1, 0.3))
	ci.draw_rect(Rect2(bx + 3, top - 17, 11, 1.8), Color("0c0d10"))
	# The cabin block, its shaded far side, a window row per deck.
	ci.draw_rect(Rect2(bx, top, bw, -top), Color("e9ecf0"))
	ci.draw_rect(Rect2(bx + bw * 0.62, top, bw * 0.38, -top), Color("c6cad3"))
	for lv in levels - 1:
		var y := top + lh * (lv + 1) + 2.0
		ci.draw_rect(Rect2(bx, y - 2.0, bw, 0.6), Color(0.3, 0.33, 0.4, 0.35))
		var wx := bx + 2.2
		while wx < bx + bw - 2.0:
			ci.draw_rect(Rect2(wx, y, 1.9, 2.4), Color("33404f"))
			wx += 3.4
	round_box(ci, Rect2(bx + 1.5, top + lh * 4 + 1.2, 12, 3.8), 1.9, ORANGE)
	# The wheelhouse: wider than the block (the wings), all glass.
	ci.draw_rect(Rect2(bx - 3, top - 2, bw + 6, 8), Color("f2f4f7"))
	ci.draw_rect(Rect2(bx - 2.2, top + 0.2, bw + 4.4, 3.8), Color("1f2d40"))
	ci.draw_rect(Rect2(bx, top + 0.6, 7, 0.9), Color(1, 1, 1, 0.55))
	ci.draw_rect(Rect2(bx - 3, top - 3, bw + 6, 1.4), steel)
	ci.draw_rect(Rect2(bx, top, bw, -top), Color(0.04, 0.05, 0.07, 0.7), false, 0.8)


## The hull outline and its bands, cut to the hull, per width (cached):
## [outline, red bottom pieces, boot-top pieces, seat stripe pieces,
## shadow under the boot-top].
static func _hull_parts(w: float) -> Array:
	var key := int(w * 10.0)
	if _hull_cache.has(key):
		return _hull_cache[key]
	var h := HULL_H
	var wl := WATERLINE
	var l := -w * 0.5
	var r := w * 0.5
	# Deck (the bow sheered up), the flared stem down to the waterline, the
	# bulb under it, the flat bottom, the rounded stern.
	var body := PackedVector2Array([Vector2(l, -2), Vector2(r + 10, -7)])
	body.append_array(quad(Vector2(r + 10, -7), Vector2(r + 6, wl * 0.55), Vector2(r + 1, wl + 1)).slice(1))
	body.append_array(quad(Vector2(r + 1, wl + 1), Vector2(r + 10, wl + 7), Vector2(r + 1, h - 5)).slice(1))
	body.append_array(quad(Vector2(r + 1, h - 5), Vector2(r - 1, h), Vector2(r - 8, h)).slice(1))
	body.append(Vector2(l + 12, h))
	body.append_array(quad(Vector2(l + 12, h), Vector2(l + 1, h - 3), Vector2(l - 2, wl - 2)).slice(1))
	body.append(Vector2(l - 2, 2))
	var band := func(y0: float, y1: float) -> Array:
		var rect := PackedVector2Array([Vector2(l - 14, y0), Vector2(r + 16, y0), Vector2(r + 16, y1), Vector2(l - 14, y1)])
		return Geometry2D.intersect_polygons(body, rect)
	var parts := [body, band.call(wl + 1.4, h + 2.0), band.call(wl - 0.8, wl + 1.4), band.call(4.0, 7.0),
		band.call(wl + 1.4, wl + 4.0)]
	_hull_cache[key] = parts
	return parts


# --- The cowgirl --------------------------------------------------------------------


## The cowgirl (the 2D stand-in for Koboi), her feet (or seat) at [param at].
## [param o]: t (seconds), sit, col (bandana and hat band), arm ("rest",
## "nose", "inspect", "flick", "wave", "dance"), mood ("happy", "squint",
## "sad"), s (scale), dance, sq (landing squash), look (eyes sideways).
## Returns where her picking hand is, in xf's space (for the flicked booger).
static func girl(ci: CanvasItem, xf: Transform2D, at: Vector2, o: Dictionary) -> Vector2:
	var ts: float = o.get("t", 0.0)
	var sit: bool = o.get("sit", false)
	var col: Color = o.get("col", Color("e8261c"))
	var arm: String = o.get("arm", "rest")
	var mood: String = o.get("mood", "happy")
	var s: float = o.get("s", 1.0)
	var dance: bool = o.get("dance", false)
	var sq: float = o.get("sq", 0.0)
	var lk: float = o.get("look", 0.0)
	var t := Transform2D(0.0, Vector2(s, s), 0.0, at)
	if dance:
		t = t * Transform2D(0.0, Vector2(0, -absf(sin(ts * 9.0)) * 4.0))
	if sq != 0.0:
		t = t * Transform2D(0.0, Vector2(1.0 + sq, 1.0 - sq), 0.0, Vector2.ZERO)
	ci.draw_set_transform_matrix(xf * t)
	var hy := 0.0 if sit else -14.0
	var hp := sin(ts * 9.0) * 5.0 if dance else 0.0
	var bx := hp * 0.3
	var hx := bx
	var hc := hy - 32.0
	var shirt := Color("fff4e2")
	if not sit:
		fill_ellipse(ci, Vector2.ZERO, Vector2(13, 3.5), Color(0, 0, 0, 0.3))
	# Back hair and pigtails.
	blob(ci, Vector2(hx, hc), Vector2(14, 14), HAIR)
	blob(ci, Vector2(hx - 14, hc + 5), Vector2(5.5, 6.5), HAIR)
	blob(ci, Vector2(hx + 14, hc + 5), Vector2(5.5, 6.5), HAIR)
	fill_ellipse(ci, Vector2(hx - 5, hc - 6), Vector2(5, 4), Color(1, 0.8, 0.9, 0.5))
	# Legs and boots.
	var sw := sin(ts * 5.0) * 3.0 if sit else 0.0
	var legs: Array = [[Vector2(-4, hy + 1), Vector2(-5 + sw, hy + 13)], [Vector2(4, hy + 1), Vector2(5 - sw, hy + 13)]] if sit \
			else [[Vector2(-4 + hp, hy), Vector2(-6, 0)], [Vector2(4 + hp, hy), Vector2(6, 0)]]
	for leg: Array in legs:
		var a: Vector2 = leg[0]
		var b: Vector2 = leg[1]
		_limb(ci, a, (a + b) * 0.5, b, SKIN)
		blob(ci, Vector2(b.x + (-1.0 if b.x < 0 else 1.0), b.y - 1), Vector2(3.8, 3), Color("8a4b23"), 1.6)
	# Skirt.
	var skirt := PackedVector2Array([Vector2(-10 + hp, hy + 3), Vector2(10 + hp, hy + 3), Vector2(7 + bx, hy - 6), Vector2(-7 + bx, hy - 6)])
	ci.draw_colored_polygon(skirt, Color("3d6fd6"))
	_closed(ci, skirt, INK, 2.0)
	# Torso: shirt, vest, bandana.
	round_box(ci, Rect2(bx - 8, hy - 21, 16, 17), 5, shirt, INK, 2)
	round_box(ci, Rect2(bx - 8, hy - 20, 5, 15), 2, Color("b0622e"))
	round_box(ci, Rect2(bx + 3, hy - 20, 5, 15), 2, Color("b0622e"))
	var scarf := PackedVector2Array([Vector2(bx - 6, hy - 21), Vector2(bx + 6, hy - 21), Vector2(bx, hy - 13)])
	ci.draw_colored_polygon(scarf, col)
	_closed(ci, scarf, INK, 1.5)
	# The other arm.
	var s_r := Vector2(bx + 8, hy - 18)
	var o_r := Vector2(bx + 12, hy + 1) if sit else Vector2(bx + 11, hy - 3)
	if dance:
		o_r = Vector2(bx + 14, hy - 8)
	_limb(ci, s_r, Vector2(s_r.x + 5, (s_r.y + o_r.y) * 0.5), o_r, shirt)
	blob(ci, o_r, Vector2(2.8, 2.8), SKIN, 1.5)
	# Head and fringe.
	blob(ci, Vector2(hx, hc), Vector2(11.5, 11.5), SKIN)
	fill_ellipse(ci, Vector2(hx - 3.5, hc - 2), Vector2(5, 4), Color(1, 0.95, 0.9, 0.5))
	var fringe := PackedVector2Array()
	for i in 13:
		var a := PI * (1.02 + 0.96 * i / 12.0)
		fringe.append(Vector2(hx, hc) + Vector2(cos(a), sin(a)) * 11.5)
	fringe.append_array(quad(fringe[fringe.size() - 1], Vector2(hx + 5, hc - 3), Vector2(hx + 1, hc - 5), 5).slice(1))
	# Its last point would land on the first: leave it off, the fill closes the shape.
	fringe.append_array(quad(Vector2(hx + 1, hc - 5), Vector2(hx - 4, hc - 2), Vector2(hx - 11.5, hc - 1), 5).slice(1, 5))
	ci.draw_colored_polygon(fringe, HAIR)
	# Hat.
	blob(ci, Vector2(hx, hc - 10), Vector2(17, 4.2), Color("9a5a2b"))
	var crown := PackedVector2Array([Vector2(hx - 9, hc - 10), Vector2(hx - 8, hc - 21)])
	crown.append_array(quad(Vector2(hx - 8, hc - 21), Vector2(hx - 4, hc - 23), Vector2(hx, hc - 19), 4).slice(1))
	crown.append_array(quad(Vector2(hx, hc - 19), Vector2(hx + 4, hc - 23), Vector2(hx + 8, hc - 21), 4).slice(1))
	crown.append(Vector2(hx + 9, hc - 10))
	ci.draw_colored_polygon(crown, Color("b56a33"))
	_closed(ci, crown, INK, 2.0)
	ci.draw_rect(Rect2(hx - 8.6, hc - 14, 17.2, 3.2), col)
	# Face.
	if mood == "squint":
		ci.draw_line(Vector2(hx - 6 + lk, hc + 1), Vector2(hx - 3 + lk, hc + 1), INK, 1.8, true)
		ci.draw_line(Vector2(hx + 3 + lk, hc + 1), Vector2(hx + 6 + lk, hc + 1), INK, 1.8, true)
	else:
		fill_ellipse(ci, Vector2(hx - 4.5 + lk, hc + 1), Vector2(1.6, 2.3), INK)
		fill_ellipse(ci, Vector2(hx + 4.5 + lk, hc + 1), Vector2(1.6, 2.3), INK)
	if mood == "sad":
		ci.draw_line(Vector2(hx - 7, hc - 3), Vector2(hx - 3, hc - 4.5), INK, 1.5, true)
		ci.draw_line(Vector2(hx + 7, hc - 3), Vector2(hx + 3, hc - 4.5), INK, 1.5, true)
	fill_ellipse(ci, Vector2(hx - 8, hc + 5), Vector2(2.4, 1.6), Color(1, 0.47, 0.59, 0.5))
	fill_ellipse(ci, Vector2(hx + 8, hc + 5), Vector2(2.4, 1.6), Color(1, 0.47, 0.59, 0.5))
	if mood == "sad":
		ci.draw_arc(Vector2(hx, hc + 9.5), 3.0, PI * 1.15, PI * 1.85, 8, INK, 1.6, true)
	elif mood == "squint":
		ci.draw_arc(Vector2(hx + 1, hc + 6.5), 1.8, 0.0, TAU, 10, INK, 1.6, true)
	else:
		ci.draw_arc(Vector2(hx, hc + 5), 3.2, PI * 0.15, PI * 0.85, 8, INK, 1.6, true)
	fill_ellipse(ci, Vector2(hx, hc + 3.2), Vector2(1.2, 0.9), Color("e9a98a"))
	# The picking arm, in front.
	var s_l := Vector2(bx - 8, hy - 18)
	var hd: Vector2
	var fg := Vector2.INF
	var booger := false
	match arm:
		"nose":
			var wig := sin(ts * 16.0) * 0.8
			hd = Vector2(hx - 2.2, hc + 6.4 + wig)
			fg = Vector2(hx - 0.6, hc + 3.4 + wig)
		"inspect":
			hd = Vector2(hx - 11, hc + 1)
			fg = Vector2(hx - 11, hc - 3.6)
			booger = true
		"flick":
			hd = Vector2(hx - 21, hc + 3)
			fg = Vector2(hx - 25, hc + 1)
		"wave":
			hd = Vector2(bx - 17 + sin(ts * 13.0) * 4.0, hy - 36)
		"dance":
			hd = Vector2(bx - 14, hy - 31 + sin(ts * 9.0) * 4.0)
		_:
			hd = Vector2(bx - 12, hy + 1) if sit else Vector2(bx - 11, hy - 3)
	_limb(ci, s_l, Vector2(s_l.x - 6, (s_l.y + hd.y) * 0.5 + 3), hd, shirt)
	if fg != Vector2.INF:
		ci.draw_line(hd, fg, INK, 3.2, true)
		ci.draw_line(hd, fg, SKIN, 1.6, true)
	blob(ci, hd, Vector2(2.9, 2.9), SKIN, 1.5)
	if booger:
		blob(ci, fg - Vector2(0, 1.6), Vector2(1.9, 1.6), Color("9bd35a"), 1.0)
	ci.draw_set_transform_matrix(xf)
	return t * hd


static func _limb(ci: CanvasItem, a: Vector2, m: Vector2, b: Vector2, sleeve: Color) -> void:
	var pts := quad(a, m, b, 6)
	ci.draw_polyline(pts, INK, 6.6, true)
	ci.draw_polyline(pts, sleeve, 3.6, true)


static func _closed(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	var p := pts.duplicate()
	p.append(pts[0])
	ci.draw_polyline(p, col, w, true)


## A five-point yellow star (the dizzy stars on a wrong press).
static func star(ci: CanvasItem, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		var rr := r * 0.45 if i % 2 else r
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, YELLOW)
	_closed(ci, pts, INK, 1.8)


# --- Marks ---------------------------------------------------------------------------


## A player's name chip in their seat colour [param col], tipped -4 degrees
## (CEKIH's), centred on [param at] (in xf's space).
static func tag(ci: CanvasItem, xf: Transform2D, at: Vector2, name: String, col: Color) -> void:
	ci.draw_set_transform_matrix(xf * Transform2D(-0.07, at))
	var f := bungee()
	var tw := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
	round_box(ci, Rect2(-tw * 0.5, -13, tw, 29), 8, INK)
	round_box(ci, Rect2(-tw * 0.5, -16, tw, 29), 8, INK)
	round_box(ci, Rect2(-tw * 0.5 + 3, -13, tw - 6, 23), 6, col)
	outlined(ci, f, Vector2(-tw * 0.5, 4.5), name, 16, Color.WHITE, 4, INK, HORIZONTAL_ALIGNMENT_CENTER, tw)
	ci.draw_set_transform_matrix(xf)


## The red X of a wrong press over the bottom container, with the name chip,
## drawn [param scale] times its size (it pops in).
static func cross_mark(ci: CanvasItem, xf: Transform2D, at: Vector2, scale: float, name: String, col: Color) -> void:
	var base := xf * Transform2D(0.0, Vector2(scale, scale), 0.0, at)
	for a: float in [0.42, -0.42]:
		ci.draw_set_transform_matrix(base * Transform2D(a, Vector2.ZERO))
		round_box(ci, Rect2(-52, -10, 104, 20), 10, INK)
		round_box(ci, Rect2(-48.5, -6.5, 97, 13), 6.5, WRONG)
	tag(ci, base, Vector2.ZERO, name, col)
	ci.draw_set_transform_matrix(xf)


## CEKIH's right mark: a white ring inked both sides in a yellow glow,
## radius [param r], with the name chip under it.
static func ring_mark(ci: CanvasItem, xf: Transform2D, at: Vector2, scale: float, r: float, name: String, col: Color) -> void:
	var base := xf * Transform2D(0.0, Vector2(scale, scale), 0.0, at)
	ci.draw_set_transform_matrix(base)
	for k in 6:
		ci.draw_arc(Vector2.ZERO, r + 8.5 + 2.0 * k, 0.0, TAU, 48, Color(1, 0.84, 0, 0.48 * (1.0 - k / 6.0)), 2.5, true)
	ci.draw_arc(Vector2.ZERO, r + 6.5, 0.0, TAU, 48, INK, 4.0, true)
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color.WHITE, 9.0, true)
	ci.draw_arc(Vector2.ZERO, r - 6.5, 0.0, TAU, 48, INK, 4.0, true)
	tag(ci, base, Vector2(0, r + 22.0), name, col)
	ci.draw_set_transform_matrix(xf)
