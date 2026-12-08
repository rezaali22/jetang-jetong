## One player's arcade score board (the design's "Pemain", 184 x 66 px):
## "P1".."P8" on the slot's colour, or "BOT" in gunmetal with a cyan number
## badge, and the score in a dark panel. The number counts up or down when
## it changes. The meter strip over the score is the player's right guesses
## out of the round's cards (see [member CekihConfig.card_limit]).
##
## Example:
##   var board := CekihScoreBoard.new(2, true, 1)   # slot 2, BOT 1
##   board.set_score(15)
##   board.set_share(3, 30)   # 3 right of the round's 30 cards: 10 %
class_name CekihScoreBoard
extends Control

const SIZE := Vector2(184, 66)
## How long the number takes to count to a new score.
const COUNT_SECONDS := 0.25
## How long the meter takes to ease to a new share.
const METER_SECONDS := 0.18
## The meter strip, and its fill inside the ink edge.
const METER := Rect2(106, 8, 70, 14)
const METER_SLANT := 0.1
## The fill starts right of the yellow corner (which is 18 px wide).
const METER_CORNER := 20.0

var slot: int
var is_bot: bool
var bot_number: int
## This player's right guesses this round.
var wins: int = 0
## What the right guesses are out of (the round's cards).
var answered: int = 0

var _shown_score: float = 0.0
var _target: int = 0
var _tween: Tween
## Filled share of the meter as drawn (0..1), eased towards the real one.
var _shown_fill: float = 0.0
var _meter_tween: Tween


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


## [param p_wins] of [param p_answered] cards were this player's; the meter
## eases to that share (at once with reduced motion or out of the tree).
## Out of 0: empty.
func set_share(p_wins: int, p_answered: int) -> void:
	wins = maxi(p_wins, 0)
	answered = maxi(p_answered, 0)
	var fill := clampf(float(wins) / answered, 0.0, 1.0) if answered > 0 else 0.0
	if _meter_tween:
		_meter_tween.kill()
	if JJUi.reduce_motion() or not is_inside_tree():
		_set_fill(fill)
		return
	_meter_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_meter_tween.tween_method(_set_fill, _shown_fill, fill, METER_SECONDS)


func _set_fill(v: float) -> void:
	_shown_fill = v
	queue_redraw()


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
	# The meter strip with its yellow corner, filled by the share.
	var meter := METER
	var slant := PackedVector2Array([Vector2(METER_SLANT, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	draw_colored_polygon(CekihLook.clip_polygon(meter, slant), CekihLook.INK)
	_draw_meter_fill(Rect2(meter.position.x + METER_CORNER, meter.position.y + 2.0,
			meter.size.x - METER_CORNER - 2.0, meter.size.y - 4.0), cols)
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


## The share of [param inner] (right of the yellow corner), in the slot's
## light colour, with a shine along its top.
func _draw_meter_fill(inner: Rect2, cols: Array[Color]) -> void:
	if _shown_fill <= 0.001:
		return
	var upto := Rect2(inner.position, Vector2(inner.size.x * _shown_fill, inner.size.y))
	draw_rect(upto, cols[1])
	draw_rect(Rect2(upto.position, Vector2(upto.size.x, 3)), Color(1, 1, 1, 0.45))
