## The dingdong controller (the design's "Dingdong", 600 x 156 px): a
## trapezoid arcade panel with red, blue and green dome buttons for lanes
## 0, 1, 2. A button pushed by the local player sinks and lights up.
##
## Display and hit testing only: the view reads touches and keys, asks
## [method lane_at] which button was hit, and calls [method set_down].
##
## Example:
##   var pad := CekihController.new()
##   var lane := pad.lane_at(pad.get_local_mouse_position())   # -1: none
##   pad.set_down(lane, true)
class_name CekihController
extends Control

const SIZE := Vector2(600, 156)
const BUTTON := Vector2(132, 102)
const BUTTON_GAP := 40.0
const BUTTON_TOP := 18.0
const TRAPEZOID := [Vector2(0.06, 0), Vector2(0.94, 0), Vector2(1, 1), Vector2(0, 1)]

var _down: Array[bool] = [false, false, false]
## Where the first button starts (the three are centred).
var _first := 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first = (SIZE.x - (BUTTON.x * 3 + BUTTON_GAP * 2)) * 0.5


## The button under [param local_pos] (this control's coordinates), or -1.
func lane_at(local_pos: Vector2) -> int:
	for lane in CekihRules.LANES:
		# The whole button cell, a little taller: easy to hit on a phone.
		if _button_rect(lane).grow_individual(BUTTON_GAP * 0.5, BUTTON_TOP, BUTTON_GAP * 0.5, 16).has_point(local_pos):
			return lane
	return -1


## Pushes [param lane]'s button down (or lets it up).
func set_down(lane: int, down: bool) -> void:
	if lane >= 0 and lane < _down.size() and _down[lane] != down:
		_down[lane] = down
		queue_redraw()


## True while [param lane]'s button is pushed.
func is_down(lane: int) -> bool:
	return lane >= 0 and lane < _down.size() and _down[lane]


func _button_rect(lane: int) -> Rect2:
	return Rect2(_first + lane * (BUTTON.x + BUTTON_GAP), BUTTON_TOP, BUTTON.x, BUTTON.y)


func _draw() -> void:
	var trap := PackedVector2Array(TRAPEZOID)
	# The base under the panel: a pink rim, then dark, narrowing down.
	var base := Rect2(6, SIZE.y - 30, SIZE.x - 12, 30)
	var base_shape := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0.96, 1), Vector2(0.04, 1)])
	draw_colored_polygon(CekihLook.clip_polygon(base, base_shape), CekihLook.INK)
	draw_rect(Rect2(base.position, Vector2(base.size.x, 5)), CekihLook.PINK)
	# The pink glow round the panel.
	var plate := Rect2(0, 0, SIZE.x, 132)
	for k in 5:
		var g := plate.grow(2.0 + k * 2.5)
		draw_colored_polygon(CekihLook.clip_polygon(g, trap), Color(1.0, 0.235, 0.784, 0.6 * (1.0 - k / 5.0) * 0.35))
	draw_colored_polygon(CekihLook.clip_polygon(plate, trap), CekihLook.INK)
	var metal := CekihLook.gradient(PackedColorArray([CekihLook.WHITE, Color("b8bcd2"), Color("6c7090")]),
			PackedFloat32Array([0.0, 0.4, 1.0]))
	var metal_rect := Rect2(5, 4, SIZE.x - 10, 124)
	CekihLook.gradient_polygon(self, CekihLook.clip_polygon(metal_rect, trap), metal_rect, metal)
	var well := Rect2(13, 10, SIZE.x - 26, 113)
	var purple := CekihLook.gradient(PackedColorArray([Color("4a1d8f"), Color("22093f"), Color("13042a")]),
			PackedFloat32Array([0.0, 0.6, 1.0]), true, Vector2(0.5, 0.0), Vector2(1.1, 1.0))
	var well_pts := CekihLook.clip_polygon(well, trap)
	CekihLook.gradient_polygon(self, well_pts, well, purple)
	_draw_stripes(well)
	CekihLook.sparkle(self, Rect2(40, 18, 22, 22), CekihLook.YELLOW)
	CekihLook.sparkle(self, Rect2(SIZE.x - 62, 18, 22, 22), CekihLook.CYAN)
	for x: float in [27.0, SIZE.x - 27.0]:
		draw_circle(Vector2(x, SIZE.y - 41), 7, CekihLook.INK, true, -1.0, true)
		draw_circle(Vector2(x, SIZE.y - 41), 5, Color("c4c7d6"), true, -1.0, true)
		draw_circle(Vector2(x - 1.5, SIZE.y - 42.5), 2, CekihLook.WHITE, true, -1.0, true)
	for lane in CekihRules.LANES:
		_draw_button(lane)


## The faint pink diagonal stripes in the well (115°, 14 px of every 34).
func _draw_stripes(well: Rect2) -> void:
	var stripe := Color(1.0, 0.235, 0.784, 0.16)
	var slant := well.size.y * tan(deg_to_rad(25))
	var x := well.position.x - slant
	while x < well.end.x + slant:
		var quad := PackedVector2Array([Vector2(x, well.end.y), Vector2(x + 14, well.end.y),
				Vector2(x + 14 + slant, well.position.y), Vector2(x + slant, well.position.y)])
		var clipped := Geometry2D.intersect_polygons(quad, CekihLook.clip_polygon(well, PackedVector2Array(TRAPEZOID)))
		for part in clipped:
			draw_colored_polygon(part, stripe)
		x += 34.0


func _draw_button(lane: int) -> void:
	var r := _button_rect(lane)
	var o := r.position
	var down := _down[lane]
	var c := CekihLook.LANE_COLORS[lane]
	var d := CekihLook.LANE_DARK[lane]
	var l := CekihLook.LANE_LIGHT[lane]
	# Glow under the button: strong while pushed.
	var glow := CekihLook.gradient(PackedColorArray([c, Color(c, 0.0)]), PackedFloat32Array([0.0, 0.7]),
			true, Vector2(0.5, 0.5), Vector2(1.0, 0.5))
	CekihLook.gradient_ellipse(self, Rect2(o + Vector2(0, 6), Vector2(132, 94)), glow, Color(1, 1, 1, 1.0 if down else 0.35))
	CekihLook.fill_ellipse(self, Rect2(o + Vector2(10, 16), Vector2(112, 80)), CekihLook.INK)
	var ring := CekihLook.gradient(PackedColorArray([CekihLook.WHITE, Color("c9ccdc"), Color("7c8098")]),
			PackedFloat32Array([0.0, 0.45, 1.0]))
	CekihLook.gradient_ellipse(self, Rect2(o + Vector2(14, 16), Vector2(104, 72)), ring)
	# The dashed LED ring.
	var led := CekihLook.ellipse(Rect2(o + Vector2(23.5, 23.5), Vector2(85, 55)), 40)
	var led_col := Color(c, 1.0 if down else 0.6)
	for i in range(0, led.size(), 2):
		draw_line(led[i], led[(i + 1) % led.size()], led_col, 3.0, true)
	# The side wall, then the dome cap on top.
	var wall_top := 34.0 if down else 28.0
	var wall_h := 40.0 if down else 50.0
	var cap_top := 22.0 if down else 6.0
	var wall := Rect2(o + Vector2(24, wall_top), Vector2(84, wall_h))
	var side := CekihLook.gradient(PackedColorArray([d, c, d]), PackedFloat32Array([0.0, 0.45, 1.0]), false,
			Vector2(0.0, 0.5), Vector2(1.0, 0.5))
	var wall_pts := _pill(wall)
	draw_colored_polygon(wall_pts, CekihLook.INK)
	var wall_in := _pill(wall.grow(-4))
	CekihLook.gradient_polygon(self, wall_in, wall.grow(-4), side)
	var cap := Rect2(o + Vector2(24, cap_top), Vector2(84, 56))
	CekihLook.fill_ellipse(self, cap, CekihLook.INK)
	var dome := CekihLook.gradient(PackedColorArray([d, c, l]), PackedFloat32Array([0.0, 0.55, 1.0]), true,
			Vector2(0.5, 0.65), Vector2(1.05, 0.0))
	CekihLook.gradient_ellipse(self, cap.grow(-4), dome, Color(1.3, 1.3, 1.3) if down else Color.WHITE)
	draw_set_transform(cap.position + Vector2(27, 12.5), deg_to_rad(-12))
	CekihLook.fill_ellipse(self, Rect2(-13, -5.5, 26, 11), Color(1, 1, 1, 0.8))
	draw_set_transform(Vector2.ZERO)
	CekihLook.fill_ellipse(self, Rect2(cap.end.x - 22, cap.position.y + 12, 8, 5), Color(1, 1, 1, 0.55))


## A rectangle whose ends are half-ellipses (CSS border-radius 42px / 28px).
func _pill(r: Rect2) -> PackedVector2Array:
	var rx := r.size.x * 0.5
	var ry := minf(28.0, r.size.y * 0.5)
	var pts := PackedVector2Array()
	var steps := 12
	for i in steps + 1:
		var a := PI + PI * i / steps
		pts.append(Vector2(r.position.x + rx + cos(a) * rx, r.position.y + ry + sin(a) * ry))
	for i in steps + 1:
		var a := PI * i / steps
		pts.append(Vector2(r.position.x + rx + cos(a) * rx, r.end.y - ry + sin(a) * ry))
	return pts
