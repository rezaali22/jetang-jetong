## MELEDAK's heads-up display on the 1280 x 720 stage, from the prototype:
## eight slanted score plates (P1-P4 left, P5-P8 right; P1's tag red with
## "KAMU"), the 02:00 timer between them (red and blinking in the last
## 30 s), the kill feed under the right plates (three lines, each fading
## after 2.2 s) and the big slam banners (READY, GO!, the sudden death
## warning). "RUN OUT!" at the end is the shared [RunOutBanner].
##
## Example:
##   var hud := MeledakHud.new(8, 0)
##   stage.add_child(hud)
##   hud.set_score(2, 3)
##   hud.banner(ReadyGoConfig.GO_TEXT, false, 0.8)
class_name MeledakHud
extends Control

const TOP := 8.0
const SIDE := 12.0
const ROW_H := 46.0
const GAP := 6.0
const PLATE_H := 40.0
const TIMER_SIZE := Vector2(150, 42)
const TAG_W := 56.0
const SKEW := 9.0
const BUMP_SECONDS := 0.4
const FEED_LINES := 3
const FEED_SECONDS := 2.2
const FEED_FADE := 0.4
const FEED_TOP := 60.0
const FEED_RIGHT := 16.0
const BANNER_TOP := 300.0
const BANNER_SMALL_TOP := 120.0
const SLAM_SECONDS := 0.3
const HOT_BLINK := 0.6
const TAG_BG := Color("6e6a86")
const PLATE_BG := Color("1e0e3d")
const TIMER_SHADOW := Color("c2510a")
const HOT := Color("ff5c5c")
const FEED_BG := Color(0.118, 0.055, 0.239, 0.82)

var player_count: int
var local_index: int
## Seconds left shown on the timer.
var seconds_left := 120.0
## Red and blinking (the last 30 s of play).
var hot := false

var _scores: PackedInt32Array = PackedInt32Array()
var _bumps: PackedFloat32Array = PackedFloat32Array()
## { parts: [[text, color], ...], t }
var _feed: Array[Dictionary] = []
var _banner_text := ""
var _banner_small := false
var _banner_t := 0.0
var _banner_life := 0.0
var _clock := 0.0
var _timer_box := StyleBoxFlat.new()
var _feed_box := StyleBoxFlat.new()


func _init(p_player_count: int, p_local_index: int) -> void:
	player_count = p_player_count
	local_index = p_local_index
	_scores.resize(player_count)
	_bumps.resize(player_count)
	_bumps.fill(BUMP_SECONDS)
	size = MeledakWorld.DESIGN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_box.set_corner_radius_all(10)
	_timer_box.set_border_width_all(3)
	_timer_box.expand_margin_left = 3
	_timer_box.expand_margin_right = 3
	_timer_box.expand_margin_top = 3
	_timer_box.expand_margin_bottom = 3
	_timer_box.border_color = MeledakLook.INK
	_timer_box.anti_aliasing = true
	_feed_box.set_corner_radius_all(8)
	_feed_box.set_border_width_all(2)
	_feed_box.anti_aliasing = true


## Shows [param score] for player [param index], with a bump.
func set_score(index: int, score: int) -> void:
	_scores[index] = score
	_bumps[index] = 0.0


## Adds a kill-feed line made of [param parts]: [[text, color], ...].
func feed(parts: Array) -> void:
	_feed.append({"parts": parts, "t": 0.0})
	while _feed.size() > FEED_LINES:
		_feed.pop_front()


## A slam banner for [param seconds]: big in the middle, or small ([param small]) up top.
func banner(text: String, small: bool, seconds: float) -> void:
	_banner_text = text
	_banner_small = small
	_banner_t = 0.0
	_banner_life = seconds


func step(delta: float) -> void:
	_clock += delta
	for i in player_count:
		_bumps[i] = minf(BUMP_SECONDS, _bumps[i] + delta)
	for f in _feed:
		f.t += delta
	_feed = _feed.filter(func(f: Dictionary) -> bool: return f.t < FEED_SECONDS + FEED_FADE)
	if _banner_life > 0.0:
		_banner_t += delta
		if _banner_t >= _banner_life:
			_banner_life = 0.0
	queue_redraw()


func _draw() -> void:
	var side_w := (size.x - SIDE * 2.0 - TIMER_SIZE.x - GAP * 2.0) * 0.5
	var plate_w := (side_w - GAP * 3.0) / 4.0
	var y := TOP + (ROW_H - PLATE_H) * 0.5
	for i in player_count:
		var x := SIDE + (i % 4) * (plate_w + GAP)
		if i >= 4:
			x += side_w + GAP + TIMER_SIZE.x + GAP
		_draw_plate(i, Rect2(x, y, plate_w, PLATE_H))
	_draw_timer(Rect2(SIDE + side_w + GAP, TOP + (ROW_H - TIMER_SIZE.y) * 0.5, TIMER_SIZE.x, TIMER_SIZE.y))
	_draw_feed()
	if _banner_life > 0.0:
		_draw_banner()


func _draw_plate(i: int, r: Rect2) -> void:
	var ink := MeledakLook.INK
	var me := i == local_index
	# Drop shadow, then the ink plate.
	draw_colored_polygon(_slant(Rect2(r.position + Vector2(0, 3), r.size), SKEW, SKEW), ink)
	draw_colored_polygon(_slant(r, SKEW, SKEW), ink)
	var inner := r.grow(-3.0)
	var tag := Rect2(inner.position, Vector2(TAG_W, inner.size.y))
	draw_colored_polygon(_slant(tag, 7.0, 8.0), MeledakLook.RED if me else TAG_BG)
	var score_r := Rect2(r.position.x + TAG_W, inner.position.y, r.end.x - 3.0 - (r.position.x + TAG_W), inner.size.y)
	draw_colored_polygon(_slant(score_r, 8.0, 7.0), PLATE_BG)
	var tri_x := score_r.end.x - 6.0
	draw_colored_polygon(PackedVector2Array([Vector2(tri_x - 9.0, score_r.position.y), Vector2(tri_x, score_r.position.y), Vector2(tri_x, score_r.position.y + 9.0)]), MeledakLook.YELLOW)
	# Tag: colour dot + "P1", and "KAMU"/"BOT" under it.
	var font := MeledakLook.pixel_font()
	var name := "P%d" % (i + 1)
	var nw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var row_w := 10.0 + 4.0 + nw
	var cx := tag.position.x + tag.size.x * 0.5
	var top := tag.position.y + 7.0
	var dot := Vector2(cx - row_w * 0.5 + 5.0, top + 5.0)
	draw_circle(dot, 5.0, Color.WHITE)
	draw_circle(dot, 3.0, MeledakLook.PLAYER_COLORS[i])
	var tx := cx - row_w * 0.5 + 14.0
	draw_string(font, Vector2(tx + 1.0, top + 11.0 + 1.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
	draw_string(font, Vector2(tx, top + 11.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	var sub := tr("MELEDAK_YOU") if me else "BOT"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
	draw_string(font, Vector2(cx - sw * 0.5, top + 23.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(1, 1, 1, 0.85))
	# The score, right-aligned; it swells yellow for a moment when it changes.
	var k := _bumps[i] / BUMP_SECONDS
	var swell := 1.0 + 0.25 * (k / 0.3 if k < 0.3 else (1.0 - k) / 0.7)
	var col := MeledakLook.YELLOW_LIGHT.lerp(Color.WHITE, 0.0 if k < 0.3 else (k - 0.3) / 0.7)
	if k >= 1.0:
		swell = 1.0
		col = Color.WHITE
	var text := "%02d" % _scores[i]
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var anchor := Vector2(score_r.end.x - 13.0 - w * 0.5, score_r.position.y + score_r.size.y * 0.5)
	draw_set_transform(anchor, 0.0, Vector2(swell, swell))
	draw_string(font, Vector2(-w * 0.5, 8.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
	draw_set_transform(Vector2.ZERO)


func _draw_timer(r: Rect2) -> void:
	var ink := MeledakLook.INK
	# The prototype's 3 px ink ring, and the same ring 4 px lower as a ledge.
	_timer_box.bg_color = ink
	_timer_box.border_color = ink
	draw_style_box(_timer_box, Rect2(r.position + Vector2(0, 4), r.size))
	_timer_box.bg_color = PLATE_BG
	draw_style_box(_timer_box, r)
	var s := ceili(seconds_left)
	var text := "%02d:%02d" % [s / 60, s % 60]
	var blink_off := hot and fmod(_clock, HOT_BLINK) >= HOT_BLINK * 0.5
	var font := MeledakLook.pixel_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var base := Vector2(r.position.x + (r.size.x - w) * 0.5, r.position.y + r.size.y * 0.5 + 13.0)
	draw_string(font, base + Vector2(5, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
	draw_string(font, base + Vector2(3, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, TIMER_SHADOW)
	if not blink_off:
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, HOT if hot else MeledakLook.YELLOW)


func _draw_feed() -> void:
	var font := MeledakLook.pixel_font()
	var y := FEED_TOP
	for f in _feed:
		var a := 1.0 - clampf((f.t - FEED_SECONDS) / FEED_FADE, 0.0, 1.0)
		var parts: Array = f.parts
		var w := 0.0
		for p: Array in parts:
			w += font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		w += 6.0 * maxf(0.0, parts.size() - 1)
		var box := Rect2(size.x - FEED_RIGHT - w - 16.0, y, w + 16.0, 18.0)
		_feed_box.bg_color = Color(FEED_BG, FEED_BG.a * a)
		_feed_box.border_color = Color(MeledakLook.INK, a)
		draw_style_box(_feed_box, box)
		var x := box.position.x + 8.0
		for p: Array in parts:
			draw_string(font, Vector2(x, y + 14.0), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(p[1], a))
			x += font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 6.0
		y += box.size.y + 4.0


func _draw_banner() -> void:
	var font := MeledakLook.pixel_font()
	var fs := 34 if _banner_small else 76
	var fill := MeledakLook.YELLOW_LIGHT if _banner_small else MeledakLook.YELLOW
	# The slam: from 3x and see-through to rest, in three steps.
	var k := floorf(minf(1.0, _banner_t / SLAM_SECONDS) * 3.0) / 3.0
	var scale := lerpf(3.0, 1.0, k)
	var a := k if k > 0.0 else 0.0
	var w := font.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var top := BANNER_SMALL_TOP if _banner_small else BANNER_TOP
	var mid := Vector2(size.x * 0.5, top + fs * 0.5)
	draw_set_transform(mid, 0.0, Vector2(scale, scale))
	var base := Vector2(-w * 0.5, fs * 0.5)
	var sh1 := 3.0 if _banner_small else 6.0
	var sh2 := 5.0 if _banner_small else 11.0
	draw_string(font, base + Vector2(sh2, sh2), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MeledakLook.INK, a))
	draw_string(font, base + Vector2(sh1, sh1), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(TIMER_SHADOW, a))
	draw_string(font, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(fill, a))
	draw_set_transform(Vector2.ZERO)


## A parallelogram in [param r]: the top edge starts [param left] in, the
## bottom edge ends [param right] short.
static func _slant(r: Rect2, left: float, right: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r.position.x + left, r.position.y), Vector2(r.end.x, r.position.y),
		Vector2(r.end.x - right, r.end.y), Vector2(r.position.x, r.end.y)])
