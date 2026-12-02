## A spiky "ledakan" burst like the one behind the logo: red outer spikes,
## yellow inner spikes, ink outlines. Fills the control's rect.
class_name BurstBadge
extends Control

var spikes: int = 14

var _outer := PackedVector2Array()
var _inner := PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_build_points()
		queue_redraw()


func _build_points() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	_outer = _star(c, r, r * 0.74, spikes, 0.0)
	_inner = _star(c, r * 0.8, r * 0.6, spikes, PI / float(spikes))


static func _star(c: Vector2, r_out: float, r_in: float, n: int, phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := phase + TAU * float(i) / float(n * 2) - PI * 0.5
		var r := r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	if _outer.is_empty():
		_build_points()
	var w := maxf(4.0, minf(size.x, size.y) * 0.02)
	draw_colored_polygon(_outer, JJPalette.RED)
	draw_polyline(_closed(_outer), JJPalette.INK, w, true)
	draw_colored_polygon(_inner, JJPalette.YELLOW)
	draw_polyline(_closed(_inner), JJPalette.INK, w, true)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out
