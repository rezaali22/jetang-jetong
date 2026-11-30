## Silhouettes of Indonesian temples framing the title screen: a Prambanan-style
## tower and a Borobudur stupa on the left, a Balinese meru and a split gate
## (candi bentar) on the right, a row of small stupas along the ground.
## Drawn as flat polygons in two depths; sizes follow the control's height.
class_name TempleSkyline
extends Control

## Ground line, as a fraction of the height.
const GROUND := 0.93
const FAR_COLOR := JJPalette.DUSK
const NEAR_COLOR := JJPalette.INK


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var g := h * GROUND

	# Far layer: lighter, smaller, behind the main shapes.
	_draw_prambanan(Vector2(w * 0.20, g), h * 0.62, FAR_COLOR)
	_draw_meru(Vector2(w * 0.80, g), h * 0.58, FAR_COLOR)
	var n := 9
	for i in n:
		var x := w * (0.26 + 0.48 * float(i) / float(n - 1))
		_draw_stupa(Vector2(x, g), h * 0.16, FAR_COLOR, 1)

	# Near layer: dark, framing both edges.
	_draw_prambanan(Vector2(w * 0.06, g), h * 0.92, NEAR_COLOR)
	_draw_stupa(Vector2(w * 0.17, g), h * 0.40, NEAR_COLOR, 3)
	_draw_meru(Vector2(w * 0.76, g), h * 0.40, NEAR_COLOR)
	_draw_bentar(Vector2(w * 0.90, g), h * 0.74, NEAR_COLOR)

	draw_rect(Rect2(0.0, g, w, h - g), NEAR_COLOR)


## Tall tiered tower with knobs on every tier and a sharp crown.
func _draw_prambanan(base: Vector2, height: float, color: Color) -> void:
	var w := height * 0.42
	_rect_from_bottom(base, w, height * 0.10, color)
	_rect_from_bottom(base - Vector2(0, height * 0.10), w * 0.74, height * 0.28, color)
	var y := base.y - height * 0.38
	var tiers := 5
	var tier_h := height * 0.08
	for t in tiers:
		var bottom_w := lerpf(w * 0.66, w * 0.22, float(t) / float(tiers - 1))
		var top_w := bottom_w * 0.82
		_trapezoid(Vector2(base.x, y), bottom_w, top_w, tier_h, color)
		var knob_r := height * 0.016
		draw_circle(Vector2(base.x - top_w * 0.5, y - tier_h - knob_r * 0.6), knob_r, color)
		draw_circle(Vector2(base.x + top_w * 0.5, y - tier_h - knob_r * 0.6), knob_r, color)
		y -= tier_h
	# Crown: a spike from the top tier up to the full height.
	_trapezoid(Vector2(base.x, y), w * 0.16, 0.0, y - (base.y - height), color)


## Bell-shaped stupa on stepped terraces, with a spire.
func _draw_stupa(base: Vector2, height: float, color: Color, terraces: int) -> void:
	var w := height * 0.95
	var y := base.y
	var step_h := height * 0.07
	for t in terraces:
		var tw := w * (1.0 - 0.14 * t)
		_rect_from_bottom(Vector2(base.x, y), tw, step_h, color)
		y -= step_h
	var rx := w * 0.32
	var ry := height * 0.34
	var dome := PackedVector2Array()
	var segments := 20
	for i in segments + 1:
		var a := PI + PI * float(i) / float(segments)
		dome.append(Vector2(base.x + cos(a) * rx, y + sin(a) * ry))
	draw_colored_polygon(dome, color)
	y -= ry
	_rect_from_bottom(Vector2(base.x, y + 1.0), w * 0.12, height * 0.06, color)
	y -= height * 0.06
	_trapezoid(Vector2(base.x, y + 1.0), w * 0.07, 0.0, y - (base.y - height), color)


## Balinese meru: a post with stacked roofs narrowing upward.
func _draw_meru(base: Vector2, height: float, color: Color) -> void:
	var w := height * 0.55
	_rect_from_bottom(base, w * 0.5, height * 0.10, color)
	_rect_from_bottom(base, w * 0.16, height * 0.95, color)
	var roofs := 5
	var gap := height * 0.15
	var roof_h := height * 0.08
	for r in roofs:
		var y := base.y - height * 0.18 - gap * r
		var rw := lerpf(w, w * 0.32, float(r) / float(roofs - 1))
		_trapezoid(Vector2(base.x, y), rw, rw * 0.35, roof_h, color)
	_trapezoid(Vector2(base.x, base.y - height * 0.95), w * 0.06, 0.0, height * 0.05, color)


## Split gate (candi bentar): a temple cut in half down the middle. Each half
## has a straight inner edge and an outer edge that steps in, tier by tier,
## with a knob on every ledge, up to a point.
func _draw_bentar(base: Vector2, height: float, color: Color) -> void:
	var gap := height * 0.16
	var base_w := height * 0.24
	var foot_h := height * 0.30
	var tiers := 7
	var tier_h := (height * 0.62) / tiers
	var knob_r := height * 0.014
	for side: float in [-1.0, 1.0]:
		var inner := base.x + side * gap * 0.5
		var y := base.y
		# Solid foot, flaring slightly at the ground.
		_half_trapezoid(inner, side, y, base_w * 1.08, base_w, foot_h, color)
		y -= foot_h
		for i in tiers:
			var t := float(i) / float(tiers)
			var bottom_w := lerpf(base_w, base_w * 0.12, t)
			var top_w := lerpf(base_w, base_w * 0.12, t + 1.0 / tiers) * 0.92
			_half_trapezoid(inner, side, y, bottom_w, top_w, tier_h, color)
			draw_circle(Vector2(inner + side * bottom_w, y - knob_r * 0.4), knob_r, color)
			y -= tier_h
		# Tip on the inner edge.
		var tip := PackedVector2Array([
			Vector2(inner, y),
			Vector2(inner + side * base_w * 0.10, y),
			Vector2(inner, y - height * 0.08),
		])
		draw_colored_polygon(tip, color)


## One half-trapezoid hugging a vertical inner edge at [param inner];
## [param side] is -1 for the left half, +1 for the right.
func _half_trapezoid(inner: float, side: float, bottom_y: float, bottom_w: float, top_w: float, height: float, color: Color) -> void:
	var pts := PackedVector2Array([
		Vector2(inner, bottom_y),
		Vector2(inner + side * bottom_w, bottom_y),
		Vector2(inner + side * top_w, bottom_y - height),
		Vector2(inner, bottom_y - height),
	])
	draw_colored_polygon(pts, color)


func _rect_from_bottom(bottom_center: Vector2, width: float, height: float, color: Color) -> void:
	draw_rect(Rect2(bottom_center.x - width * 0.5, bottom_center.y - height, width, height), color)


## A trapezoid standing on [param bottom_center]; top width 0 makes a triangle.
func _trapezoid(bottom_center: Vector2, bottom_w: float, top_w: float, height: float, color: Color) -> void:
	var pts := PackedVector2Array([
		Vector2(bottom_center.x - bottom_w * 0.5, bottom_center.y),
		Vector2(bottom_center.x + bottom_w * 0.5, bottom_center.y),
		Vector2(bottom_center.x + top_w * 0.5, bottom_center.y - height),
		Vector2(bottom_center.x - top_w * 0.5, bottom_center.y - height),
	])
	if top_w <= 0.0:
		pts.remove_at(3)
	draw_colored_polygon(pts, color)
