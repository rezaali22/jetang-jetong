## Flat marks drawn over MELEDAK's 3D arena, where each thing is on
## screen: name plates over the bots, P1's bobbing arrow, the "KAMU!" pulse
## through the 3-2-1, floating words ("DUAR!", "+API", "JATUH!"), the
## white flash of a blast, and the purple strip along the bottom. Sizes
## and timings are the prototype's (1280 x 720 frame).
##
## Example:
##   var marks := MeledakMarks.new(world)
##   add_child(marks)
##   marks.pop(world.screen_point(head), "DUAR!", false)
class_name MeledakMarks
extends Control

const POP_LIFE := 0.9
## Head heights over the feet (units): the chibis, and the taller Koboi.
const HEAD_HEIGHT := MeledakActor.HEAD_Y
const FLASH_MAX := 0.45
const FLASH_DECAY := 7.0
const BOTTOM_BAR := 16.0

var world: MeledakWorld
## Seconds of white flash left (capped at [constant FLASH_MAX] when drawn).
var flash := 0.0
## True through the 3-2-1 (the "KAMU!" pulse shows).
var warmup := true
## Players to mark, set each frame: [player, feet point, head height].
var players: Array = []
var now := 0.0

var _pops: Array[Dictionary] = []
## Name plate boxes by colour.
var _plates := {}


func _init(p_world: MeledakWorld) -> void:
	world = p_world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A floating word at [param at] (screen): big orange-on-white, or small in
## [param color].
func pop(at: Vector2, text: String, small: bool, color: Color = Color.WHITE) -> void:
	_pops.append({"at": at, "s": text, "small": small, "c": color, "t": 0.0})


## Drops the floating words and the flash (dev screenshots jump ahead).
func clear() -> void:
	_pops.clear()
	flash = 0.0


## Every frame, after the players were placed.
func step(delta: float, p_now: float) -> void:
	now = p_now
	flash = maxf(0.0, flash - delta * FLASH_DECAY)
	for o in _pops:
		o.t += delta
	_pops = _pops.filter(func(o: Dictionary) -> bool: return o.t < POP_LIFE)
	queue_redraw()


func _draw() -> void:
	for e: Array in players:
		_mark(e[0], e[1], e[2])
	for o in _pops:
		_draw_pop(o)
	var r := get_rect()
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, r.size), Color(1, 1, 1, minf(FLASH_MAX, flash)))
	var bottom := world.screen_point(Vector3(world.state.cols * 0.5, 0.0, world.state.rows))
	draw_rect(Rect2(0, bottom.y, r.size.x, maxf(BOTTOM_BAR, r.size.y - bottom.y)), MeledakLook.INK)


func _mark(p: MeledakArenaState.Player, feet: Vector3, head_height: float) -> void:
	var foot := world.screen_point(feet)
	var head := world.screen_point(feet + Vector3(0, head_height, 0))
	var x := foot.x
	var y := foot.y + 6.0
	var h := head.y
	var ink := MeledakLook.INK
	var col: Color = MeledakLook.PLAYER_COLORS[p.index]
	if not p.is_bot:
		if warmup:
			var k := fmod(now * 1.6, 1.0)
			_ellipse(Vector2(x, y), Vector2(20.0 + k * 40.0, 8.0 + k * 16.0), Color(MeledakLook.YELLOW, 1.0 - k), 4.0)
			_text(Vector2(x, h - 52.0), tr("MELEDAK_YOU") + "!", MeledakLook.bungee(), 14, MeledakLook.YELLOW, 6)
		var ay := h - 30.0 + sin(now * 6.0) * 3.0
		var tri := PackedVector2Array([Vector2(x - 9, ay), Vector2(x + 9, ay), Vector2(x, ay + 10)])
		draw_colored_polygon(tri, col)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), ink, 2.5)
		_text(Vector2(x, ay - 5.0), "P1", MeledakLook.pixel_font(), 10, Color.WHITE, 4)
		return
	var tag := "P%d" % (p.index + 1)
	var font := MeledakLook.pixel_font()
	var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0
	var plate := Rect2(x - w * 0.5, h - 37.0, w, 15.0)
	_round_rect(plate, col, ink, 2.0, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 4, h - 22), Vector2(x + 4, h - 22), Vector2(x, h - 18)]), ink)
	draw_string(font, Vector2(x - w * 0.5 + 5.0, h - 25.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_pop(o: Dictionary) -> void:
	var t: float = o.t
	var k := t / 0.12 * 1.3 if t < 0.12 else (1.3 - (t - 0.12) / 0.08 * 0.3 if t < 0.2 else 1.0)
	var a := (POP_LIFE - t) / 0.2 if t > 0.7 else 1.0
	var at: Vector2 = o.at - Vector2(0, t * 18.0)
	var small: bool = o.small
	var size := 16 if small else 30
	var font := MeledakLook.bungee()
	var text: String = o.s
	draw_set_transform(at, -0.08, Vector2(k, k))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := Vector2(-w * 0.5, 0)
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5 if small else 8, Color(MeledakLook.INK, a))
	if small:
		draw_string(font, base + Vector2(3, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(o.c, a))
	else:
		draw_string(font, base + Vector2(3, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(MeledakLook.ORANGE, a))
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)


## Centred outlined text with its baseline at [param at].y.
func _text(at: Vector2, text: String, font: Font, size: int, fill: Color, outline: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := Vector2(at.x - w * 0.5, at.y)
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, MeledakLook.INK)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fill)


func _ellipse(c: Vector2, r: Vector2, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var a := i / 40.0 * TAU
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_polyline(pts, col, width, true)


func _round_rect(r: Rect2, fill: Color, border: Color, width: float, radius: float) -> void:
	if not _plates.has(fill):
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = border
		sb.set_border_width_all(int(width))
		sb.set_corner_radius_all(int(radius))
		sb.anti_aliasing = true
		_plates[fill] = sb
	draw_style_box(_plates[fill], r)
