## The moving pictures on the menu tickets ([MenuTicket]), drawn from the
## clickable prototype's SVGs in their own coordinates:
##   SOLO  - a kid bobbing and blinking, mashing a purple gamepad whose
##           buttons flash (120x110);
##   BOT   - a robot rocking side to side, eyes scanning and blinking,
##           mouth LEDs bouncing, the antenna flashing yellow and pink and a
##           heart pulsing on its chest (120x110);
##   GROUP - three kids hopping out of step under falling confetti
##           (140x110).
## The picture keeps its shape and sits centred in the control's rect.
## Under reduced motion it stands still.
##
## Each moving part is its own [Node2D], drawn once; a frame only moves,
## turns, scales or fades those nodes, so nothing is redrawn while it plays.
##
## Example:
##   var art := TicketIcon.new(TicketIcon.Kind.BOT)
##   art.custom_minimum_size = Vector2(118, 100)
##   panel.add_child(art)
class_name TicketIcon
extends Control

enum Kind { SOLO, BOT, GROUP }

const INK := Color("3c1361")
const SKIN := Color("ffe0b8")
const CHEEK := Color(Color("ff8fa3"), 0.75)
const PINK := Color("ff5c7a")
const GLOW := Color("5ff5e6")
const SCREEN := Color("2a1650")
const STROKE := 4.0
## GROUP's confetti: x, colour, delay (seconds).
const CONFETTI: Array = [
	[18.0, PlayUi.ORANGE, 0.0], [46.0, PlayUi.TEAL, 0.5], [96.0, PlayUi.YELLOW, 0.25],
	[122.0, PlayUi.PURPLE_LIGHT, 0.75], [70.0, PINK, 1.05]]
## GROUP's kids: centre x, shirt, hop delay, blink delay, leader.
const KIDS: Array = [
	[28.0, PlayUi.YELLOW, 0.18, 0.54, false],
	[112.0, PlayUi.TEAL, 0.36, 1.08, false],
	[70.0, PlayUi.PURPLE_LIGHT, 0.0, 0.0, true]]
## Segments per quadratic curve.
const CURVE_STEPS := 12

## Outlines built once from the SVG paths, shared by every icon.
static var _shapes: Dictionary = {}
## Rounded rectangles, by "colour/radius/stroked".
static var _boxes: Dictionary = {}

## Which picture to draw (set before the icon enters the tree).
var kind: Kind = Kind.SOLO

var _time := 0.0
var _still := false
## viewBox -> control: scaled and centred on resize.
var _view: Node2D
## Moving parts and where each rests (position relative to its parent).
var _parts: Dictionary = {}
var _rest: Dictionary = {}
var _leds: Array[Node2D] = []
var _confetti: Array[Node2D] = []
var _kids: Array[Node2D] = []
var _kid_eyes: Array[Node2D] = []


func _init(p_kind: Kind = Kind.SOLO) -> void:
	kind = p_kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shapes.is_empty():
		_build_shapes()
	_view = Node2D.new()
	add_child(_view)
	match kind:
		Kind.SOLO:
			_build_solo()
		Kind.BOT:
			_build_bot()
		Kind.GROUP:
			_build_group()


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
	_animate()


func _fit() -> void:
	var view := Vector2(140, 110) if kind == Kind.GROUP else Vector2(120, 110)
	var k := minf(size.x / view.x, size.y / view.y)
	_view.scale = Vector2(k, k)
	_view.position = (size - view * k) * 0.5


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


func _build_solo() -> void:
	var root_o := Vector2.ZERO
	var root := _part(&"bob", _view, root_o, Vector2.ZERO, func(ci: CanvasItem) -> void:
		_fill(ci, _shapes.solo_body, PlayUi.YELLOW)
		_disc(ci, Vector2(60, 44), 26, SKIN)
		_fill(ci, _shapes.solo_hair, INK)
		ci.draw_circle(Vector2(44, 56), 4, CHEEK)
		ci.draw_circle(Vector2(76, 56), 4, CHEEK)
		ci.draw_polyline(_shapes.solo_mouth, INK, STROKE, true))
	_part(&"eyes", root, Vector2(60, 47), root_o, func(ci: CanvasItem) -> void:
		_oval(ci, Vector2(51, 47), Vector2(3.4, 4.8), INK)
		_oval(ci, Vector2(69, 47), Vector2(3.4, 4.8), INK))
	var pad_o := Vector2(60, 89.5)
	var pad := _part(&"pad", root, pad_o, root_o, func(ci: CanvasItem) -> void:
		_box(ci, Rect2(32, 77, 56, 25), 12.5, PlayUi.PURPLE)
		ci.draw_line(Vector2(45, 85), Vector2(45, 95), PlayUi.WHITE, 3.5, true)
		ci.draw_line(Vector2(40, 90), Vector2(50, 90), PlayUi.WHITE, 3.5, true)
		_disc(ci, Vector2(31, 92), 6, SKIN)
		_disc(ci, Vector2(89, 92), 6, SKIN))
	_part(&"b1", pad, Vector2(72, 86), pad_o, func(ci: CanvasItem) -> void:
		ci.draw_circle(Vector2(72, 86), 3.6, PlayUi.YELLOW))
	_part(&"b2", pad, Vector2(79, 93), pad_o, func(ci: CanvasItem) -> void:
		ci.draw_circle(Vector2(79, 93), 3.6, PlayUi.TEAL))


func _build_bot() -> void:
	var root_o := Vector2(60, 108)
	var root := _part(&"tilt", _view, root_o, Vector2.ZERO, func(ci: CanvasItem) -> void:
		ci.draw_line(Vector2(60, 10), Vector2(60, 22), INK, STROKE, true)
		_box(ci, Rect2(14, 38, 12, 22), 5, PlayUi.TEAL)
		_box(ci, Rect2(94, 38, 12, 22), 5, PlayUi.TEAL)
		_box(ci, Rect2(24, 22, 72, 56), 17, PlayUi.WHITE)
		_plain_box(ci, Rect2(33, 31, 54, 38), 11, SCREEN)
		_box(ci, Rect2(52, 78, 16, 8), 0, PlayUi.WHITE)
		_fill(ci, _shapes.bot_body, PlayUi.TEAL))
	_part(&"ant_on", root, Vector2(60, 9), root_o, func(ci: CanvasItem) -> void:
		_disc(ci, Vector2(60, 9), 6, PlayUi.YELLOW))
	_part(&"ant_off", root, Vector2(60, 9), root_o, func(ci: CanvasItem) -> void:
		_disc(ci, Vector2(60, 9), 6, PINK))
	var scan := _part(&"scan", root, Vector2.ZERO, root_o)
	_part(&"eyes", scan, Vector2(60, 45.5), Vector2.ZERO, func(ci: CanvasItem) -> void:
		_plain_box(ci, Rect2(42, 39, 11, 13), 3.5, GLOW)
		_plain_box(ci, Rect2(67, 39, 11, 13), 3.5, GLOW))
	for i in 3:
		var x := 47.0 + i * 10.0
		# Each LED grows from its foot.
		_leds.append(_part(&"", root, Vector2(x + 3, 64), root_o, func(ci: CanvasItem) -> void:
			_plain_box(ci, Rect2(x, 56, 6, 8), 2, GLOW)))
	_part(&"heart", root, Vector2(60, 98), root_o, func(ci: CanvasItem) -> void:
		ci.draw_circle(Vector2(60, 98), 4.5, PINK))


func _build_group() -> void:
	for c: Array in CONFETTI:
		var rect := Rect2(c[0], 4, 5, 8)
		var color: Color = c[1]
		_confetti.append(_part(&"", _view, rect.get_center(), Vector2.ZERO, func(ci: CanvasItem) -> void:
			_plain_box(ci, rect, 1.5, color)))
	for kid: Array in KIDS:
		var cx: float = kid[0]
		var shirt: Color = kid[1]
		var leader: bool = kid[4]
		var foot := Vector2(cx, 108)
		var head_y := 52.0 if leader else 62.0
		var body := _part(&"", _view, foot, Vector2.ZERO, func(ci: CanvasItem) -> void:
			_fill(ci, _shapes["kid_body_%d" % int(cx)], shirt)
			_disc(ci, Vector2(cx, head_y), 19.0 if leader else 15.0, SKIN)
			if leader:
				_fill(ci, _shapes.hat, PlayUi.ORANGE)
				ci.draw_line(Vector2(63, 29), Vector2(77, 27), PlayUi.YELLOW, 3.0, true)
				_disc(ci, Vector2(70, 8), 4.5, PlayUi.YELLOW)
			else:
				_fill(ci, _shapes["kid_hair_%d" % int(cx)], INK)
			var mouth := Vector2(4.9, 3.8) if leader else Vector2(3.9, 3.0)
			_oval(ci, Vector2(cx, 60.5 if leader else 68.8), mouth, INK, 2.5))
		_kids.append(body)
		var eye_y := head_y + 1.0
		var eye_dx := 6.5 if leader else 5.1
		_kid_eyes.append(_part(&"", body, Vector2(cx, eye_y), foot, func(ci: CanvasItem) -> void:
			ci.draw_circle(Vector2(cx - eye_dx, eye_y), 2.6, INK)
			ci.draw_circle(Vector2(cx + eye_dx, eye_y), 2.6, INK)))


# --- a frame: move the parts -----------------------------------------------------

func _animate() -> void:
	match kind:
		Kind.SOLO:
			_set_y(&"bob", -3.0 * _wave(1.4))
			(_parts.eyes as Node2D).scale.y = _blink(3.6)
			# The pad jerks between two angles, as fast as a thumb mashing.
			var mashing := not _still and fposmod(_time, 0.22) < 0.11
			(_parts.pad as Node2D).rotation = deg_to_rad(-3.0) if mashing else 0.0
			(_parts.b1 as Node2D).modulate.a = _flash(0.44, 0.0)
			(_parts.b2 as Node2D).modulate.a = _flash(0.44, 0.22)
		Kind.BOT:
			(_parts.tilt as Node2D).rotation = deg_to_rad(-6.0 + 12.0 * _wave(2.8))
			var yellow := _still or fposmod(_time, 0.9) < 0.45
			(_parts.ant_on as Node2D).visible = yellow
			(_parts.ant_off as Node2D).visible = not yellow
			(_parts.scan as Node2D).position.x = (_rest.scan as Vector2).x + _scan(2.6)
			(_parts.eyes as Node2D).scale.y = _blink(3.6)
			for i in _leds.size():
				_leds[i].scale.y = lerpf(0.35, 1.25, _ping_pong(0.5, i * 0.17))
			(_parts.heart as Node2D).scale = Vector2.ONE * lerpf(1.0, 1.45, _wave(1.0))
		Kind.GROUP:
			for i in _confetti.size():
				var t := 0.3 if _still else fposmod(_time - float(CONFETTI[i][2]), 1.6) / 1.6
				var piece := _confetti[i]
				piece.position.y = 8.0 + lerpf(-6.0, 46.0, t)
				piece.rotation = deg_to_rad(260.0 * t)
				piece.modulate.a = t / 0.15 if t < 0.15 else 1.0 - (t - 0.15) / 0.85
			for i in _kids.size():
				var hop := _hop(KIDS[i][2])
				_kids[i].position.y = 108.0 + hop.y
				_kids[i].scale = Vector2(hop.x, hop.z)
				_kid_eyes[i].scale.y = _blink(3.6, KIDS[i][3])


func _set_y(part: StringName, dy: float) -> void:
	(_parts[part] as Node2D).position.y = (_rest[part] as Vector2).y + dy


# --- timing ------------------------------------------------------------------

## 0 -> 1 -> 0 over [param period] seconds, easing at both ends.
func _wave(period: float, delay: float = 0.0) -> float:
	if _still:
		return 0.0
	return 0.5 - 0.5 * cos(TAU * (_time - delay) / period)


## 0 -> 1, then back over the next period (CSS "alternate").
func _ping_pong(half: float, delay: float) -> float:
	if _still:
		return 1.0
	var t := fposmod(_time - delay, half * 2.0) / half
	var x := t if t < 1.0 else 2.0 - t
	return smoothstep(0.0, 1.0, x)


## Eyes: open, a quick shut at 94% of the period, open again.
func _blink(period: float, delay: float = 0.0) -> float:
	if _still:
		return 1.0
	var t := fposmod(_time - delay, period) / period
	if t < 0.9:
		return 1.0
	if t < 0.94:
		return lerpf(1.0, 0.12, (t - 0.9) / 0.04)
	return lerpf(0.12, 1.0, (t - 0.94) / 0.06)


## A button light: full for the first half of the period, dim for the rest.
func _flash(period: float, delay: float) -> float:
	if _still:
		return 1.0
	return 1.0 if fposmod(_time - delay, period) < period * 0.5 else 0.25


## The robot's eyes: rest left, slide right, rest, slide back.
func _scan(period: float) -> float:
	if _still:
		return 0.0
	var t := fposmod(_time, period) / period
	if t < 0.15:
		return -5.0
	if t < 0.45:
		return lerpf(-5.0, 5.0, smoothstep(0.15, 0.45, t))
	if t < 0.6:
		return 5.0
	if t < 0.9:
		return lerpf(5.0, -5.0, smoothstep(0.6, 0.9, t))
	return -5.0


## A hop: (scale x, rise, scale y). Up and stretched at 20%, landed and
## squashed at 45%, still from 60%.
func _hop(delay: float) -> Vector3:
	if _still:
		return Vector3(1, 0, 1)
	var t := fposmod(_time - delay, 0.9) / 0.9
	var up := Vector3(0.96, -9.0, 1.04)
	var land := Vector3(1.06, 0.0, 0.94)
	var rest := Vector3(1, 0, 1)
	if t < 0.2:
		return rest.lerp(up, ease(t / 0.2, -2.0))
	if t < 0.45:
		return up.lerp(land, ease((t - 0.2) / 0.25, -2.0))
	if t < 0.6:
		return land.lerp(rest, ease((t - 0.45) / 0.15, -2.0))
	return rest


# --- painting (runs once per part) ----------------------------------------------

## A filled outline with the ink stroke round it.
static func _fill(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	ci.draw_colored_polygon(points, color)
	var ring := points.duplicate()
	ring.append(points[0])
	ci.draw_polyline(ring, INK, STROKE, true)


## A filled circle with the ink stroke round it.
static func _disc(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(c, r, color)
	ci.draw_arc(c, r, 0.0, TAU, 40, INK, STROKE, true)


## A filled oval; [param stroke] > 0 adds an ink outline that wide.
static func _oval(ci: CanvasItem, c: Vector2, r: Vector2, color: Color, stroke: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, color)
	if stroke > 0.0:
		pts.append(pts[0])
		ci.draw_polyline(pts, INK, stroke, true)


## A rounded rectangle, filled, with the ink stroke centred on its edge.
static func _box(ci: CanvasItem, r: Rect2, radius: float, color: Color) -> void:
	ci.draw_style_box(_style(color, radius, true), r.grow(STROKE * 0.5))


static func _plain_box(ci: CanvasItem, r: Rect2, radius: float, color: Color) -> void:
	ci.draw_style_box(_style(color, radius, false), r)


static func _style(color: Color, radius: float, stroked: bool) -> StyleBoxFlat:
	var key := "%s/%s/%s" % [color.to_html(), radius, stroked]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = color
		s.anti_aliasing = true
		s.corner_detail = 8
		var outer := radius + (STROKE * 0.5 if stroked else 0.0)
		s.set_corner_radius_all(int(round(outer)))
		if stroked:
			s.border_color = INK
			s.set_border_width_all(int(STROKE))
		_boxes[key] = s
	return _boxes[key]


static func _build_shapes() -> void:
	_shapes.solo_body = _path([[28, 108], ["q", 28, 74, 60, 74], ["q", 92, 74, 92, 108]])
	_shapes.solo_hair = _path([[35, 42], ["q", 36, 16, 60, 16], ["q", 85, 16, 85, 42],
			["q", 76, 30, 62, 33], ["q", 50, 24, 35, 42]])
	_shapes.solo_mouth = _path([[53, 57], ["q", 60, 64, 67, 57]])
	_shapes.bot_body = _path([[36, 108], ["q", 36, 86, 60, 86], ["q", 84, 86, 84, 108]])
	_shapes.hat = PackedVector2Array([Vector2(58, 38), Vector2(70, 9), Vector2(82, 38)])
	_shapes.kid_body_70 = _path([[46.2, 108], ["q", 46.2, 73.8, 70, 73.8], ["q", 93.8, 73.8, 93.8, 108]])
	for cx: int in [28, 112]:
		var dx := float(cx) - 28.0
		_shapes["kid_body_%d" % cx] = _path([[9.2 + dx, 108], ["q", 9.2 + dx, 79.2, 28 + dx, 79.2],
				["q", 46.8 + dx, 79.2, 46.8 + dx, 108]])
		_shapes["kid_hair_%d" % cx] = _path([[15 + dx, 59], ["q", 16 + dx, 47, 28 + dx, 47],
				["q", 40 + dx, 47, 41 + dx, 59], ["q", 31 + dx, 53.8, 15 + dx, 59]])


## Points along a path: a start point, then quadratic curves
## ["q", control x, control y, end x, end y].
static func _path(steps: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var at := Vector2(steps[0][0], steps[0][1])
	pts.append(at)
	for i in range(1, steps.size()):
		var s: Array = steps[i]
		var ctrl := Vector2(s[1], s[2])
		var end := Vector2(s[3], s[4])
		for j in range(1, CURVE_STEPS + 1):
			var t := float(j) / CURVE_STEPS
			pts.append(at.lerp(ctrl, t).lerp(ctrl.lerp(end, t), t))
		at = end
	# A closed outline must not repeat its first point at the end.
	if pts.size() > 2 and pts[pts.size() - 1].is_equal_approx(pts[0]):
		pts.remove_at(pts.size() - 1)
	return pts
