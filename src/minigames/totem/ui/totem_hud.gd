## TOTEM's heads-up layer over the play area, from the prototype: a board
## per seat along the top (tag, then containers left or the finish time;
## it shakes red while the seat is locked), the round timer bottom right (a
## pink ring running down, red and pulsing in the rush), the "GET READY!"
## band with the 3-2-1, and the "MULAI!" / "STOP!" banners.
##
## Each board sits over its seat's ship, as [TotemLayout] places them.
##
## Display only: [TotemView] sets [member clock] each frame and calls
## [method count], [method banner] and [method set_time].
##
## Example:
##   var hud := TotemHud.new(cfg, server, ["Santai", "Sedang", "Jago"], 1)
##   stage.add_child(hud)
##   hud.count(3)
##   hud.banner(tr("TOTEM_GO"), false)
class_name TotemHud
extends Control

const BOARD_TOP := 6.0
const BOARD_H := 48.0
const BOARD_MAX_W := 172.0
const TIMER := Rect2(1022, 584, 112, 112)
const BAND := Rect2(0, 230, 1280, 200)
const BANNER_Y := 250.0
const SLAM := 0.32
const NUM_SLAM := 0.28
const RING := Color("ff3cc8")
const RING_HOT := Color("ff3b3b")
const RING_OFF := Color("3a2160")
const BAD := Color("a3120c")

var config: TotemConfig
var server: TotemServer
## Seconds, from the view.
var clock := 0.0
## The difficulty names, by index (bots' boards).
var level_names: PackedStringArray
## The backdrop's name, handed on to the results screen.
var backdrop_name := ""

var _layout: TotemLayout
var _time_left := 30.0
var _hot := false
var _count := 0
var _count_at := -10.0
var _band := false
var _banner := ""
var _banner_stop := false
var _banner_at := -10.0
var _banner_out_at := INF
var _bad_at := {}


## [param local_slot]: the local player's slot (its board sits in the middle).
func _init(p_config: TotemConfig, p_server: TotemServer, p_level_names: PackedStringArray, local_slot: int = 1) -> void:
	config = p_config
	server = p_server
	level_names = p_level_names
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)
	_time_left = config.round_seconds
	_layout = TotemLayout.arrange(server.seats.size(), local_slot - 1, config)


## The timer shows [param seconds] left; [param hot] turns it red.
func set_time(seconds: float, hot: bool) -> void:
	_time_left = seconds
	_hot = hot


## The band with [param n] (3, 2, 1) slammed in; 0 takes the band away.
func count(n: int) -> void:
	_band = n > 0
	if n > 0 and n != _count:
		_count_at = clock
	_count = n


## A banner slammed in the middle: "MULAI!" (fades after
## [member TotemConfig.go_seconds]) or, with [param stop], "STOP!" (stays).
## Empty clears it.
func banner(text: String, stop: bool) -> void:
	_banner = text
	_banner_stop = stop
	_banner_at = clock
	_banner_out_at = INF if stop else clock + config.go_seconds


## [param slot]'s board shakes (a wrong press).
func shake(slot: int) -> void:
	_bad_at[slot] = clock


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	for s in server.seats:
		_draw_board(s)
	_draw_timer()
	if _band:
		_draw_band()
	if not _banner.is_empty():
		_draw_banner()


# --- Boards -----------------------------------------------------------------------------


func _draw_board(s: TotemServer.Seat) -> void:
	var pw := minf(_layout.widths[s.slot - 1] - 8.0, BOARD_MAX_W)
	var cx := _layout.xs[s.slot - 1]
	var bad := server.phase == TotemServer.Phase.PLAY and server.now_ms < s.stun_until
	var dx := 0.0
	var since: float = clock - _bad_at.get(s.slot, -10.0)
	if since < 0.3:
		dx = sin(since / 0.3 * TAU) * -4.0
	var r := Rect2(cx - pw * 0.5 + dx, BOARD_TOP, pw, BOARD_H)
	var cut := 10.0
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y),
			Vector2(r.end.x, r.end.y - cut), Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x, r.end.y),
			Vector2(r.position.x, r.position.y + cut)]), TotemArt.INK)
	var cols := TotemArt.seat_colors(s.slot, s.is_bot())
	var inner := r.grow(-3)
	var tag_w := inner.size.x * 0.44
	var tag := Rect2(inner.position, Vector2(tag_w, inner.size.y))
	var tag_pts := PackedVector2Array([tag.position + Vector2(cut - 3, 0), Vector2(tag.end.x, tag.position.y), tag.end,
			Vector2(tag.position.x, tag.end.y), tag.position + Vector2(0, cut - 3)])
	CekihLook.gradient_polygon(self, tag_pts, tag, CekihLook.gradient(PackedColorArray([cols[0], cols[1], cols[2]]), PackedFloat32Array([0.0, 0.55, 1.0])))
	var big := "BOT" if s.is_bot() else "P%d" % s.slot
	var sub := ("P%d · %s" % [s.slot, _level(s.bot_level)]) if s.is_bot() else tr("TOTEM_YOU")
	var big_fs := _fit(TotemArt.bungee(), big, 18, 12, tag.size.x - 6.0)
	TotemArt.outlined(self, TotemArt.bungee(), Vector2(tag.position.x, tag.position.y + 24), big, big_fs, TotemArt.CREAM, 5,
			TotemArt.INK, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
	var sans := TotemArt.open_sans(800)
	draw_string(sans, Vector2(tag.position.x, tag.position.y + 37), sub, HORIZONTAL_ALIGNMENT_CENTER,
			tag.size.x, _fit(sans, sub, 9, 7, tag.size.x - 4.0), Color(1, 1, 1, 0.9))
	var num := Rect2(tag.end.x + 3, inner.position.y, inner.end.x - tag.end.x - 3, inner.size.y)
	var num_pts := PackedVector2Array([num.position, Vector2(num.end.x, num.position.y), Vector2(num.end.x, num.end.y - cut + 3),
			Vector2(num.end.x - cut + 3, num.end.y), Vector2(num.position.x, num.end.y)])
	if s.is_finished():
		CekihLook.gradient_polygon(self, num_pts, num, CekihLook.gradient(PackedColorArray([Color("fff6c9"), TotemArt.GOLD]), PackedFloat32Array([0.0, 1.0])))
	else:
		draw_colored_polygon(num_pts, BAD if bad else cols[2])
	draw_colored_polygon(PackedVector2Array([num.position, num.position + Vector2(10, 0), num.position + Vector2(0, 10)]), TotemArt.YELLOW)
	var value := "%.2f" % (s.finish_ms / 1000.0) if s.is_finished() else str(server.left_of(s))
	var f := TotemArt.bungee()
	var fs := _fit(f, value, 19, 11, num.size.x - 12.0)
	var base := Vector2(num.position.x, num.position.y + num.size.y * 0.5 + fs * 0.36)
	if s.is_finished():
		draw_string(f, base, value, HORIZONTAL_ALIGNMENT_RIGHT, num.size.x - 8.0, fs, TotemArt.INK)
	else:
		TotemArt.outlined(self, f, base, value, fs, TotemArt.CREAM, 5, TotemArt.INK, HORIZONTAL_ALIGNMENT_RIGHT, num.size.x - 8.0)


## The largest size from [param from] down to [param least] at which
## [param text] fits in [param width].
static func _fit(f: Font, text: String, from: int, least: int, width: float) -> int:
	var fs := from
	while fs > least and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


func _level(level: int) -> String:
	return level_names[clampi(level, 0, level_names.size() - 1)] if not level_names.is_empty() else ""


# --- Timer ------------------------------------------------------------------------------


func _draw_timer() -> void:
	var c := TIMER.get_center()
	var p := clampf(_time_left / maxf(0.01, config.round_seconds), 0.0, 1.0)
	draw_circle(c + Vector2(0, 6), 60, TotemArt.INK, true, -1.0, true)
	draw_circle(c, 60, TotemArt.INK, true, -1.0, true)
	draw_arc(c, 49.5, 0.0, TAU, 64, RING_OFF, 13.0, true)
	if p > 0.0:
		draw_arc(c, 49.5, -PI * 0.5, -PI * 0.5 + TAU * p, maxi(4, int(64 * p)), RING_HOT if _hot else RING, 13.0, true)
	draw_circle(c, 43, TotemArt.INK, true, -1.0, true)
	CekihLook.gradient_ellipse(self, Rect2(c - Vector2(39, 39), Vector2(78, 78)),
			CekihLook.gradient(PackedColorArray([Color("3b1d72"), Color("160832")]), PackedFloat32Array([0.0, 1.0]), true, Vector2(0.5, 0.35), Vector2(1.0, 0.35)))
	var text := "%.1f" % _time_left
	var k := 1.0
	if _hot:
		k = 1.0 + 0.12 * (0.5 - 0.5 * cos(clock / 0.5 * PI))
	draw_set_transform(c, 0.0, Vector2(k, k))
	TotemArt.outlined(self, TotemArt.bungee(), Vector2(-56, 10.5), text, 29, Color("ff8a7a") if _hot else TotemArt.YELLOW, 5,
			TotemArt.INK, HORIZONTAL_ALIGNMENT_CENTER, 112)
	draw_set_transform(Vector2.ZERO)
	# The fuse spark on top, blinking.
	if fmod(clock, 0.18) < 0.09:
		var sp := Vector2(TIMER.position.x + 56, TIMER.position.y - 2)
		draw_circle(sp, 10, Color(1, 0.42, 0, 0.35), true, -1.0, true)
		draw_circle(sp, 6, Color("ffb000"), true, -1.0, true)
		draw_circle(sp, 3, Color("fff6c9"), true, -1.0, true)


# --- Band, banner -----------------------------------------------------------------------


func _draw_band() -> void:
	var r := BAND
	draw_rect(r.grow(10), TotemArt.INK)
	draw_rect(r.grow(6), TotemArt.GOLD)
	draw_rect(r, TotemArt.PURPLE_DEEP)
	# 115 degree stripes, 22 px of each 44.
	var slant := r.size.y * tan(deg_to_rad(25.0))
	var x := r.position.x - slant
	var lane := Color("4a1d8f")
	while x < r.end.x:
		var quad := PackedVector2Array([Vector2(x, r.end.y), Vector2(x + 24.3, r.end.y), Vector2(x + 24.3 + slant, r.position.y), Vector2(x + slant, r.position.y)])
		for part in Geometry2D.intersect_polygons(quad, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
			draw_colored_polygon(part, lane)
		x += 48.6
	TotemArt.outlined(self, TotemArt.bungee(), Vector2(0, r.position.y + 48), "GET READY!", 34, Color.WHITE, 7,
			TotemArt.INK, HORIZONTAL_ALIGNMENT_CENTER, 1280)
	if _count <= 0:
		return
	var e := clampf((clock - _count_at) / NUM_SLAM, 0.0, 1.0)
	var s := lerpf(3.0, 0.92, e / 0.6) if e < 0.6 else lerpf(0.92, 1.0, (e - 0.6) / 0.4)
	var a := minf(1.0, e / 0.6)
	draw_set_transform(Vector2(640, r.position.y + 128), deg_to_rad(-8.0 * (1.0 - e)), Vector2(s, s))
	var text := str(_count)
	var f := TotemArt.bungee()
	draw_string_outline(f, Vector2(-200, 50), text, HORIZONTAL_ALIGNMENT_CENTER, 400, 118, 12, Color(TotemArt.INK, a))
	draw_string(f, Vector2(-200, 50), text, HORIZONTAL_ALIGNMENT_CENTER, 400, 118, Color(TotemArt.ORANGE_DARK, a))
	draw_string_outline(f, Vector2(-200, 42), text, HORIZONTAL_ALIGNMENT_CENTER, 400, 118, 12, Color(TotemArt.INK, a))
	draw_string(f, Vector2(-200, 42), text, HORIZONTAL_ALIGNMENT_CENTER, 400, 118, Color(TotemArt.GOLD, a))
	draw_set_transform(Vector2.ZERO)


func _draw_banner() -> void:
	var e := clampf((clock - _banner_at) / SLAM, 0.0, 1.0)
	var s := lerpf(3.0, 0.92, e / 0.6) if e < 0.6 else lerpf(0.92, 1.0, (e - 0.6) / 0.4)
	var a := minf(1.0, e / 0.6)
	if clock >= _banner_out_at:
		var o := clampf((clock - _banner_out_at) / 0.3, 0.0, 1.0)
		if o >= 1.0:
			_banner = ""
			return
		a = 1.0 - o
		s = 1.0 + 0.2 * o
	var f := TotemArt.baloo(800)
	var fill := TotemArt.WRONG if _banner_stop else TotemArt.ORANGE
	var edge := Color.WHITE if _banner_stop else TotemArt.PURPLE_DEEP
	var drop := TotemArt.INK if _banner_stop else TotemArt.PURPLE_DEEP
	draw_set_transform(Vector2(640, BANNER_Y + 75), deg_to_rad(-8.0 * (1.0 - e)), Vector2(s, s))
	var base := Vector2(-640, 50)
	draw_string_outline(f, base + Vector2(0, 10), _banner, HORIZONTAL_ALIGNMENT_CENTER, 1280, 150, 28, Color(drop, a))
	draw_string(f, base + Vector2(0, 10), _banner, HORIZONTAL_ALIGNMENT_CENTER, 1280, 150, Color(drop, a))
	draw_string_outline(f, base, _banner, HORIZONTAL_ALIGNMENT_CENTER, 1280, 150, 28, Color(edge, a))
	draw_string(f, base, _banner, HORIZONTAL_ALIGNMENT_CENTER, 1280, 150, Color(fill, a))
	draw_set_transform(Vector2.ZERO)
