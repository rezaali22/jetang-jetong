## Icons for the front screens, drawn with shapes (the brief asks for drawn
## art, never emoji). Rounded strokes in the style of the prototype's line
## icons; SOLO, BOT and GROUP are the filled figures on the menu cards. Sizes
## follow the control's rect.
##
## Example:
##   var gear := PlayIcon.new(PlayIcon.Kind.GEAR, PlayUi.WHITE)
##   gear.set_anchors_preset(Control.PRESET_FULL_RECT)
##   button.add_child(gear)
class_name PlayIcon
extends Control

enum Kind {
	BACK, CLOSE, CHEVRON_RIGHT, EXTERNAL, GEAR, SPEAKER_ON, SPEAKER_OFF,
	DICE, PLUS, CHECK, HEART, LOCK, COPY, SHARE, SOLO, GROUP, TRASH, LOGOUT,
	USER, WIFI_OFF, ALERT, BOT,
	# Kirim Masukan categories and its attach button.
	BUG, WIFI, BULB, HEART_LINE, MEGAPHONE, FLAG, DOTS, IMAGE,
	# Filled "play" triangle (the "Main" badge on the minigame picker).
	PLAY,
}

## Which icon to draw; setting it redraws.
var kind: Kind = Kind.CHECK:
	set(value):
		kind = value
		queue_redraw()
## Stroke and fill colour.
var color: Color = PlayUi.WHITE:
	set(value):
		color = value
		queue_redraw()


func _init(p_kind: Kind = Kind.CHECK, p_color: Color = PlayUi.WHITE) -> void:
	kind = p_kind
	color = p_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		return
	# Draw in a 24x24 box centred in the rect, like the source line icons.
	var o := (size - Vector2(s, s)) * 0.5
	var k := s / 24.0
	var w := maxf(2.0, 2.4 * k)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	match kind:
		Kind.BACK:
			_line([p.call(15, 5), p.call(8, 12), p.call(15, 19)], w * 1.5)
		Kind.CHEVRON_RIGHT:
			_line([p.call(9, 6), p.call(15, 12), p.call(9, 18)], w)
		Kind.CLOSE:
			_line([p.call(6, 6), p.call(18, 18)], w * 1.4)
			_line([p.call(18, 6), p.call(6, 18)], w * 1.4)
		Kind.EXTERNAL:
			_line([p.call(13, 5), p.call(19, 5), p.call(19, 11)], w)
			_line([p.call(19, 5), p.call(11, 13)], w)
			_line([p.call(16, 14), p.call(16, 19), p.call(5, 19), p.call(5, 8), p.call(10, 8)], w)
		Kind.GEAR:
			_gear(p.call(12, 12), 9.5 * k, 7.0 * k, w)
		Kind.SPEAKER_ON, Kind.SPEAKER_OFF:
			_line([p.call(11, 5), p.call(6, 9), p.call(2, 9), p.call(2, 15), p.call(6, 15), p.call(11, 19), p.call(11, 5)], w)
			if kind == Kind.SPEAKER_ON:
				draw_arc(p.call(13, 12), 3.5 * k, -PI * 0.3, PI * 0.3, 12, color, w, true)
				draw_arc(p.call(13, 12), 7.5 * k, -PI * 0.33, PI * 0.33, 16, color, w, true)
			else:
				_line([p.call(15, 9), p.call(21, 15)], w)
				_line([p.call(21, 9), p.call(15, 15)], w)
		Kind.DICE:
			_round_rect(Rect2(p.call(3, 3), Vector2(18, 18) * k), 4.0 * k, w)
			for d in [Vector2(8, 8), Vector2(12, 12), Vector2(16, 16)]:
				draw_circle(p.call(d.x, d.y), 1.5 * k, color, true, -1.0, true)
		Kind.PLUS:
			_line([p.call(12, 5), p.call(12, 19)], w * 1.3)
			_line([p.call(5, 12), p.call(19, 12)], w * 1.3)
		Kind.CHECK:
			_line([p.call(5, 12.5), p.call(10, 17), p.call(19, 7)], w * 1.2)
		Kind.HEART:
			_heart(p.call(12, 13), 9.0 * k)
		Kind.LOCK:
			_round_rect(Rect2(p.call(5, 11), Vector2(14, 10) * k), 2.0 * k, w)
			draw_arc(p.call(12, 11), 4.0 * k, PI, TAU, 12, color, w, true)
		Kind.COPY:
			_round_rect(Rect2(p.call(8, 8), Vector2(13, 13) * k), 2.5 * k, w)
			_line([p.call(16, 5), p.call(16, 3), p.call(3, 3), p.call(3, 16), p.call(5, 16)], w)
		Kind.SHARE:
			for c in [Vector2(18, 5), Vector2(6, 12), Vector2(18, 19)]:
				draw_circle(p.call(c.x, c.y), 2.8 * k, color, false, w, true)
			_line([p.call(8.5, 10.7), p.call(15.5, 6.3)], w)
			_line([p.call(8.5, 13.3), p.call(15.5, 17.7)], w)
		Kind.TRASH:
			_line([p.call(3, 6), p.call(21, 6)], w)
			_line([p.call(8, 6), p.call(8, 4), p.call(16, 4), p.call(16, 6)], w)
			_line([p.call(19, 6), p.call(18, 20), p.call(6, 20), p.call(5, 6)], w)
			_line([p.call(10, 11), p.call(10, 17)], w)
			_line([p.call(14, 11), p.call(14, 17)], w)
		Kind.LOGOUT:
			_line([p.call(10, 4), p.call(5, 4), p.call(5, 20), p.call(10, 20)], w)
			_line([p.call(10, 12), p.call(20, 12)], w)
			_line([p.call(16, 8), p.call(20, 12), p.call(16, 16)], w)
		Kind.USER:
			draw_circle(p.call(12, 8), 4.0 * k, color, false, w, true)
			var shoulders: Array = []
			for i in 17:
				var t := PI * float(i) / 16.0
				shoulders.append(p.call(12.0 - 8.0 * cos(t), 21.0 - 7.0 * sin(t)))
			_line(shoulders, w)
		Kind.WIFI_OFF:
			for r in [4.5, 9.0, 13.5]:
				draw_arc(p.call(12, 20), r * k, -PI * 0.78, -PI * 0.22, 16, color, w, true)
			draw_circle(p.call(12, 20), 1.3 * k, color, true, -1.0, true)
			_line([p.call(2, 2), p.call(22, 22)], w)
		Kind.ALERT:
			draw_circle(p.call(12, 12), 10.0 * k, color, false, w, true)
			_line([p.call(12, 7), p.call(12, 13)], w)
			draw_circle(p.call(12, 17), w * 0.6, color, true, -1.0, true)
		Kind.SOLO:
			_solo(p, k)
		Kind.GROUP:
			_group(p, k)
		Kind.BOT:
			_bot(p, k)
		Kind.BUG:
			draw_arc(p.call(12, 8), 4.0 * k, PI, TAU, 12, color, w, true)
			_line([p.call(8, 9), p.call(16, 9)], w)
			_round_rect(Rect2(p.call(7, 9), Vector2(10, 11) * k), 5.0 * k, w)
			for seg in [[3, 13, 7, 13], [17, 13, 21, 13], [4, 7, 7, 10], [20, 7, 17, 10], [4, 19, 7, 17], [20, 19, 17, 17]]:
				_line([p.call(seg[0], seg[1]), p.call(seg[2], seg[3])], w)
		Kind.WIFI:
			for r in [3.5, 7.0, 10.5]:
				draw_arc(p.call(12, 19.5), r * k, -PI * 0.8, -PI * 0.2, 16, color, w, true)
			draw_circle(p.call(12, 19.5), 1.2 * k, color, true, -1.0, true)
		Kind.BULB:
			_line([p.call(9, 18), p.call(15, 18)], w)
			_line([p.call(10, 21), p.call(14, 21)], w)
			draw_arc(p.call(12, 9), 6.0 * k, PI * 0.78, PI * 2.22, 24, color, w, true)
			_line([p.call(8.5, 13.5), p.call(8.5, 16), p.call(15.5, 16), p.call(15.5, 13.5)], w)
		Kind.HEART_LINE:
			_heart_line(p.call(12, 13), 9.0 * k, w)
		Kind.MEGAPHONE:
			_line([p.call(3, 10), p.call(3, 14), p.call(7, 14), p.call(13, 18), p.call(13, 6), p.call(7, 10), p.call(3, 10)], w)
			draw_arc(p.call(14, 12), 3.0 * k, -PI * 0.45, PI * 0.45, 10, color, w, true)
			draw_arc(p.call(14, 12), 6.5 * k, -PI * 0.42, PI * 0.42, 16, color, w, true)
		Kind.FLAG:
			_line([p.call(5, 21), p.call(5, 4), p.call(16, 4), p.call(14.5, 8), p.call(16, 12), p.call(5, 12)], w)
		Kind.DOTS:
			for x in [5.0, 12.0, 19.0]:
				draw_circle(p.call(x, 12), 1.9 * k, color, true, -1.0, true)
		Kind.IMAGE:
			_round_rect(Rect2(p.call(3, 5), Vector2(18, 14) * k), 2.0 * k, w)
			draw_circle(p.call(9, 10), 2.0 * k, color, false, w, true)
			_line([p.call(20, 16), p.call(16, 11), p.call(8, 18.5)], w)
		Kind.PLAY:
			draw_colored_polygon(PackedVector2Array([p.call(6, 4), p.call(20, 12), p.call(6, 20)]), color)


func _line(points: Array, width: float) -> void:
	draw_polyline(PackedVector2Array(points), color, width, true)
	for pt in points:
		draw_circle(pt, width * 0.5, color, true, -1.0, true)


func _round_rect(r: Rect2, radius: float, width: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = color
	sb.set_border_width_all(int(round(width)))
	sb.set_corner_radius_all(int(round(radius)))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _gear(c: Vector2, outer: float, inner: float, width: float) -> void:
	var pts := PackedVector2Array()
	var teeth := 8
	for i in teeth * 4:
		var a := TAU * float(i) / float(teeth * 4)
		var r := outer if (i % 4) in [0, 1] else inner
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)
	draw_circle(c, outer * 0.32, color, false, width, true)


func _heart(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 48:
		var t := TAU * float(i) / 48.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) * (r / 16.0))
	draw_colored_polygon(pts, color)
	# A thin smooth edge; the filled polygon alone looks stepped when large.
	pts.append(pts[0])
	draw_polyline(pts, color, maxf(1.0, r / 12.0), true)


func _heart_line(c: Vector2, r: float, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var t := TAU * float(i) / 48.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) * (r / 16.0))
	draw_polyline(pts, color, width, true)


## One player with a gamepad (Main Sendiri).
func _solo(p: Callable, k: float) -> void:
	var ink := PlayUi.PURPLE_DEEP
	draw_circle(p.call(9, 6), 3.6 * k, ink, true, -1.0, true)
	draw_circle(p.call(9, 6), 2.5 * k, PlayUi.WHITE, true, -1.0, true)
	_blob(Rect2(p.call(2.5, 11), Vector2(13, 9) * k), 6.0 * k, PlayUi.WHITE, ink, 1.6 * k)
	_blob(Rect2(p.call(12, 14.5), Vector2(10, 6) * k), 3.0 * k, PlayUi.YELLOW, ink, 1.6 * k)
	draw_circle(p.call(15, 17.5), 1.0 * k, ink, true, -1.0, true)
	draw_circle(p.call(19, 17.5), 1.0 * k, ink, true, -1.0, true)


## Three players (Main Bareng).
func _group(p: Callable, k: float) -> void:
	var ink := PlayUi.PURPLE_DEEP
	var side := [[Vector2(5.5, 8), PlayUi.YELLOW], [Vector2(18.5, 8), PlayUi.TEAL]]
	for item in side:
		var c: Vector2 = item[0]
		var col: Color = item[1]
		draw_circle(p.call(c.x, c.y), 2.8 * k, ink, true, -1.0, true)
		draw_circle(p.call(c.x, c.y), 1.9 * k, col, true, -1.0, true)
		_blob(Rect2(p.call(c.x - 5, 12), Vector2(10, 7.5) * k), 4.5 * k, col, ink, 1.4 * k)
	draw_circle(p.call(12, 6.2), 3.4 * k, ink, true, -1.0, true)
	draw_circle(p.call(12, 6.2), 2.4 * k, PlayUi.WHITE, true, -1.0, true)
	_blob(Rect2(p.call(5.5, 11), Vector2(13, 9.5) * k), 6.0 * k, PlayUi.WHITE, ink, 1.6 * k)


## A robot head on teal shoulders (Lawan Bot).
func _bot(p: Callable, k: float) -> void:
	var ink := PlayUi.PURPLE_DEEP
	_blob(Rect2(p.call(5, 18.5), Vector2(14, 4.5) * k), 4.0 * k, PlayUi.TEAL, ink, 1.4 * k)
	draw_line(p.call(12, 3.5), p.call(12, 7), ink, 1.6 * k, true)
	draw_circle(p.call(12, 3), 2.0 * k, ink, true, -1.0, true)
	draw_circle(p.call(12, 3), 1.1 * k, PlayUi.YELLOW, true, -1.0, true)
	for x in [2.4, 19.6]:
		draw_rect(Rect2(p.call(x, 10), Vector2(2, 5) * k), ink, true)
	var head := StyleBoxFlat.new()
	head.bg_color = PlayUi.WHITE
	head.border_color = ink
	head.set_border_width_all(int(round(1.6 * k)))
	head.set_corner_radius_all(int(4.0 * k))
	head.anti_aliasing = true
	draw_style_box(head, Rect2(p.call(4.5, 6.5), Vector2(15, 12) * k))
	for x in [9.0, 15.0]:
		draw_circle(p.call(x, 11.5), 1.9 * k, ink, true, -1.0, true)
		draw_circle(p.call(x, 11.5), 1.1 * k, PlayUi.TEAL, true, -1.0, true)
	draw_line(p.call(9.5, 15.2), p.call(14.5, 15.2), ink, 1.4 * k, true)


func _blob(r: Rect2, radius: float, fill: Color, border: Color, border_w: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(int(round(border_w)))
	sb.corner_radius_top_left = int(radius)
	sb.corner_radius_top_right = int(radius)
	sb.corner_radius_bottom_left = int(radius * 0.4)
	sb.corner_radius_bottom_right = int(radius * 0.4)
	sb.anti_aliasing = true
	draw_style_box(sb, r)
