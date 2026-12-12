## The TOTEM results over the stopped play area, from the prototype: a dark
## veil with slow golden rays and confetti, "P1 MENANG!" (or "JUARA
## BARENG!") with a line on why, the winners dancing on purple podiums on
## the left, and the "HASIL" card on the right listing every seat by place
## (finish time, or containers left, and misses). A line under the card says
## a tap goes back to the game picker (the view decides when taps count).
## Alone (Main Sendiri) there is nobody to beat: the title is "SELESAI!"
## with the time, or "WAKTU HABIS!" with the containers left (and nobody dances).
##
## Display only: the view hands it the standings.
##
## Example:
##   var results := TotemResultView.new()
##   add_child(results)
##   results.show_standings(server.standings(), level_names, "Jembatan sungai")
##   results.show_tap_prompt(true)
class_name TotemResultView
extends Control

const VEIL := Color(0.047, 0.016, 0.11, 0.7)
const RAYS_AT := Vector2(290, 300)
const TITLE := Rect2(30, 44, 540, 80)
const CHAMPS := Rect2(30, 220, 540, 440)
const CARD := Rect2(610, 36, 640, 0)
const ROW_H := 52.0
const ROW_GAP := 6.0
const ROW_WIN := Color("fff1c9")
const CONFETTI: Array[Color] = [Color("ffc93c"), Color("ff3cc8"), Color("2f86ff"), Color("2fd968"), Color("ff3b3b"), Color.WHITE]

## Seconds, from the view.
var clock := 0.0

var _rows: Array[TotemServer.Seat] = []
var _champs: Array[TotemServer.Seat] = []
var _total := 50
var _level_names := PackedStringArray()
var _backdrop := ""
var _shown_at := 0.0
var _tap := false
## One seat: the player alone against the clock.
var _solo := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param standings] (best first, as [method TotemServer.standings]).
## [param total] is the totem's size; [param level_names] names the bots'
## difficulties; [param backdrop] is the round's backdrop name.
func show_standings(standings: Array[TotemServer.Seat], total: int, level_names: PackedStringArray, backdrop: String) -> void:
	_rows = standings
	_total = total
	_level_names = level_names
	_backdrop = backdrop
	_solo = standings.size() == 1
	_champs.clear()
	for s in standings:
		if s.rank == 1 and (not _solo or s.is_finished()):
			_champs.append(s)
	_shown_at = clock
	_tap = false
	queue_redraw()


## The slots that won.
func champion_slots() -> Array[int]:
	var out: Array[int] = []
	for s in _champs:
		out.append(s.slot)
	return out


## Shows (or hides) the "tap to go back" line.
func show_tap_prompt(on: bool) -> void:
	_tap = on
	queue_redraw()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var stage := (size - Vector2(1280, 720)) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), VEIL)
	draw_set_transform(stage)
	var e := clock - _shown_at
	_draw_rays(e)
	_draw_confetti(e)
	_draw_title(e)
	_draw_champs()
	_draw_card(e)
	draw_set_transform(Vector2.ZERO)


func _draw_rays(_e: float) -> void:
	var turn := fmod(clock / 30.0, 1.0) * TAU
	for i in 23:
		var a := turn + deg_to_rad(i * 16.0)
		var b := a + deg_to_rad(8.0)
		draw_colored_polygon(PackedVector2Array([RAYS_AT, RAYS_AT + Vector2(cos(a), sin(a)) * 900.0,
				RAYS_AT + Vector2(cos(b), sin(b)) * 900.0]), Color(1, 0.79, 0.24, 0.16))


func _draw_confetti(_e: float) -> void:
	for i in 40:
		var dur := 2.2 + ((i * 7) % 10) / 5.0
		var p := fmod(clock + ((i * 13) % 30) / 10.0, dur) / dur
		var at := Vector2(fmod(i * 31.7, 1280.0), -20.0 + 780.0 * p)
		draw_set_transform(Vector2(at.x, at.y) + (size - Vector2(1280, 720)) * 0.5, p * TAU * 2.0)
		draw_rect(Rect2(-5, -7, 10, 14), CONFETTI[i % CONFETTI.size()])
	draw_set_transform((size - Vector2(1280, 720)) * 0.5)


func _draw_title(e: float) -> void:
	var k := clampf(e / 0.55, 0.0, 1.0)
	var s := lerpf(3.0, 1.0, _ease_back(k))
	var title := _title()
	var f := TotemArt.baloo(800)
	var fs := 74
	while fs > 36 and f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > TITLE.size.x:
		fs -= 2
	var stage := (size - Vector2(1280, 720)) * 0.5
	draw_set_transform(stage + TITLE.get_center(), deg_to_rad(-3.0), Vector2(s, s))
	var base := Vector2(-TITLE.size.x * 0.5, fs * 0.36)
	var a := minf(1.0, k * 2.0)
	# Orange drop, purple edge, gold face (the prototype's gradient text).
	draw_string_outline(f, base + Vector2(0, 7), title, HORIZONTAL_ALIGNMENT_CENTER, TITLE.size.x, fs, 12, Color(TotemArt.ORANGE_DARK, a))
	draw_string(f, base + Vector2(0, 7), title, HORIZONTAL_ALIGNMENT_CENTER, TITLE.size.x, fs, Color(TotemArt.ORANGE_DARK, a))
	draw_string_outline(f, base, title, HORIZONTAL_ALIGNMENT_CENTER, TITLE.size.x, fs, 12, Color(TotemArt.PURPLE_DEEP, a))
	draw_string(f, base, title, HORIZONTAL_ALIGNMENT_CENTER, TITLE.size.x, fs, Color(TotemArt.GOLD, a))
	draw_set_transform(stage)
	var sub := _subtitle()
	var sans := TotemArt.open_sans(700)
	draw_string(sans, Vector2(TITLE.position.x, 158 + 2), sub, HORIZONTAL_ALIGNMENT_CENTER, TITLE.size.x, 17, TotemArt.INK)
	draw_string(sans, Vector2(TITLE.position.x, 158), sub, HORIZONTAL_ALIGNMENT_CENTER, TITLE.size.x, 17, Color("ede6fa"))


## "P1 MENANG!", "JUARA BARENG!", or alone "SELESAI!" / "WAKTU HABIS!".
func _title() -> String:
	if _solo:
		return tr("TOTEM_FINISH") if not _rows.is_empty() and _rows[0].is_finished() else tr("TOTEM_TIME_UP")
	if _champs.size() > 1:
		return tr("TOTEM_TIE")
	return tr("TOTEM_WINS") % (_champs[0].label if not _champs.is_empty() else "")


## The line under the title: why they won, or alone the time or what is left.
func _subtitle() -> String:
	if _solo:
		if _rows.is_empty():
			return ""
		var me := _rows[0]
		if me.is_finished():
			return tr("TOTEM_SOLO_DONE_SUB") % [_total, "%.2f" % (me.finish_ms / 1000.0)]
		return tr("TOTEM_SOLO_LEFT_SUB") % (_total - me.cleared)
	if _champs.size() > 1:
		return tr("TOTEM_SUB_TIE")
	return tr("TOTEM_SUB_FINISH") if not _champs.is_empty() and _champs[0].is_finished() else tr("TOTEM_SUB_LEFT")


func _draw_champs() -> void:
	var n := _champs.size()
	if n == 0:
		return
	var s := 3.4 if n == 1 else (2.6 if n == 2 else (1.9 if n <= 4 else 1.4))
	var gap := CHAMPS.size.x / n
	var stage := (size - Vector2(1280, 720)) * 0.5
	var xf := Transform2D(0.0, stage + CHAMPS.position)
	draw_set_transform_matrix(xf)
	for i in n:
		var c := _champs[i]
		var x := gap * (i + 0.5)
		var y := 372.0
		TotemArt.round_box(self, Rect2(x - gap * 0.42, y, gap * 0.84, 40), 10, TotemArt.PURPLE, TotemArt.PURPLE_DEEP, 4)
		draw_string(TotemArt.bungee(), Vector2(x - gap * 0.42, y + 28), c.label, HORIZONTAL_ALIGNMENT_CENTER, gap * 0.84, 20 if n < 5 else 14, TotemArt.GOLD)
		TotemArt.girl(self, xf, Vector2(x, y), {"s": s, "t": clock + i * 0.4, "col": TotemArt.seat_colors(c.slot, c.is_bot())[1],
				"dance": true, "arm": "dance" if sin(clock * 1.4 + i) > 0.0 else "nose"})
	draw_set_transform(stage)


func _draw_card(e: float) -> void:
	var k := clampf((e - 0.15) / 0.45, 0.0, 1.0)
	if k <= 0.0:
		return
	var rows := _rows.size()
	var h := 22.0 + 42.0 + rows * (ROW_H + ROW_GAP) - ROW_GAP + 22.0
	var card := Rect2(CARD.position, Vector2(CARD.size.x, h))
	var stage := (size - Vector2(1280, 720)) * 0.5
	var s := lerpf(0.4, 1.0, _ease_back(k))
	var mid := card.get_center()
	draw_set_transform_matrix(Transform2D(0.0, Vector2(s, s), 0.0, stage + mid) * Transform2D(0.0, -mid))
	TotemArt.round_box(self, Rect2(card.position + Vector2(0, 12), card.size).grow(6), 32, PlayUi.PURPLE_DEEP)
	TotemArt.round_box(self, card.grow(6), 32, PlayUi.PURPLE_DEEP)
	TotemArt.round_box(self, card, 26, PlayUi.CARD)
	var x0 := card.position.x + 26.0
	var w := card.size.x - 52.0
	var y := card.position.y + 22.0
	draw_string(TotemArt.silkscreen(), Vector2(x0, y + 30), tr("TOTEM_RESULT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, TotemArt.PURPLE)
	draw_string(TotemArt.open_sans(700), Vector2(x0, y + 30), _backdrop, HORIZONTAL_ALIGNMENT_RIGHT, w, 14, TotemArt.MUTED)
	y += 42.0
	for s_ in _rows:
		_draw_row(s_, Rect2(x0, y, w, ROW_H))
		y += ROW_H + ROW_GAP
	if _tap:
		var sans := TotemArt.open_sans(700)
		var at := Vector2(card.position.x, card.end.y + 40)
		draw_string(sans, at + Vector2(0, 2), tr("TOTEM_BACK_TAP"), HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 17, TotemArt.INK)
		draw_string(sans, at, tr("TOTEM_BACK_TAP"), HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 17, Color("ede6fa"))
	draw_set_transform(stage)


func _draw_row(s: TotemServer.Seat, r: Rect2) -> void:
	var win := s.rank == 1
	if win:
		TotemArt.round_box(self, r.grow(3), 14, TotemArt.GOLD)
		TotemArt.round_box(self, r, 12, ROW_WIN)
	else:
		TotemArt.round_box(self, Rect2(r.position + Vector2(0, 2), r.size), 12, Color("dcd3ec"))
		TotemArt.round_box(self, r, 12, Color.WHITE)
	var mid := r.position.y + r.size.y * 0.5
	var pix := TotemArt.silkscreen()
	draw_string(pix, Vector2(r.position.x + 14, mid + 8), str(s.rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TotemArt.PURPLE)
	var dot := Vector2(r.position.x + 56, mid)
	draw_circle(dot, 9.0, TotemArt.seat_colors(s.slot, s.is_bot())[1], true, -1.0, true)
	draw_circle(dot, 9.0, PlayUi.PURPLE_DEEP, false, 3.0, true)
	var nm := "%s · %s" % [s.label, _level(s.bot_level)] if s.is_bot() else "%s · %s" % [s.label, tr("TOTEM_YOU")]
	var left := _total - s.cleared
	var det := (tr("TOTEM_DONE") if s.is_finished() else tr("TOTEM_LEFT_N") % left) + " · " + tr("TOTEM_MISS_N") % s.misses
	draw_string(TotemArt.open_sans(700), Vector2(r.position.x + 78, mid - 3), nm, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 240, 17, PlayUi.INK)
	draw_string(TotemArt.open_sans(600), Vector2(r.position.x + 78, mid + 15), det, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 240, 13, TotemArt.MUTED)
	var value := "%.2f" % (s.finish_ms / 1000.0) if s.is_finished() else str(left)
	var unit := tr("TOTEM_SEC") if s.is_finished() else tr("TOTEM_LEFT")
	var sans := TotemArt.open_sans(700)
	var uw := sans.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(sans, Vector2(r.end.x - 14 - uw, mid + 8), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TotemArt.MUTED)
	draw_string(pix, Vector2(r.position.x, mid + 9), value, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14 - uw - 3, 24, PlayUi.INK)


func _level(level: int) -> String:
	return _level_names[clampi(level, 0, _level_names.size() - 1)] if not _level_names.is_empty() else ""


## Overshoots a little past 1 and settles (the prototype's pop easing).
static func _ease_back(t: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3) + c * pow(t - 1.0, 2)
