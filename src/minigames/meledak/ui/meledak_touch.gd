## MELEDAK's touch controls on the 1280 x 720 stage: the glossy cross
## D-pad bottom-left (the arm held turns red) and the red dynamite button
## bottom-right, the prototype's own SVG art. Each fades to 40% while a
## player stands behind it. Fingers are tracked by touch index, so moving
## and dropping work at once.
##
## The view passes touches in ([method press], [method move],
## [method release]); it reads [member direction] and hears [signal dropped].
##
## Example:
##   var touch := MeledakTouch.new()
##   stage.add_child(touch)
##   touch.dropped.connect(func() -> void: input.drop = true)
class_name MeledakTouch
extends Control

## The dynamite button was pressed.
signal dropped
## The D-pad direction changed ([member direction]).
signal direction_changed(dir: Vector2i)

const PAD_RECT := Rect2(22, 720 - 18 - 190, 190, 190)
const BUTTON_RECT := Rect2(1280 - 26 - 140, 720 - 22 - 140, 140, 140)
## Middle of the pad that means "no direction" (share of its width).
const PAD_DEAD := 0.08
const SHOWN := 0.95
const DIMMED := 0.4
const FADE_SECONDS := 0.2
## Pixels of SVG art per design pixel (sharp on phone screens).
const ART_SCALE := 2.0
## Screen areas that dim the controls when a player is in them (prototype).
const PAD_DIM_AREA := Rect2(10, 500, 214, 220)
const BUTTON_DIM_AREA := Rect2(1100, 545, 170, 175)

const DEFS := """<defs>
<linearGradient id="gArm" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset=".55" stop-color="#EEF0F6"/><stop offset="1" stop-color="#C9CCDA"/></linearGradient>
<radialGradient id="gRed" cx=".45" cy=".32" r=".7"><stop offset="0" stop-color="#FF8A8A"/><stop offset=".55" stop-color="#E23B3B"/><stop offset="1" stop-color="#A81E2A"/></radialGradient>
</defs>"""
const CROSS := "M72 26 Q72 18 80 18 H120 Q128 18 128 26 V72 H174 Q182 72 182 80 V120 Q182 128 174 128 H128 V174 Q128 182 120 182 H80 Q72 182 72 174 V128 H26 Q18 128 18 120 V80 Q18 72 26 72 H72 Z"
const ARMS := {
	"u": "M72 26 Q72 18 80 18 H120 Q128 18 128 26 V72 L100 100 L72 72 Z",
	"d": "M72 174 Q72 182 80 182 H120 Q128 182 128 174 V128 L100 100 L72 128 Z",
	"l": "M26 72 Q18 72 18 80 V120 Q18 128 26 128 H72 L100 100 L72 72 Z",
	"r": "M174 72 Q182 72 182 80 V120 Q182 128 174 128 H128 L100 100 L128 72 Z",
}
const ARROWS := {
	"u": "M100 30 l13 16 h-26z",
	"d": "M100 170 l13 -16 h-26z",
	"l": "M30 100 l16 -13 v26z",
	"r": "M170 100 l-16 -13 v26z",
}
const BUTTON_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 200 200">%s
<circle cx="100" cy="110" r="88" fill="#3C1361" fill-opacity=".75"/>
<circle cx="100" cy="100" r="88" fill="#FFFFFF" fill-opacity=".75" stroke="#3C1361" stroke-width="5"/>
<path d="M40 70 Q100 20 160 70" stroke="#FFFFFF" stroke-width="4" fill="none" stroke-linecap="round" opacity=".8"/>
<circle cx="100" cy="104" r="64" fill="#A81E2A" opacity=".9"/>
<circle cx="100" cy="100" r="64" fill="#E23B3B" fill-opacity=".92" stroke="#3C1361" stroke-width="4"/>
<path d="M70 74 Q100 58 130 74" stroke="#FF9A9A" stroke-width="6" fill="none" stroke-linecap="round"/>
<g transform="translate(100 108) rotate(-14)">
<path d="M0 -30 C6 -42 16 -44 24 -39" fill="none" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round"/>
<path d="M27 -46 l3 7 7 -2 -4 6 6 4 -7 1 1 7 -5 -5 -5 5 0 -7 -7 -1 6 -4 -4 -6 7 2z" fill="#FFE27A"/>
<g fill="#FFFFFF"><rect x="-22" y="-28" width="13" height="50" rx="5"/><rect x="-6" y="-32" width="13" height="54" rx="5"/><rect x="10" y="-28" width="13" height="50" rx="5"/></g>
</g></svg>"""

## The D-pad direction held now (zero when none).
var direction := Vector2i.ZERO
## A player is behind the pad / the button (they fade).
var dim_pad := false
var dim_button := false

var _pad_tex := {}
var _button_tex: Texture2D
var _pad_finger := -2
var _button_finger := -2
var _pad_alpha := SHOWN
var _button_alpha := SHOWN


func _init() -> void:
	size = MeledakWorld.DESIGN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: String in ["", "u", "d", "l", "r"]:
		_pad_tex[k] = _svg(_pad_svg(k))
	_button_tex = _svg(BUTTON_SVG % DEFS)


## A finger (or the mouse, -1) went down at [param global_pos]. Returns
## true when it landed on a control.
func press(finger: int, global_pos: Vector2) -> bool:
	var at := _local(global_pos)
	if PAD_RECT.has_point(at) and _pad_finger == -2:
		_pad_finger = finger
		_set_direction(_pad_dir(at))
		return true
	if BUTTON_RECT.grow(-6).has_point(at) and _button_finger == -2:
		_button_finger = finger
		dropped.emit()
		queue_redraw()
		return true
	return false


## A finger moved: the pad follows it.
func move(finger: int, global_pos: Vector2) -> void:
	if finger == _pad_finger:
		_set_direction(_pad_dir(_local(global_pos)))


## A finger lifted.
func release(finger: int) -> void:
	if finger == _pad_finger:
		_pad_finger = -2
		_set_direction(Vector2i.ZERO)
	if finger == _button_finger:
		_button_finger = -2
		queue_redraw()


## Lets go of everything (pause, round over).
func reset() -> void:
	_pad_finger = -2
	_button_finger = -2
	_set_direction(Vector2i.ZERO)


func _process(delta: float) -> void:
	var step := (SHOWN - DIMMED) * delta / FADE_SECONDS
	var pa := move_toward(_pad_alpha, DIMMED if dim_pad else SHOWN, step)
	var ba := move_toward(_button_alpha, DIMMED if dim_button else SHOWN, step)
	if pa != _pad_alpha or ba != _button_alpha:
		_pad_alpha = pa
		_button_alpha = ba
		queue_redraw()


func _draw() -> void:
	var key := ""
	match direction:
		Vector2i.UP: key = "u"
		Vector2i.DOWN: key = "d"
		Vector2i.LEFT: key = "l"
		Vector2i.RIGHT: key = "r"
	draw_texture_rect(_pad_tex[key], PAD_RECT, false, Color(1, 1, 1, _pad_alpha))
	var r := BUTTON_RECT
	if _button_finger != -2:
		# Pressed: a little smaller and lower.
		r = Rect2(r.get_center() - r.size * 0.46 + Vector2(0, 3), r.size * 0.92)
	draw_texture_rect(_button_tex, r, false, Color(1, 1, 1, _button_alpha))


func _set_direction(d: Vector2i) -> void:
	if d == direction:
		return
	direction = d
	direction_changed.emit(d)
	queue_redraw()


func _pad_dir(at: Vector2) -> Vector2i:
	var v := at - PAD_RECT.get_center()
	if v.length() < PAD_RECT.size.x * PAD_DEAD:
		return Vector2i.ZERO
	if absf(v.x) > absf(v.y):
		return Vector2i(int(signf(v.x)), 0)
	return Vector2i(0, int(signf(v.y)))


func _local(global_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * global_pos


## The D-pad picture (nothing held), for the instructions card.
static func pad_texture() -> Texture2D:
	return _svg(_pad_svg(""))


## The dynamite button picture, for the instructions card.
static func button_texture() -> Texture2D:
	return _svg(BUTTON_SVG % DEFS)


static func _pad_svg(held: String) -> String:
	var s := """<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 200 200">%s
<circle cx="100" cy="104" r="96" fill="#1E0E3D" fill-opacity=".45" stroke="#3C1361" stroke-opacity=".85" stroke-width="4"/>
<path d="%s" fill="#3C1361" fill-opacity=".6" stroke="#3C1361" stroke-opacity=".6" stroke-width="6" stroke-linejoin="round" transform="translate(0 9)"/>
<path d="%s" fill="#FFFFFF" fill-opacity=".48" transform="translate(0 5)"/>
<path d="%s" fill="#FFFFFF" fill-opacity=".8" stroke="#3C1361" stroke-width="4.5" stroke-linejoin="round"/>
<path d="M84 84 L116 116 M116 84 L84 116" stroke="#FFFFFF" stroke-opacity=".55" stroke-width="2"/>
<path d="M80 26 H120 M26 80 V120" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" opacity=".9"/>
""" % [DEFS, CROSS, CROSS, CROSS]
	for k: String in ARMS:
		if k == held:
			s += '<path d="%s" fill="#E23B3B" stroke="#3C1361" stroke-width="4" stroke-linejoin="round" transform="translate(0 4)"/>\n' % ARMS[k]
	s += '<circle cx="100" cy="100" r="14" fill="#FFFFFF" fill-opacity=".62" stroke="#FFFFFF" stroke-opacity=".85" stroke-width="2"/>\n'
	for k: String in ARROWS:
		var on := k == held
		s += '<path d="%s" fill="%s"%s/>\n' % [ARROWS[k], "#FFFFFF" if on else "#7B2CBF", ' transform="translate(0 4)"' if on else ""]
	return s + "</svg>"


static func _svg(svg: String) -> Texture2D:
	var img := Image.new()
	var err := img.load_svg_from_string(svg, ART_SCALE)
	if err != OK:
		push_error("MeledakTouch: SVG art did not load (%d)" % err)
		return PlaceholderTexture2D.new()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
