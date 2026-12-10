## MELEDAK's touch controls on the 1280 x 720 stage: a joystick fixed
## bottom-left and the red dynamite button bottom-right. A finger down within
## [constant GRAB_RADIUS] of the stick's middle grabs it, and pressing straight
## on an arrow already walks that way. The finger's offset from the middle
## reads one of four directions (the arrow held turns red); the finger may
## drift past the rim and still steer. Each control fades while a player
## stands behind it. Fingers are tracked by touch index, so moving and
## dropping work at once.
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
## The stick's direction changed ([member direction]).
signal direction_changed(dir: Vector2i)

## The stick's middle, where it is always drawn.
const STICK_REST := Vector2(150, 575)
## A finger down this close to the stick's middle grabs it (a margin past
## the drawn rim, so a thumb that lands a little off still steers).
const GRAB_RADIUS := 185.0
## Radius of the drawn base.
const STICK_RADIUS := 115.0
## Radius of the drawn knob.
const KNOB_RADIUS := 50.0
## How far the knob travels from the base's middle.
const KNOB_REACH := 72.0
## A push shorter than this means no direction.
const STICK_DEAD := 16.0
## To turn from one axis to the other the new axis must lead by this share,
## so a push along a diagonal does not flicker between two directions.
const AXIS_BIAS := 1.2
const BUTTON_RECT := Rect2(1280 - 26 - 140, 720 - 22 - 140, 140, 140)
const SHOWN := 0.95
## The resting stick, a hint of where to put a thumb.
const IDLE := 0.7
const DIMMED := 0.35
const FADE_SECONDS := 0.2
## Pixels of SVG art per design pixel (sharp on phone screens).
const ART_SCALE := 2.0
## Screen areas that dim the controls when a player is in them.
const PAD_DIM_AREA := Rect2(20, 450, 260, 270)
const BUTTON_DIM_AREA := Rect2(1100, 545, 170, 175)

const DEFS := """<defs>
<radialGradient id="gRed" cx=".45" cy=".32" r=".7"><stop offset="0" stop-color="#FF8A8A"/><stop offset=".55" stop-color="#E23B3B"/><stop offset="1" stop-color="#A81E2A"/></radialGradient>
<radialGradient id="gKnob" cx=".42" cy=".3" r=".75"><stop offset="0" stop-color="#FFFFFF"/><stop offset=".6" stop-color="#F1EEF8"/><stop offset="1" stop-color="#CFC8E2"/></radialGradient>
</defs>"""
## Chevrons on the base's rim, pointing out (200 x 200 base art).
const ARROWS := {
	"u": "M100 18 l20 22 h-40z",
	"d": "M100 182 l20 -22 h-40z",
	"l": "M18 100 l22 -20 v40z",
	"r": "M182 100 l-22 -20 v40z",
}
## A quarter of the rim facing each way, lit red when held: wider than the
## knob, so it still shows beside a knob pushed over the chevron.
const RIM_ARCS := {
	"u": "M36.4 36.4 A90 90 0 0 1 163.6 36.4",
	"d": "M163.6 163.6 A90 90 0 0 1 36.4 163.6",
	"l": "M36.4 163.6 A90 90 0 0 1 36.4 36.4",
	"r": "M163.6 36.4 A90 90 0 0 1 163.6 163.6",
}
## The knob (200 x 200 art, a circle of radius 87 in the middle, so it
## scales to [constant KNOB_RADIUS]).
const KNOB_ART := """<circle cx="100" cy="110" r="87" fill="#3C1361" fill-opacity=".7"/>
<circle cx="100" cy="100" r="87" fill="url(#gKnob)" stroke="#3C1361" stroke-width="8"/>
<path d="M52 70 Q100 30 148 70" stroke="#FFFFFF" stroke-width="10" fill="none" stroke-linecap="round" opacity=".9"/>
<circle cx="100" cy="100" r="40" fill="none" stroke="#7B2CBF" stroke-opacity=".35" stroke-width="6"/>"""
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

## The stick direction held now (zero when none).
var direction := Vector2i.ZERO
## A player is behind the resting stick / the button (they fade).
var dim_pad := false
var dim_button := false
## The finger on the stick, in stage pixels ([constant STICK_REST] while no
## finger holds it).
var stick_finger := STICK_REST

var _base_tex := {}
var _knob_tex: Texture2D
var _button_tex: Texture2D
var _pad_finger := -2
var _button_finger := -2
var _pad_alpha := IDLE
var _button_alpha := SHOWN


func _init() -> void:
	size = MeledakWorld.DESIGN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: String in ["", "u", "d", "l", "r"]:
		_base_tex[k] = _svg(_base_svg(k))
	_knob_tex = _svg(_wrap(KNOB_ART))
	_button_tex = _svg(BUTTON_SVG % DEFS)


## A finger (or the mouse, -1) went down at [param global_pos]. Returns
## true when it landed on a control.
func press(finger: int, global_pos: Vector2) -> bool:
	var at := _local(global_pos)
	if BUTTON_RECT.grow(-6).has_point(at) and _button_finger == -2:
		_button_finger = finger
		dropped.emit()
		queue_redraw()
		return true
	if at.distance_to(STICK_REST) <= GRAB_RADIUS and _pad_finger == -2:
		_pad_finger = finger
		_steer(at)
		return true
	return false


## A finger moved: the stick follows it.
func move(finger: int, global_pos: Vector2) -> void:
	if finger != _pad_finger:
		return
	_steer(_local(global_pos))


## A finger lifted.
func release(finger: int) -> void:
	if finger == _pad_finger:
		_let_go_of_stick()
	if finger == _button_finger:
		_button_finger = -2
		queue_redraw()


## Lets go of everything (pause, round over).
func reset() -> void:
	_let_go_of_stick()
	_button_finger = -2
	queue_redraw()


## The direction a stick pushed by [param push] reads, given the one held
## now ([param current]): none inside [constant STICK_DEAD], else the
## longer axis, where the axis already held keeps winning until the other
## leads by [constant AXIS_BIAS].
static func stick_direction(push: Vector2, current: Vector2i) -> Vector2i:
	if push.length() < STICK_DEAD:
		return Vector2i.ZERO
	var ax := absf(push.x)
	var ay := absf(push.y)
	var horizontal := ax > ay
	if current.x != 0:
		horizontal = ay <= ax * AXIS_BIAS
	elif current.y != 0:
		horizontal = ax > ay * AXIS_BIAS
	if horizontal:
		return Vector2i(int(signf(push.x)), 0)
	return Vector2i(0, int(signf(push.y)))


func _process(delta: float) -> void:
	var step := (SHOWN - DIMMED) * delta / FADE_SECONDS
	var pad_to := SHOWN if _pad_finger != -2 else (DIMMED if dim_pad else IDLE)
	var pa := move_toward(_pad_alpha, pad_to, step)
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
	var tint := Color(1, 1, 1, _pad_alpha)
	draw_texture_rect(_base_tex[key], _circle(STICK_REST, STICK_RADIUS), false, tint)
	var knob := STICK_REST + (stick_finger - STICK_REST).limit_length(KNOB_REACH)
	draw_texture_rect(_knob_tex, _circle(knob, KNOB_RADIUS), false, tint)
	var r := BUTTON_RECT
	if _button_finger != -2:
		# Pressed: a little smaller and lower.
		r = Rect2(r.get_center() - r.size * 0.46 + Vector2(0, 3), r.size * 0.92)
	draw_texture_rect(_button_tex, r, false, Color(1, 1, 1, _button_alpha))


func _steer(at: Vector2) -> void:
	stick_finger = at
	_set_direction(stick_direction(at - STICK_REST, direction))
	queue_redraw()


func _let_go_of_stick() -> void:
	_pad_finger = -2
	stick_finger = STICK_REST
	_set_direction(Vector2i.ZERO)
	queue_redraw()


func _set_direction(d: Vector2i) -> void:
	if d == direction:
		return
	direction = d
	direction_changed.emit(d)
	queue_redraw()


func _local(global_pos: Vector2) -> Vector2:
	if not is_inside_tree():
		return global_pos
	return get_global_transform_with_canvas().affine_inverse() * global_pos


static func _circle(center: Vector2, radius: float) -> Rect2:
	return Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## The joystick picture (nothing held), for the instructions card.
static func pad_texture() -> Texture2D:
	# Both pictures are 200 x 200, so the knob shrinks by the radii's ratio.
	var knob := '<g transform="translate(100 100) scale(%.3f) translate(-100 -100)">%s</g>' % [KNOB_RADIUS / STICK_RADIUS, KNOB_ART]
	return _svg(_base_svg("").replace("</svg>", knob + "</svg>"))


## The dynamite button picture, for the instructions card.
static func button_texture() -> Texture2D:
	return _svg(BUTTON_SVG % DEFS)


static func _wrap(body: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 200 200">%s\n%s</svg>' % [DEFS, body]


## The base, a 200 x 200 picture drawn [constant STICK_RADIUS] round.
static func _base_svg(held: String) -> String:
	var s := """<circle cx="100" cy="104" r="94" fill="#1E0E3D" fill-opacity=".45"/>
<circle cx="100" cy="100" r="92" fill="#FFFFFF" fill-opacity=".18" stroke="#3C1361" stroke-opacity=".9" stroke-width="5"/>
<circle cx="100" cy="100" r="85" fill="none" stroke="#FFFFFF" stroke-opacity=".55" stroke-width="3"/>
<circle cx="100" cy="100" r="52" fill="#3C1361" fill-opacity=".18"/>
"""
	if RIM_ARCS.has(held):
		s += '<path d="%s" fill="none" stroke="#E23B3B" stroke-width="10" stroke-linecap="round"/>\n' % RIM_ARCS[held]
	for k: String in ARROWS:
		var on := k == held
		s += '<path d="%s" fill="%s" stroke="#3C1361" stroke-width="4" stroke-linejoin="round"/>\n' % [ARROWS[k], "#E23B3B" if on else "#FFFFFF"]
	return _wrap(s)


static func _svg(svg: String) -> Texture2D:
	var img := Image.new()
	var err := img.load_svg_from_string(svg, ART_SCALE)
	if err != OK:
		push_error("MeledakTouch: SVG art did not load (%d)" % err)
		return PlaceholderTexture2D.new()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
