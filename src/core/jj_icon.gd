## Small icons drawn with shapes in the game's ink style (the brief asks
## for drawn art, never emoji). Sizes follow the control's rect.
##
## Example:
##   var eye := JJIcon.new(JJIcon.Kind.EYE)
##   eye.set_anchors_preset(Control.PRESET_FULL_RECT)
##   button.add_child(eye)
class_name JJIcon
extends Control

enum Kind { BACK, EYE, EYE_OFF, DICE, CHECK, BOX, BOX_CHECKED, MAIL, SPINNER }

## Which icon to draw; setting it redraws.
var kind: Kind = Kind.CHECK:
	set(value):
		kind = value
		queue_redraw()
## Stroke and fill colour.
var color: Color = JJPalette.INK:
	set(value):
		color = value
		queue_redraw()
## Dice face shown (1 to 6).
var dice_face: int = 5:
	set(value):
		dice_face = clampi(value, 1, 6)
		queue_redraw()

var _spin: float = 0.0


func _init(p_kind: Kind = Kind.CHECK, p_color: Color = JJPalette.INK) -> void:
	kind = p_kind
	color = p_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(kind == Kind.SPINNER)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _process(delta: float) -> void:
	_spin = fmod(_spin + delta * TAU * 1.2, TAU)
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var w := maxf(2.0, s * 0.11)
	match kind:
		Kind.BACK:
			var a := c + Vector2(s * 0.14, -s * 0.28)
			var b := c + Vector2(-s * 0.16, 0)
			var d := c + Vector2(s * 0.14, s * 0.28)
			draw_polyline(PackedVector2Array([a, b, d]), color, w * 1.3, true)
		Kind.EYE, Kind.EYE_OFF:
			var pts := PackedVector2Array()
			for i in 25:
				var t := float(i) / 24.0 * TAU
				pts.append(c + Vector2(cos(t) * s * 0.42, sin(t) * s * 0.24))
			draw_polyline(pts, color, w, true)
			draw_circle(c, s * 0.13, color)
			if kind == Kind.EYE_OFF:
				draw_line(c + Vector2(-s * 0.4, -s * 0.34), c + Vector2(s * 0.4, s * 0.34), color, w * 1.2, true)
		Kind.DICE:
			var r := Rect2(c - Vector2(s, s) * 0.4, Vector2(s, s) * 0.8)
			draw_style_box(JJUi.box(JJPalette.WHITE, color, int(w), int(s * 0.16)), r)
			var q := s * 0.2
			var dots: Array[Vector2] = []
			match dice_face:
				1: dots = [Vector2.ZERO]
				2: dots = [Vector2(-q, -q), Vector2(q, q)]
				3: dots = [Vector2(-q, -q), Vector2.ZERO, Vector2(q, q)]
				4: dots = [Vector2(-q, -q), Vector2(q, -q), Vector2(-q, q), Vector2(q, q)]
				5: dots = [Vector2(-q, -q), Vector2(q, -q), Vector2.ZERO, Vector2(-q, q), Vector2(q, q)]
				_: dots = [Vector2(-q, -q), Vector2(q, -q), Vector2(-q, 0), Vector2(q, 0), Vector2(-q, q), Vector2(q, q)]
			for p in dots:
				draw_circle(c + p, s * 0.065, color)
		Kind.CHECK:
			_draw_check(c, s, color, w * 1.4)
		Kind.BOX, Kind.BOX_CHECKED:
			var r := Rect2(c - Vector2(s, s) * 0.42, Vector2(s, s) * 0.84)
			var fill := JJPalette.YELLOW if kind == Kind.BOX_CHECKED else JJPalette.WHITE
			draw_style_box(JJUi.box(fill, color, int(w), int(s * 0.18)), r)
			if kind == Kind.BOX_CHECKED:
				_draw_check(c, s * 0.8, color, w * 1.3)
		Kind.MAIL:
			var r := Rect2(c - Vector2(s * 0.42, s * 0.3), Vector2(s * 0.84, s * 0.6))
			draw_style_box(JJUi.box(Color(1, 1, 1, 0), color, int(w), int(s * 0.08)), r)
			draw_polyline(PackedVector2Array([r.position + Vector2(w, w), c + Vector2(0, s * 0.04), Vector2(r.end.x - w, r.position.y + w)]), color, w, true)
		Kind.SPINNER:
			draw_arc(c, s * 0.36, _spin, _spin + TAU * 0.7, 24, color, w * 1.1, true)


static func _draw_check_points(c: Vector2, s: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-s * 0.3, 0.0), c + Vector2(-s * 0.08, s * 0.24), c + Vector2(s * 0.32, -s * 0.24)])


func _draw_check(c: Vector2, s: float, col: Color, width: float) -> void:
	draw_polyline(_draw_check_points(c, s), col, width, true)
