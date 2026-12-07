## One player's arcade score board (the design's "Pemain", 184 x 66 px):
## "P1".."P8" on the slot's colour, or "BOT" in gunmetal with a cyan number
## badge, and the score in a dark panel. The number counts up or down when
## it changes.
##
## Example:
##   var board := CekihScoreBoard.new(2, true, 1)   # slot 2, BOT 1
##   board.set_score(15)
class_name CekihScoreBoard
extends Control

const SIZE := Vector2(184, 66)
## How long the number takes to count to a new score.
const COUNT_SECONDS := 0.25

var slot: int
var is_bot: bool
var bot_number: int

var _shown_score: float = 0.0
var _target: int = 0
var _tween: Tween


func _init(p_slot: int, p_is_bot: bool, p_bot_number: int = 0) -> void:
	slot = p_slot
	is_bot = p_is_bot
	bot_number = p_bot_number
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param score]; counts to it unless [param instant] (or reduced motion).
func set_score(score: int, instant: bool = false) -> void:
	if score == _target and not instant:
		return
	_target = score
	if _tween:
		_tween.kill()
	if instant or JJUi.reduce_motion() or not is_inside_tree():
		_shown_score = score
		queue_redraw()
		return
	_tween = create_tween()
	_tween.tween_method(_set_shown, _shown_score, float(score), COUNT_SECONDS)


func _set_shown(v: float) -> void:
	_shown_score = v
	queue_redraw()


func _draw() -> void:
	var cols := CekihLook.player_colors(slot, is_bot)
	# Outer shape: square corners but a cut bottom-left.
	var cut := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0.09, 1), Vector2(0, 0.76)])
	draw_colored_polygon(CekihLook.clip_polygon(Rect2(Vector2.ZERO, SIZE), cut), CekihLook.INK)
	var inner := Rect2(3, 3, SIZE.x - 6, SIZE.y - 6)
	draw_colored_polygon(CekihLook.clip_polygon(inner, cut), cols[0])
	# The 4 px light top edge.
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 4)), cols[1])
	# The score panel, cut on its left.
	var panel_cut := PackedVector2Array([Vector2(0.16, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0.52)])
	draw_colored_polygon(CekihLook.clip_polygon(Rect2(86, 3, SIZE.x - 89, SIZE.y - 6), panel_cut), CekihLook.INK)
	draw_colored_polygon(CekihLook.clip_polygon(Rect2(89, 6, SIZE.x - 95, SIZE.y - 12), panel_cut), cols[2])
	# The meter strip with its yellow corner.
	var meter := Rect2(106, 8, SIZE.x - 114, 14)
	draw_colored_polygon(CekihLook.clip_polygon(meter, PackedVector2Array([Vector2(0.1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])), CekihLook.INK)
	draw_colored_polygon(PackedVector2Array([meter.position + Vector2(4, 0), meter.position + Vector2(18, 0), meter.position + Vector2(4, 14)]), CekihLook.YELLOW)
	var font := CekihLook.bungee()
	if is_bot:
		for k in 2:
			draw_circle(Vector2(15 + k * 16, 13), 7, CekihLook.INK, true, -1.0, true)
			draw_circle(Vector2(15 + k * 16, 13), 5, CekihLook.CYAN, true, -1.0, true)
		draw_circle(Vector2(5, 5), 13, CekihLook.INK, true, -1.0, true)
		draw_circle(Vector2(5, 5), 10, CekihLook.CYAN, true, -1.0, true)
		var n := str(bot_number)
		CekihLook.outlined_text(self, font, Vector2(5 - CekihLook.text_width(font, n, 13) * 0.5, -1.5), n, 13, CekihLook.INK, 0)
		CekihLook.outlined_text(self, font, Vector2(12, 26), "BOT", 25, CekihLook.CREAM, 7, Vector2(3, 3))
	else:
		CekihLook.outlined_text(self, font, Vector2(12, 14), "P%d" % slot, 30, CekihLook.CREAM, 7, Vector2(3, 3))
	var score := str(roundi(_shown_score))
	CekihLook.outlined_text(self, font, Vector2(SIZE.x - 12 - CekihLook.text_width(font, score, 28), SIZE.y - 7 - 28),
			score, 28, CekihLook.WHITE, 6)
