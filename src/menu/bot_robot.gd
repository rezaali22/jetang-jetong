## The three "Lawan Bot" robots, drawn from the clickable prototype's SVGs
## (viewBox 220x250), each standing on a purple pedestal:
##   SLEEPY - green, in a nightcap: breathing slowly, head swaying, eyes
##            shut, yawning now and then, Z's floating up;
##   EAGER  - orange, in a headband: hopping, pumping both fists, eyes wide,
##            antenna flashing, headband tails flapping, a sweat drop;
##   BOSS   - red, arms crossed, sunglasses with a glint, angry brows:
##            leaning in, antenna pulsing, steam puffing from its ears.
## [method react] plays the pick reaction once: SLEEPY squashes, EAGER
## jumps, BOSS shakes.
## The picture keeps its shape and sits centred in the control's rect.
## Under reduced motion it stands still.
##
## Each moving part is its own [Node2D], drawn once; a frame only moves,
## turns, scales or fades those nodes, so nothing is redrawn while it plays.
##
## Example:
##   var bot := BotRobot.new(BotRobot.Kind.EAGER, Color("f06f0e"))
##   bot.custom_minimum_size = Vector2(220, 250)
##   column.add_child(bot)
##   bot.react()
class_name BotRobot
extends Control

enum Kind { SLEEPY, EAGER, BOSS }

## The prototype's viewBox.
const VIEW := Vector2(220, 250)
const INK := Color("3c1361")
const STROKE := 5.0
const GLOW := Color("5ff5e6")
const SCREEN := Color("2a1650")
const CAP := Color("7fb2ff")
const BAND_SHINE := Color("ffe27a")
const SWEAT := Color("8fd8ff")
const PINK := Color("ff5c7a")
const SHADES := Color("111018")
const PEDESTAL := Color("5a2fa0")
const FLOOR_SHADOW := Color(0.118, 0.055, 0.239, 0.55)
## Segments per quadratic curve.
const CURVE_STEPS := 12
## Where the whole robot squashes, jumps or shakes about when picked.
const REACT_ORIGIN := Vector2(110, 125)
## How long each kind's pick reaction lasts (seconds).
const REACT_TIME: Array[float] = [0.9, 0.7, 0.6]
## SLEEPY's Z's: x, font size, delay (seconds).
const ZS: Array = [[168.0, 18, 0.0], [180.0, 24, 0.8], [194.0, 30, 1.6]]
## SLEEPY's squash when picked: keyframe times, then scales.
const SQUASH_TIMES: Array[float] = [0.0, 0.4, 0.7, 1.0]
const SQUASH: Array[Vector2] = [Vector2.ONE, Vector2(0.92, 1.14), Vector2(1.04, 0.96), Vector2.ONE]
## BOSS's shake when picked: keyframe times, then x offsets.
const SHAKE_TIMES: Array[float] = [0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.0]
const SHAKE: Array[float] = [0.0, -6.0, 6.0, -5.0, 5.0, -3.0, 0.0]
## BOSS's steam puffs: x, radius, delay (seconds).
const STEAM: Array = [[34.0, 8.0, 0.0], [186.0, 8.0, 0.5], [26.0, 6.0, 0.9], [194.0, 6.0, 1.3]]

## Outlines parsed once from the SVG path strings, shared by every robot.
static var _paths: Dictionary = {}
## Rounded rectangles, by "colour/radius/stroked".
static var _boxes: Dictionary = {}

## Which robot (set before it enters the tree).
var kind: Kind = Kind.EAGER
## Its body colour.
var color: Color = PlayUi.ORANGE

var _time := 0.0
## Seconds into the pick reaction; below 0 when none is playing.
var _react_t := -1.0
var _still := false
## viewBox -> control: scaled and centred on resize.
var _view: Node2D
## Moving parts and where each rests (position relative to its parent).
var _parts: Dictionary = {}
var _rest: Dictionary = {}
var _zs: Array[Node2D] = []
var _steam: Array[Node2D] = []


func _init(p_kind: Kind = Kind.EAGER, p_color: Color = PlayUi.ORANGE) -> void:
	kind = p_kind
	color = p_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = Node2D.new()
	add_child(_view)
	_part(&"", _view, Vector2.ZERO, Vector2.ZERO, func(ci: CanvasItem) -> void:
		_oval(ci, Vector2(110, 236), Vector2(86, 18), FLOOR_SHADOW, false)
		_oval(ci, Vector2(110, 230), Vector2(78, 14), PEDESTAL, true))
	var react_node := _part(&"react", _view, REACT_ORIGIN, Vector2.ZERO)
	match kind:
		Kind.SLEEPY:
			_build_sleepy(react_node)
		Kind.EAGER:
			_build_eager(react_node)
		Kind.BOSS:
			_build_boss(react_node)


func _ready() -> void:
	_still = JJUi.reduce_motion()
	_fit()
	_animate()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _view:
		_fit()


func _process(delta: float) -> void:
	if _still or not is_visible_in_tree():
		return
	_time += delta
	if _react_t >= 0.0:
		_react_t += delta
		if _react_t >= REACT_TIME[kind]:
			_react_t = -1.0
	_animate()


## Plays the pick reaction once (restarts it if one is playing). Nothing
## under reduced motion.
func react() -> void:
	if _still:
		return
	_react_t = 0.0


func _fit() -> void:
	var k := minf(size.x / VIEW.x, size.y / VIEW.y)
	_view.scale = Vector2(k, k)
	_view.position = (size - VIEW * k) * 0.5


# --- building: each part is drawn once -----------------------------------------

## A part turning, scaling or moving about [param origin] (viewBox
## coordinates), under [param parent] whose own origin is
## [param parent_origin]. [param paint] draws it in viewBox coordinates.
func _part(id: StringName, parent: Node2D, origin: Vector2, parent_origin: Vector2,
		paint: Callable = Callable()) -> Node2D:
	var n := Node2D.new()
	n.position = origin - parent_origin
	parent.add_child(n)
	if paint.is_valid():
		n.draw.connect(func() -> void:
			n.draw_set_transform(-origin)
			paint.call(n))
	if id != &"":
		_parts[id] = n
		_rest[id] = n.position
	return n


func _build_sleepy(root: Node2D) -> void:
	var breathe_o := Vector2(110, 214)
	var breathe := _part(&"breathe", root, breathe_o, REACT_ORIGIN, func(ci: CanvasItem) -> void:
		_arm(ci, "M66 170 Q48 188 52 210", color)
		_arm(ci, "M154 170 Q172 188 168 210", color)
		_torso(ci, color))
	var sway_o := Vector2(122, 144)
	var sway := _part(&"sway", breathe, sway_o, breathe_o, func(ci: CanvasItem) -> void:
		_head(ci)
		_stroke(ci, "M78 96 Q88 104 98 96 M122 96 Q132 104 142 96", GLOW, 5.0))
	_part(&"yawn", sway, Vector2(110, 115), sway_o, func(ci: CanvasItem) -> void:
		_oval(ci, Vector2(110, 115), Vector2(6, 4), GLOW, false))
	_part(&"", sway, sway_o, sway_o, func(ci: CanvasItem) -> void:
		_fill(ci, "M50 74 Q54 30 108 28 Q150 28 170 56 Q184 78 200 92 L190 102 Q176 84 164 76 Q130 62 50 74 Z", CAP)
		_stroke(ci, "M50 74 Q110 60 166 76", PlayUi.WHITE, 10.0)
		_stroke(ci, "M50 74 Q110 60 166 76", INK, STROKE)
		_disc(ci, Vector2(198, 100), 10.0, PlayUi.WHITE))
	for z: Array in ZS:
		var font_size: int = z[1]
		var base := Vector2(z[0], 46)
		# The letter's middle, so it grows about its own centre.
		var mid := base + Vector2(font_size * 0.3, -font_size * 0.35)
		var zn := _part(&"", root, mid, REACT_ORIGIN, func(ci: CanvasItem) -> void:
			var font := PlayUi.display_font(800)
			ci.draw_string_outline(font, base, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, INK)
			ci.draw_string(font, base, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PlayUi.WHITE))
		zn.set_meta(&"rest", zn.position)
		_zs.append(zn)


func _build_eager(root: Node2D) -> void:
	var hop_o := Vector2(110, 214)
	var hop := _part(&"hop", root, hop_o, REACT_ORIGIN)
	_part(&"pump_l", hop, Vector2(66, 168), hop_o, func(ci: CanvasItem) -> void:
		_arm(ci, "M66 168 Q44 150 46 122", color))
	_part(&"pump_r", hop, Vector2(154, 168), hop_o, func(ci: CanvasItem) -> void:
		_arm(ci, "M154 168 Q176 150 174 122", color))
	_part(&"", hop, hop_o, hop_o, func(ci: CanvasItem) -> void:
		_torso(ci, color)
		_stroke(ci, "M110 52 V30", INK, STROKE))
	_part(&"ant_on", hop, Vector2(110, 26), hop_o, func(ci: CanvasItem) -> void:
		_disc(ci, Vector2(110, 26), 8.0, PlayUi.YELLOW))
	_part(&"ant_off", hop, Vector2(110, 26), hop_o, func(ci: CanvasItem) -> void:
		_disc(ci, Vector2(110, 26), 8.0, PlayUi.WHITE))
	_part(&"", hop, hop_o, hop_o, func(ci: CanvasItem) -> void:
		_head(ci)
		ci.draw_circle(Vector2(88, 104), 10.0, GLOW, true, -1.0, true)
		ci.draw_circle(Vector2(132, 104), 10.0, GLOW, true, -1.0, true)
		ci.draw_circle(Vector2(91, 100), 3.0, PlayUi.WHITE, true, -1.0, true)
		ci.draw_circle(Vector2(135, 100), 3.0, PlayUi.WHITE, true, -1.0, true)
		_stroke(ci, "M94 118 Q110 128 126 118", GLOW, 5.0)
		_box(ci, Rect2(48, 70, 124, 20), 0.0, PlayUi.YELLOW)
		_stroke(ci, "M52 76 H168", BAND_SHINE, 3.0))
	_part(&"flap", hop, Vector2(170, 77), hop_o, func(ci: CanvasItem) -> void:
		_fill(ci, "M170 74 Q190 64 206 74 Q196 80 206 88 Q190 90 170 84 Z", PlayUi.YELLOW))
	_part(&"sweat", hop, Vector2(186, 61), hop_o, func(ci: CanvasItem) -> void:
		_fill(ci, "M186 52 Q194 64 186 70 Q178 64 186 52 Z", SWEAT))


func _build_boss(root: Node2D) -> void:
	var menace_o := Vector2(110, 214)
	var menace := _part(&"menace", root, menace_o, REACT_ORIGIN, func(ci: CanvasItem) -> void:
		_torso(ci, color)
		_box(ci, Rect2(66, 166, 88, 22), 11.0, color)
		_box(ci, Rect2(70, 178, 80, 20), 10.0, color)
		_stroke(ci, "M110 52 L104 38 L114 36 L106 20", INK, STROKE))
	_part(&"pulse", menace, Vector2(106, 18), menace_o, func(ci: CanvasItem) -> void:
		_disc(ci, Vector2(106, 18), 7.0, PINK))
	_part(&"", menace, menace_o, menace_o, func(ci: CanvasItem) -> void:
		_head(ci)
		_fill(ci, "M66 86 H154 V98 Q154 112 138 112 H124 Q114 112 110 102 Q106 112 96 112 H82 Q66 112 66 98 Z", SHADES))
	_part(&"shine", menace, Vector2(80, 99), menace_o, func(ci: CanvasItem) -> void:
		ci.draw_colored_polygon(_svg("M78 90 L90 90 L80 108 L70 108 Z")[0], PlayUi.WHITE))
	_part(&"", menace, menace_o, menace_o, func(ci: CanvasItem) -> void:
		_stroke(ci, "M72 74 L100 84 M148 74 L120 84", PINK, 6.0)
		_stroke(ci, "M96 124 Q114 128 128 116", GLOW, 5.0))
	for puff: Array in STEAM:
		var c := Vector2(puff[0], 56)
		var r: float = puff[1]
		var pn := _part(&"", root, c, REACT_ORIGIN, func(ci: CanvasItem) -> void:
			_disc(ci, c, r, PlayUi.WHITE))
		pn.set_meta(&"rest", pn.position)
		_steam.append(pn)


# --- a frame: move the parts -----------------------------------------------------

func _animate() -> void:
	match kind:
		Kind.SLEEPY:
			_p(&"breathe").scale = Vector2(1.0, 1.0 - 0.03 * _wave(3.0))
			_p(&"sway").rotation = deg_to_rad(-4.0 + 7.0 * _wave(4.0))
			var y := _yawn()
			_p(&"yawn").scale = Vector2(lerpf(1.0, 1.8, y), lerpf(1.0, 2.6, y))
			for i in _zs.size():
				var t := 0.4 if _still else fposmod(_time - float(ZS[i][2]), 2.4) / 2.4
				var z := _zs[i]
				z.position = (z.get_meta(&"rest") as Vector2) + Vector2(14.0 * t, lerpf(10.0, -30.0, t))
				z.scale = Vector2.ONE * lerpf(0.6, 1.1, t)
				z.modulate.a = t / 0.2 if t < 0.2 else 1.0 - (t - 0.2) / 0.8
		Kind.EAGER:
			var h := _hop(fposmod(_time, 0.8) / 0.8)
			_set_offset(&"hop", Vector2(0.0, h.y))
			_p(&"hop").scale = Vector2(h.x, h.z)
			var pump := _ping_pong(0.4)
			_p(&"pump_l").rotation = deg_to_rad(lerpf(-10.0, 12.0, pump))
			_p(&"pump_r").rotation = deg_to_rad(lerpf(-10.0, 12.0, 1.0 - pump))
			var yellow := _still or fposmod(_time, 0.6) < 0.3
			_p(&"ant_on").visible = yellow
			_p(&"ant_off").visible = not yellow
			var f := _ping_pong(0.3)
			var sx := lerpf(0.9, 1.05, f)
			var flap := _p(&"flap")
			flap.transform = Transform2D(Vector2(sx, sx * tan(deg_to_rad(lerpf(-6.0, 6.0, f)))), Vector2(0, 1), flap.position)
			var st := 0.3 if _still else fposmod(_time, 1.6) / 1.6
			_set_offset(&"sweat", Vector2(0.0, lerpf(-4.0, 18.0, st * st)))
			_p(&"sweat").modulate.a = _ease_in(st / 0.2) if st < 0.2 else 1.0 - _ease_in((st - 0.2) / 0.8)
		Kind.BOSS:
			var m := _wave(2.6)
			_set_offset(&"menace", Vector2(0.0, -3.0 * m))
			_p(&"menace").rotation = deg_to_rad(-2.0 * m)
			_p(&"pulse").scale = Vector2.ONE * (1.0 + 0.35 * _wave(1.0))
			var sh := 0.0 if _still else fposmod(_time, 2.4) / 2.4
			var glint := 0.0
			if sh >= 0.6:
				glint = lerpf(0.0, 0.6, (sh - 0.6) / 0.1) if sh < 0.7 else lerpf(0.6, 0.0, (sh - 0.7) / 0.3)
			_set_offset(&"shine", Vector2(70.0 * maxf(0.0, (sh - 0.6) / 0.4), 0.0))
			_p(&"shine").modulate.a = glint
			for i in _steam.size():
				var t := 0.3 if _still else fposmod(_time - float(STEAM[i][2]), 1.8) / 1.8
				var e := _ease_out(t)
				var puff := _steam[i]
				puff.position = (puff.get_meta(&"rest") as Vector2) + Vector2(0.0, lerpf(6.0, -26.0, e))
				puff.scale = Vector2.ONE * lerpf(0.5, 1.4, e)
				puff.modulate.a = _ease_out(t / 0.25) if t < 0.25 else 1.0 - _ease_out((t - 0.25) / 0.75)
	_animate_react()


## The pick reaction, on the whole robot (pedestal excluded).
func _animate_react() -> void:
	var node := _p(&"react")
	node.position = _rest[&"react"]
	node.rotation = 0.0
	node.scale = Vector2.ONE
	if _react_t < 0.0:
		return
	var t := _react_t / REACT_TIME[kind]
	match kind:
		Kind.SLEEPY:
			node.scale = _keys(t, SQUASH_TIMES, SQUASH)
		Kind.EAGER:
			if t < 0.35:
				var a := smoothstep(0.0, 1.0, t / 0.35)
				node.position.y += -40.0 * a
				node.rotation = deg_to_rad(-8.0 * a)
			elif t < 0.7:
				var a := smoothstep(0.0, 1.0, (t - 0.35) / 0.35)
				node.position.y += -40.0 * (1.0 - a)
				node.rotation = deg_to_rad(-8.0 * (1.0 - a))
				node.scale = Vector2.ONE.lerp(Vector2(1.08, 0.92), a)
			else:
				node.scale = Vector2(1.08, 0.92).lerp(Vector2.ONE, smoothstep(0.0, 1.0, (t - 0.7) / 0.3))
		Kind.BOSS:
			var x: float = _keys(t, SHAKE_TIMES, SHAKE, false)
			node.position.x += x


func _p(id: StringName) -> Node2D:
	return _parts[id] as Node2D


func _set_offset(id: StringName, d: Vector2) -> void:
	_p(id).position = (_rest[id] as Vector2) + d


# --- timing ------------------------------------------------------------------

## 0 -> 1 -> 0 over [param period] seconds, easing at both ends.
func _wave(period: float, delay: float = 0.0) -> float:
	if _still:
		return 0.0
	return 0.5 - 0.5 * cos(TAU * (_time - delay) / period)


## 0 -> 1 over [param half] seconds, then back (CSS "alternate").
func _ping_pong(half: float) -> float:
	if _still:
		return 0.5
	var t := fposmod(_time, half * 2.0) / half
	return smoothstep(0.0, 1.0, t if t < 1.0 else 2.0 - t)


## The yawn: shut until 70% of 4 s, open wide 80-90%, shut again.
func _yawn() -> float:
	if _still:
		return 0.0
	var t := fposmod(_time, 4.0) / 4.0
	if t < 0.7:
		return 0.0
	if t < 0.8:
		return smoothstep(0.7, 0.8, t)
	if t < 0.9:
		return 1.0
	return 1.0 - smoothstep(0.9, 1.0, t)


## A hop: (scale x, rise, scale y). Up and stretched at 25%, landed and
## squashed at 48%, still from 55%.
func _hop(t: float) -> Vector3:
	if _still:
		return Vector3(1, 0, 1)
	var rest := Vector3(1, 0, 1)
	var up := Vector3(0.97, -14.0, 1.03)
	var land := Vector3(1.05, 0.0, 0.95)
	if t < 0.25:
		return rest.lerp(up, smoothstep(0.0, 1.0, t / 0.25))
	if t < 0.48:
		return up.lerp(land, smoothstep(0.0, 1.0, (t - 0.25) / 0.23))
	if t < 0.55:
		return land.lerp(rest, smoothstep(0.0, 1.0, (t - 0.48) / 0.07))
	return rest


## Keyframes [param values] at [param times] (0-1), eased between each pair
## when [param smooth], else straight.
static func _keys(t: float, times: Array, values: Array, smooth: bool = true) -> Variant:
	for i in range(1, times.size()):
		if t <= times[i]:
			var a: float = (t - times[i - 1]) / (times[i] - times[i - 1])
			if smooth:
				a = smoothstep(0.0, 1.0, a)
			return lerp(values[i - 1], values[i], a)
	return values[values.size() - 1]


static func _ease_in(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c


static func _ease_out(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c)


# --- painting (runs once per part) ----------------------------------------------

## Neck, body and chest button: the same on every robot.
static func _torso(ci: CanvasItem, body: Color) -> void:
	_box(ci, Rect2(96, 140, 28, 14), 0.0, PlayUi.WHITE)
	_fill(ci, "M58 214 Q58 150 110 150 Q162 150 162 214 Z", body)
	_disc(ci, Vector2(110, 186), 8.0, PlayUi.WHITE)


## Ears, head and the dark face screen: the same on every robot.
static func _head(ci: CanvasItem) -> void:
	_box(ci, Rect2(36, 80, 16, 30), 6.0, PlayUi.WHITE)
	_box(ci, Rect2(168, 80, 16, 30), 6.0, PlayUi.WHITE)
	_box(ci, Rect2(48, 52, 124, 92), 26.0, PlayUi.WHITE)
	_plain_box(ci, Rect2(62, 66, 96, 64), 16.0, SCREEN)


## An arm: a thick ink line with the body colour inside it.
static func _arm(ci: CanvasItem, d: String, body: Color) -> void:
	_stroke(ci, d, INK, 16.0)
	_stroke(ci, d, body, 8.0)


## A filled outline with the ink stroke round it.
static func _fill(ci: CanvasItem, d: String, c: Color) -> void:
	for pts in _svg(d):
		ci.draw_colored_polygon(pts, c)
		var ring := pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, INK, STROKE, true)


## An open line with round ends.
static func _stroke(ci: CanvasItem, d: String, c: Color, width: float) -> void:
	for pts in _svg(d):
		ci.draw_polyline(pts, c, width, true)
		ci.draw_circle(pts[0], width * 0.5, c, true, -1.0, true)
		ci.draw_circle(pts[pts.size() - 1], width * 0.5, c, true, -1.0, true)


## A filled circle with the ink stroke round it.
static func _disc(ci: CanvasItem, c: Vector2, r: float, fill_color: Color) -> void:
	ci.draw_circle(c, r, fill_color, true, -1.0, true)
	ci.draw_arc(c, r, 0.0, TAU, 40, INK, STROKE, true)


## A filled oval, with the ink stroke round it when [param stroked].
static func _oval(ci: CanvasItem, c: Vector2, r: Vector2, fill_color: Color, stroked: bool) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, fill_color)
	if stroked:
		pts.append(pts[0])
		ci.draw_polyline(pts, INK, STROKE, true)


## A rounded rectangle, filled, with the ink stroke centred on its edge.
static func _box(ci: CanvasItem, r: Rect2, radius: float, fill_color: Color) -> void:
	ci.draw_style_box(_style(fill_color, radius, true), r.grow(STROKE * 0.5))


static func _plain_box(ci: CanvasItem, r: Rect2, radius: float, fill_color: Color) -> void:
	ci.draw_style_box(_style(fill_color, radius, false), r)


static func _style(fill_color: Color, radius: float, stroked: bool) -> StyleBoxFlat:
	var key := "%s/%s/%s" % [fill_color.to_html(), radius, stroked]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = fill_color
		s.anti_aliasing = true
		s.corner_detail = 8
		var outer := radius + (STROKE * 0.5 if stroked else 0.0)
		s.set_corner_radius_all(int(round(outer)))
		if stroked:
			s.border_color = INK
			s.set_border_width_all(int(STROKE))
		_boxes[key] = s
	return _boxes[key]


## The points of an SVG path string, one array per subpath. Absolute
## commands only (M, L, H, V, Q, Z): enough for the prototype's robots. A
## closed subpath does not repeat its first point.
static func _svg(d: String) -> Array[PackedVector2Array]:
	if _paths.has(d):
		return _paths[d]
	var re := RegEx.create_from_string("[MLHVQZ]|-?[0-9]*\\.?[0-9]+")
	var tokens := PackedStringArray()
	for m in re.search_all(d):
		tokens.append(m.get_string())
	var out: Array[PackedVector2Array] = []
	var cur := PackedVector2Array()
	var at := Vector2.ZERO
	var cmd := ""
	var i := 0
	while i < tokens.size():
		var tk := tokens[i]
		if "MLHVQZ".contains(tk):
			cmd = tk
			i += 1
			if cmd == "Z":
				if cur.size() > 2 and cur[cur.size() - 1].is_equal_approx(cur[0]):
					cur.remove_at(cur.size() - 1)
				if cur.size() > 1:
					out.append(cur)
				cur = PackedVector2Array()
			continue
		match cmd:
			"M":
				if cur.size() > 1:
					out.append(cur)
				cur = PackedVector2Array()
				at = Vector2(float(tokens[i]), float(tokens[i + 1]))
				cur.append(at)
				i += 2
				cmd = "L"
			"L":
				at = Vector2(float(tokens[i]), float(tokens[i + 1]))
				cur.append(at)
				i += 2
			"H":
				at.x = float(tk)
				cur.append(at)
				i += 1
			"V":
				at.y = float(tk)
				cur.append(at)
				i += 1
			"Q":
				var ctrl := Vector2(float(tokens[i]), float(tokens[i + 1]))
				var end := Vector2(float(tokens[i + 2]), float(tokens[i + 3]))
				for j in range(1, CURVE_STEPS + 1):
					var t := float(j) / CURVE_STEPS
					cur.append(at.lerp(ctrl, t).lerp(ctrl.lerp(end, t), t))
				at = end
				i += 4
			_:
				i += 1
	if cur.size() > 1:
		out.append(cur)
	_paths[d] = out
	return out
