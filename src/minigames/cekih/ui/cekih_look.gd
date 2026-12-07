## CEKIH's look, shared by its parts: the colours, fonts and drawing helpers
## of the "CEKIH — Desain Gameplay" design (Bungee for titles, numbers and
## labels; Nunito for small text; thick dark outlines everywhere). Every
## size here is in the design's 1280x720 px.
##
## Example (inside a Control's _draw):
##   CekihLook.outlined_text(self, CekihLook.bungee(), Vector2(10, 40), "P1", 30,
##           CekihLook.CREAM, 7)
##   CekihLook.fill_ellipse(self, Rect2(0, 0, 80, 50), CekihLook.INK)
class_name CekihLook
extends RefCounted

const FONT_BUNGEE := "res://assets/fonts/Bungee-Regular.ttf"
const FONT_NUNITO := "res://assets/fonts/Nunito-Variable.ttf"

## The outline colour of everything.
const INK := Color("0b0620")
const WHITE := Color("ffffff")
const CREAM := Color("fbeec2")
const YELLOW := Color("ffe14a")
const PINK := Color("ff3cc8")
const CYAN := Color("00e5ff")
const LOW_RED := Color("ff3b3b")

## Lanes 0, 1, 2: red, blue, green (the dingdong buttons, the lane marks).
const LANE_COLORS: Array[Color] = [Color("ff3b3b"), Color("2f86ff"), Color("2fd968")]
const LANE_DARK: Array[Color] = [Color("9e0f1a"), Color("0f3a96"), Color("0c7432")]
const LANE_LIGHT: Array[Color] = [Color("ff9a8a"), Color("9cc8ff"), Color("a6f5bf")]

## Player colours by slot 1..8 (P1 red ... P8 yellow): main, light, dark.
const SLOT_COLORS: Array[Color] = [Color("e8261c"), Color("2a7de1"), Color("2fb43a"), Color("e8a012"),
		Color("8a3ce0"), Color("ff3cc8"), Color("12b5b0"), Color("d9c21a")]
const SLOT_LIGHT: Array[Color] = [Color("ff7a5c"), Color("7fb6ff"), Color("8ae68f"), Color("ffd36b"),
		Color("c49bff"), Color("ff9be6"), Color("7fe9e5"), Color("fff07a")]
const SLOT_DARK: Array[Color] = [Color("a3120c"), Color("16479a"), Color("17731f"), Color("9c6608"),
		Color("561f99"), Color("a61583"), Color("0a6e6b"), Color("8a7a08")]
## Bots: gunmetal grey whatever their slot.
const BOT_COLOR := Color("59607a")
const BOT_LIGHT := Color("a3abc8")
const BOT_DARK := Color("2e3344")

static var _bungee: Font
static var _nunito: Dictionary = {}
static var _gradients: Dictionary = {}
static var _ellipses: Dictionary = {}


## Bungee, for titles, numbers and labels.
static func bungee() -> Font:
	if _bungee == null:
		_bungee = load(FONT_BUNGEE)
	return _bungee


## Nunito at [param weight] (800 or 900 in the design), for small text.
static func nunito(weight: int = 800) -> FontVariation:
	if not _nunito.has(weight):
		var f := FontVariation.new()
		f.base_font = load(FONT_NUNITO)
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_nunito[weight] = f
	return _nunito[weight]


## A participant's colours: main, light, dark.
static func player_colors(slot: int, is_bot: bool) -> Array[Color]:
	if is_bot:
		return [BOT_COLOR, BOT_LIGHT, BOT_DARK]
	var i := clampi(slot - 1, 0, SLOT_COLORS.size() - 1)
	return [SLOT_COLORS[i], SLOT_LIGHT[i], SLOT_DARK[i]]


## A Label in [param font] with a dark outline, as the design's
## -webkit-text-stroke with paint-order stroke (half the stroke shows).
static func label(text: String, font: Font, font_size: int, color: Color, stroke: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if stroke > 0:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", stroke)
	return l


## Gives [param l] a hard shadow, offset [param offset], outlined like the text.
static func shadow(l: Label, color: Color, offset: Vector2, outline: int) -> void:
	l.add_theme_color_override("font_shadow_color", color)
	l.add_theme_constant_override("shadow_offset_x", int(offset.x))
	l.add_theme_constant_override("shadow_offset_y", int(offset.y))
	l.add_theme_constant_override("shadow_outline_size", outline)


## Draws [param text] with its top-left at [param top_left] in a line box
## [param font_size] tall (CSS line-height 1), outlined [param stroke] px.
## [param shadow] draws the whole thing again behind, offset.
static func outlined_text(ci: CanvasItem, font: Font, top_left: Vector2, text: String, font_size: int,
		color: Color, stroke: int, shadow_offset: Vector2 = Vector2.ZERO) -> void:
	var base := Vector2(top_left.x, top_left.y + baseline(font, font_size))
	if shadow_offset != Vector2.ZERO:
		if stroke > 0:
			ci.draw_string_outline(font, base + shadow_offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, stroke, INK)
		ci.draw_string(font, base + shadow_offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	if stroke > 0:
		ci.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, stroke, INK)
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## The width [param text] takes.
static func text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Where the baseline sits below the top of a line box [param font_size]
## tall (the font's height centred in it, as CSS does).
static func baseline(font: Font, font_size: int) -> float:
	var asc := font.get_ascent(font_size)
	var desc := font.get_descent(font_size)
	return (font_size - (asc + desc)) * 0.5 + asc


## A rounded box, as the design's divs: [param border] px of [param edge].
static func box(bg: Color, radius: float, border: int = 0, edge: Color = INK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(int(radius))
	s.set_border_width_all(border)
	s.border_color = edge
	s.anti_aliasing = true
	return s


## The outline of an ellipse filling [param rect], as a polygon.
static func ellipse(rect: Rect2, points: int = 48) -> PackedVector2Array:
	var key := "%d" % points
	if not _ellipses.has(key):
		var unit := PackedVector2Array()
		for i in points:
			var a := TAU * i / points
			unit.append(Vector2(cos(a), sin(a)))
		_ellipses[key] = unit
	var unit_pts: PackedVector2Array = _ellipses[key]
	var c := rect.get_center()
	var r := rect.size * 0.5
	var out := PackedVector2Array()
	out.resize(unit_pts.size())
	for i in unit_pts.size():
		out[i] = c + unit_pts[i] * r
	return out


static func fill_ellipse(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	ci.draw_colored_polygon(ellipse(rect), color)


## An ellipse filled with a gradient texture (see [method gradient]).
static func gradient_ellipse(ci: CanvasItem, rect: Rect2, tex: Texture2D, modulate: Color = Color.WHITE) -> void:
	gradient_polygon(ci, ellipse(rect), rect, tex, modulate)


## [param points] filled with [param tex] stretched over [param rect].
static func gradient_polygon(ci: CanvasItem, points: PackedVector2Array, rect: Rect2, tex: Texture2D,
		modulate: Color = Color.WHITE) -> void:
	var uvs := PackedVector2Array()
	uvs.resize(points.size())
	for i in points.size():
		uvs[i] = (points[i] - rect.position) / rect.size
	ci.draw_colored_polygon(points, modulate, uvs, tex)


## A dark ring around an ellipse, [param width] px wide, centred on its edge.
static func ellipse_ring(ci: CanvasItem, rect: Rect2, color: Color, width: float) -> void:
	var pts := ellipse(rect)
	pts.append(pts[0])
	ci.draw_polyline(pts, color, width, true)


## A gradient texture: [param colors] at [param offsets] (0..1). Linear from
## [param from] to [param to] (uv), or radial centred at [param from]
## reaching [param to]. Made once per set of arguments.
static func gradient(colors: PackedColorArray, offsets: PackedFloat32Array, radial: bool = false,
		from: Vector2 = Vector2(0.5, 0.0), to: Vector2 = Vector2(0.5, 1.0)) -> GradientTexture2D:
	var key := "%s|%s|%s|%s|%s" % [colors, offsets, radial, from, to]
	if not _gradients.has(key):
		var g := Gradient.new()
		g.offsets = offsets
		g.colors = colors
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
		t.fill_from = from
		t.fill_to = to
		_gradients[key] = t
	return _gradients[key]


## [param poly] (in % of [param rect], 0..1) placed over [param rect].
static func clip_polygon(rect: Rect2, poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(rect.position + p * rect.size)
	return out


## A four-point sparkle filling [param rect].
static func sparkle(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	ci.draw_colored_polygon(clip_polygon(rect, PackedVector2Array([Vector2(0.5, 0), Vector2(0.61, 0.38),
			Vector2(1, 0.5), Vector2(0.61, 0.62), Vector2(0.5, 1), Vector2(0.39, 0.62), Vector2(0, 0.5),
			Vector2(0.39, 0.38)])), color)
