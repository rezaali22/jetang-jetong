## The front screens' sky, drawn from the clickable prototype's background:
## deep purple with 24 soft rays from above the centre, a stepped pagoda
## at each side, two dark spires on the right, a small dark pagoda on the
## left, the ground strip and a few stars. With [member dimmed] a dark veil
## goes over it so a card in front reads first.
##
## The shapes are the prototype's 1280x720 coordinates. They scale with the
## height; on a wider screen the left groups stay on the left edge and the
## right groups on the right edge, and the rays always cover the screen.
##
## Example:
##   var sky := PlayBackdrop.new()
##   sky.dimmed = true
##   add_child(sky)
class_name PlayBackdrop
extends Control

const DESIGN := Vector2(1280, 720)
const FAR := Color("3e2275")
const NEAR := Color("1e0e3d")
## Centre of the rays in design pixels.
const RAY_CENTER := Vector2(640, 300)
const RAY_COUNT := 24
const RAY_LENGTH := 1500.0
## Fraction of each ray's slot that is filled (the rest shows the sky).
const RAY_FILL := 0.5
const GROUND_Y := 636.0

## Stepped pagoda tiers, [bottom y, bottom left x, bottom right x, top
## left x, top right x, top y] in design pixels, left-edge anchored.
## Plain arrays on purpose: a const typed Array[PackedFloat32Array] built
## from nested [...] literals is not converted in 4.7 and reads as zeros.
const LEFT_PAGODA := [
	[640, 0, 300, 36, 264, 606], [600, 24, 276, 54, 246, 568], [562, 44, 256, 70, 230, 532],
	[526, 61, 239, 82, 218, 498], [492, 75, 225, 93, 207, 466], [460, 87, 213, 102, 198, 436],
	[430, 97, 203, 110, 190, 408], [402, 106, 194, 116, 184, 382], [376, 113, 187, 122, 178, 358],
]
const LEFT_PAGODA_SPIRE := Rect2(146, 326, 8, 30)
## Right-edge anchored.
const RIGHT_PAGODA := [
	[640, 1020, 1280, 1051, 1249, 606], [600, 1041, 1259, 1067, 1233, 568], [562, 1058, 1242, 1080, 1220, 532],
	[526, 1073, 1227, 1091, 1209, 498], [492, 1085, 1215, 1101, 1199, 466], [460, 1096, 1204, 1109, 1191, 436],
	[430, 1104, 1196, 1115, 1185, 408], [402, 1112, 1188, 1121, 1179, 382],
]
const RIGHT_PAGODA_SPIRE := Rect2(1146, 350, 8, 30)
## Near, left-edge anchored.
const SMALL_PAGODA := [
	[660, -40, 200, -11, 171, 626], [620, -21, 181, 3, 157, 588], [582, -5, 165, 16, 144, 552],
	[546, 9, 151, 26, 134, 518], [512, 20, 140, 35, 125, 486], [480, 30, 130, 42, 118, 456],
	[450, 38, 122, 48, 112, 428],
]
const SMALL_PAGODA_SPIRE := Rect2(76, 396, 8, 30)
## Near spires, right-edge anchored.
const SPIRES := [
	[Vector2(890, 640), Vector2(1010, 640), Vector2(1010, 380), Vector2(980, 340), Vector2(960, 280), Vector2(930, 340), Vector2(890, 380)],
	[Vector2(1190, 640), Vector2(1070, 640), Vector2(1070, 380), Vector2(1100, 340), Vector2(1120, 280), Vector2(1150, 340), Vector2(1190, 380)],
]
## Stars: x, y in design pixels, radius.
const STARS: Array[Vector3] = [
	Vector3(260, 90, 3), Vector3(420, 160, 2), Vector3(980, 70, 3),
	Vector3(1100, 190, 2), Vector3(760, 40, 2), Vector3(540, 60, 2),
]

## A dark veil over everything (screens with a card in front).
var dimmed: bool = false:
	set(value):
		dimmed = value
		queue_redraw()

var _tri := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var k := size.y / DESIGN.y
	# Extra width on a wide screen, split so the scene stays centred.
	var extra := size.x - DESIGN.x * k
	var mid := extra * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), PlayUi.BG)

	var c := Vector2(RAY_CENTER.x * k + mid, RAY_CENTER.y * k)
	var reach := maxf(RAY_LENGTH * k, size.length())
	var slot := TAU / float(RAY_COUNT)
	for i in RAY_COUNT:
		var a := slot * float(i)
		_tri[0] = c
		_tri[1] = c + Vector2(cos(a), sin(a)) * reach
		_tri[2] = c + Vector2(cos(a + slot * RAY_FILL), sin(a + slot * RAY_FILL)) * reach
		draw_colored_polygon(_tri, PlayUi.RAYS)

	_pagoda(LEFT_PAGODA, LEFT_PAGODA_SPIRE, FAR, k, 0.0)
	_pagoda(RIGHT_PAGODA, RIGHT_PAGODA_SPIRE, FAR, k, extra)
	for spire: Array in SPIRES:
		var pts := PackedVector2Array()
		for p: Vector2 in spire:
			pts.append(Vector2(p.x * k + extra, p.y * k))
		draw_colored_polygon(pts, NEAR)
	_pagoda(SMALL_PAGODA, SMALL_PAGODA_SPIRE, NEAR, k, 0.0)
	draw_rect(Rect2(0.0, GROUND_Y * k, size.x, size.y - GROUND_Y * k), NEAR)

	for s in STARS:
		draw_circle(Vector2(s.x * k + mid, s.y * k), s.z * k, Color(1, 1, 1, 0.8), true, -1.0, true)

	if dimmed:
		draw_rect(Rect2(Vector2.ZERO, size), PlayUi.DIM)


func _pagoda(tiers: Array, spire: Rect2, color: Color, k: float, dx: float) -> void:
	for t: Array in tiers:
		_quad[0] = Vector2(t[1] * k + dx, t[0] * k)
		_quad[1] = Vector2(t[2] * k + dx, t[0] * k)
		_quad[2] = Vector2(t[4] * k + dx, t[5] * k)
		_quad[3] = Vector2(t[3] * k + dx, t[5] * k)
		draw_colored_polygon(_quad, color)
	draw_rect(Rect2(spire.position * k + Vector2(dx, 0), spire.size * k), color)
