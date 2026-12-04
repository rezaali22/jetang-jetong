## The menu's backdrop, "Tenda pasar malam" from the clickable prototype:
## a purple checkerboard tilted -8° with the wordmark stamped in its dark
## squares, sliding slowly down-right; a dark vignette at the edges; and a
## night-market tent awning across the top, orange and cream stripes with
## scalloped edges under a dark purple bar.
##
## Shapes are the prototype's 1280x720 coordinates. The awning and the
## checkerboard repeat to fill a wider screen.
##
## Example:
##   var bg := MenuBackdrop.new()
##   add_child(bg)
class_name MenuBackdrop
extends Control

const STAMP_PATH := "res://assets/images/logo/jetang_jetong_stamp.svg"

const TILE := 300.0
const TILT_DEG := -8.0
## Seconds for the board to slide one whole tile.
const SLIDE_TIME := 16.0
const BOARD_DARK := Color("3e2275")
const BOARD_LIGHT := Color("44277e")
const STAMP := Color("502e8e")
const STAMP_SHADOW := Color("2f1763")
const STAMP_SIZE := Vector2(136, 51.9)
## Top-left corners of the two stamps in a tile; the shadow sits 4 px
## down-right of each.
const STAMP_AT: Array[Vector2] = [Vector2(157, 49.1), Vector2(7, 199.1)]
const STAMP_SHADOW_OFFSET := Vector2(4, 4)

## Vignette: clear out to this fraction of the radius, then darkening to
## [constant VIGNETTE_EDGE] at the rim.
const VIGNETTE_CENTER := Vector2(0.5, 0.55)
const VIGNETTE_RADIUS := 0.75
const VIGNETTE_CLEAR := 0.6
const VIGNETTE_EDGE := Color(0, 0, 0, 0.28)

const STRIPE_W := 40.0
const STRIPE_H := 78.0
const STRIPE_ORANGE := Color("f06f0e")
const STRIPE_CREAM := Color("fff1e2")
const SCALLOP_SHADOW := Color(0.118, 0.055, 0.239, 0.28)
const SCALLOP_SHADOW_DROP := 6.0
## The awning's fold shading: clear at the top half, warm brown at the hem.
const AWNING_SHADE_H := 98.0
const AWNING_SHADE := Color(0.478, 0.165, 0.0, 0.25)
const TOP_BAR_H := 14.0
const TOP_BAR := Color("3c1361")
const TOP_BAR_SHADOW := Color(0.118, 0.055, 0.239, 0.35)

var _stamp: Texture2D
var _vignette: GradientTexture2D
var _shade: GradientTexture2D
var _time := 0.0
## The checkerboard, drawn once and slid as a whole; the vignette and the
## awning above it, drawn once. A frame only moves the board.
var _board: Node2D
var _top: Control


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp = load(STAMP_PATH)
	_vignette = GradientTexture2D.new()
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = VIGNETTE_CENTER
	_vignette.fill_to = VIGNETTE_CENTER + Vector2(VIGNETTE_RADIUS, 0)
	_vignette.gradient = _two_stop(VIGNETTE_CLEAR, Color(0, 0, 0, 0), 1.0, VIGNETTE_EDGE)
	_shade = GradientTexture2D.new()
	_shade.fill_from = Vector2(0, 0)
	_shade.fill_to = Vector2(0, 1)
	_shade.gradient = _two_stop(0.55, Color(AWNING_SHADE, 0.0), 1.0, AWNING_SHADE)
	_board = Node2D.new()
	_board.rotation = deg_to_rad(TILT_DEG)
	_board.draw.connect(_draw_board)
	add_child(_board)
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_top)
	add_child(_top)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _board:
		_board.queue_redraw()
		_top.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time = fmod(_time + delta, SLIDE_TIME)
	var slide := _time / SLIDE_TIME * TILE
	_board.position = Vector2(slide, slide).rotated(_board.rotation)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BOARD_DARK)


## The checkerboard in its own tilted space, covering the screen wherever
## the slide (0 to one tile down-right) has moved it.
func _draw_board() -> void:
	var inv := Transform2D(_board.rotation, Vector2.ZERO).affine_inverse()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		var p := inv * corner
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(TILE, TILE)
	var half := TILE * 0.5
	for i in range(floori(lo.x / TILE), floori(hi.x / TILE) + 1):
		for j in range(floori(lo.y / TILE), floori(hi.y / TILE) + 1):
			var o := Vector2(i, j) * TILE
			_board.draw_rect(Rect2(o, Vector2(half, half)), BOARD_LIGHT)
			_board.draw_rect(Rect2(o + Vector2(half, half), Vector2(half, half)), BOARD_LIGHT)
			for at in STAMP_AT:
				_board.draw_texture_rect(_stamp, Rect2(o + at + STAMP_SHADOW_OFFSET, STAMP_SIZE), false, STAMP_SHADOW)
				_board.draw_texture_rect(_stamp, Rect2(o + at, STAMP_SIZE), false, STAMP)


func _draw_top() -> void:
	_top.draw_texture_rect(_vignette, Rect2(Vector2.ZERO, size), false)
	var r := STRIPE_W * 0.5
	var count := ceili(size.x / STRIPE_W) + 1
	for k in count:
		_top.draw_circle(Vector2(k * STRIPE_W + r, STRIPE_H + SCALLOP_SHADOW_DROP), r, SCALLOP_SHADOW, true, -1.0, true)
	for k in count:
		var c := STRIPE_ORANGE if k % 2 == 0 else STRIPE_CREAM
		_top.draw_rect(Rect2(k * STRIPE_W, 0, STRIPE_W, STRIPE_H), c)
		_top.draw_circle(Vector2(k * STRIPE_W + r, STRIPE_H), r, c, true, -1.0, true)
	_top.draw_texture_rect(_shade, Rect2(0, 0, size.x, AWNING_SHADE_H), false)
	_top.draw_rect(Rect2(0, 0, size.x, TOP_BAR_H), TOP_BAR)
	_top.draw_rect(Rect2(0, TOP_BAR_H, size.x, 3), TOP_BAR_SHADOW)


static func _two_stop(a_at: float, a: Color, b_at: float, b: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([a_at, b_at])
	g.colors = PackedColorArray([a, b])
	return g
