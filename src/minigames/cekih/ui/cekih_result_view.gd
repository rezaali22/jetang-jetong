## The CEKIH results (the design's "waktu habis, hasil" screen): "WAKTU
## HABIS!" with three cards on the left, the "HASIL" board on the right
## listing every participant by score (equal scores share a place) with
## their right and wrong counts, and a line counting down to the game
## picker. Rows get shorter as more players fit (1-4, 5-6, 7-8).
##
## Display only: the view hands it the final standings.
##
## Example:
##   var results := CekihResultView.new(cfg)
##   add_child(results)
##   results.show_standings(server.participants)
##   results.set_seconds_left(5)
class_name CekihResultView
extends Control

const PANEL_POS := Vector2(640, 40)
const PANEL_WIDTH := 600.0
const FRAME := Color("f4f4f4")
const BOARD := Color("16083a")
const CARD_PAPER := Color("fffdf6")
const CARD_BASE := Color("c9c0e6")
const SUIT_RED := Color("d4182a")

var config: CekihConfig
var _panel: _Panel
var _title: Label
var _body: Label
var _back: Label


func _init(p_config: CekihConfig) -> void:
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(CekihBackdrop.new(CekihBackdrop.dimmed(config.result_backdrop,
			config.result_backdrop_brightness, config.result_backdrop_saturation), false, 0.0))
	# The pixel photo stays blocky.
	get_child(0).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var stage := PlayUi.make_stage(self)

	_title = CekihLook.label("CEKIH_TIME_UP", CekihLook.bungee(), 104, CekihLook.WHITE, 16)
	CekihLook.shadow(_title, CekihLook.PINK, Vector2(8, 8), 16)
	# CSS line-height 0.95.
	_title.add_theme_constant_override("line_spacing", int(104 * 0.95 - CekihLook.bungee().get_height(104)))
	# One word a line, as the design's "WAKTU<br>HABIS!".
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	_title.position = Vector2(40, 52)
	_title.size = Vector2(520, 210)
	_title.pivot_offset = Vector2(0, 105)
	_title.rotation = deg_to_rad(-6)
	stage.add_child(_title)

	var cards := _Cards.new()
	cards.position = Vector2(40, 272)
	stage.add_child(cards)

	_body = CekihLook.label("", CekihLook.nunito(800), 18, CekihLook.WHITE)
	CekihLook.shadow(_body, CekihLook.INK, Vector2(2, 2), 0)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.position = Vector2(40, 430)
	_body.size = Vector2(440, 60)
	_body.text = tr("CEKIH_RESULT_BODY").format({"s": int(config.round_seconds),
			"good": config.points_correct, "bad": absi(config.points_wrong)})
	stage.add_child(_body)

	_back = CekihLook.label("", CekihLook.nunito(800), 18, CekihLook.WHITE)
	CekihLook.shadow(_back, CekihLook.INK, Vector2(2, 2), 0)
	_back.position = Vector2(40, 720 - 40 - 24)
	_back.size = Vector2(560, 24)
	_back.accessibility_live = AccessibilityServer.LIVE_POLITE
	stage.add_child(_back)

	_panel = _Panel.new()
	_panel.position = PANEL_POS
	stage.add_child(_panel)

	add_child(CekihBackdrop.new(null, false, 0.14))


## Fills the board from [param participants] (Array of
## [CekihServer.Participant]): highest score first, ties share a place and
## are listed by slot.
func show_standings(participants: Array) -> void:
	var scores := PackedInt32Array()
	var slots := PackedInt32Array()
	for p: CekihServer.Participant in participants:
		scores.append(p.score)
		slots.append(p.slot)
	var rows: Array = []
	for entry in CekihRules.ranking(scores, slots):
		var p: CekihServer.Participant = participants[entry.x]
		rows.append({
			"place": entry.y,
			"name": p.label,
			"note": tr("CEKIH_RESULT_ROW").format({"good": p.correct, "bad": p.wrong}),
			"score": p.score,
			"color": CekihLook.player_colors(p.slot, p.is_bot())[0],
		})
	_panel.set_rows(rows, tr("CEKIH_RESULT_TITLE"))
	_body.text = tr("CEKIH_RESULT_BODY").format({"s": int(config.round_seconds),
			"good": config.points_correct, "bad": absi(config.points_wrong)})


## The countdown line: back to the picker in [param seconds].
func set_seconds_left(seconds: int) -> void:
	_back.text = tr("CEKIH_RESULT_BACK").format({"n": maxi(0, seconds)})


## The "HASIL" board: a light frame, a chequered header, a row per player.
class _Panel:
	extends Control

	const BORDER := 6.0
	const HEADER := 90.0

	var _mask: _Mask
	var _inner: _Inner

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(CekihResultView.PANEL_WIDTH, 200)
		_mask = _Mask.new()
		_mask.position = Vector2(BORDER, BORDER)
		_mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		add_child(_mask)
		_inner = _Inner.new()
		_mask.add_child(_inner)

	func set_rows(rows: Array, title: String) -> void:
		var n := maxi(1, rows.size())
		var row_h := 82.0 if n <= 4 else (64.0 if n <= 6 else 52.0)
		var gap := 10.0 if n <= 6 else 8.0
		var inner_h := HEADER + 16.0 + n * row_h + (n - 1) * gap + 20.0
		size = Vector2(CekihResultView.PANEL_WIDTH, inner_h + BORDER * 2)
		_mask.size = size - Vector2(BORDER, BORDER) * 2
		_mask.queue_redraw()
		_inner.size = _mask.size
		_inner.rows = rows
		_inner.title = title
		_inner.row_h = row_h
		_inner.gap = gap
		_inner.big = 44 if n <= 4 else (36 if n <= 6 else 30)
		_inner.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		draw_style_box(CekihLook.box(CekihLook.INK, 18), Rect2(Vector2(0, 10), size))
		draw_style_box(CekihLook.box(CekihResultView.FRAME, 18), Rect2(Vector2.ZERO, size))


## The board's rounded inside: its shape clips the header and rows.
class _Mask:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(CekihLook.box(CekihResultView.BOARD, 12), Rect2(Vector2.ZERO, size))


## Inside the frame: the header, the rows, the dark inner edge.
class _Inner:
	extends Control

	var rows: Array = []
	var title: String = ""
	var row_h := 82.0
	var gap := 10.0
	var big := 44

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# The chequered flag header (16 px squares).
		var header_h := _Panel.HEADER - 4.0
		var y := 0.0
		while y < header_h:
			var x := 0.0
			while x < size.x:
				var dark := (int(x / 16.0) + int(y / 16.0)) % 2 == 0
				draw_rect(Rect2(x, y, 16, minf(16, header_h - y)), CekihLook.INK if dark else CekihLook.WHITE)
				x += 16.0
			y += 16.0
		draw_rect(Rect2(0, header_h, size.x, 4), CekihLook.INK)
		CekihLook.outlined_text(self, CekihLook.bungee(), Vector2(24, 16), title, 54, CekihLook.YELLOW, 12)
		var font := CekihLook.bungee()
		var top := _Panel.HEADER + 16.0
		for r: Dictionary in rows:
			var rect := Rect2(20, top, size.x - 40, row_h)
			draw_style_box(CekihLook.box(CekihLook.INK, 12), Rect2(rect.position + Vector2(0, 5), rect.size))
			draw_style_box(CekihLook.box(r.color, 12, 4), rect)
			var mid := rect.position.y + rect.size.y * 0.5
			var place := str(r.place)
			CekihLook.outlined_text(self, font, Vector2(rect.position.x + 22, mid - big * 0.5), place, big, CekihLook.YELLOW, 7)
			var name_x := rect.position.x + 22 + 56 + 14
			CekihLook.outlined_text(self, font, Vector2(name_x, mid - 20), r.name, 22, CekihLook.WHITE, 5)
			CekihLook.outlined_text(self, CekihLook.nunito(800), Vector2(name_x, mid + 6), r.note, 14, CekihLook.WHITE, 0)
			var score := str(r.score)
			CekihLook.outlined_text(self, font, Vector2(rect.end.x - 22 - CekihLook.text_width(font, score, big), mid - big * 0.5),
					score, big, CekihLook.WHITE, 8)
			top += row_h + gap
		# The dark inner edge.
		var edge := CekihLook.box(Color(0, 0, 0, 0), 12, 4)
		edge.draw_center = false
		draw_style_box(edge, Rect2(Vector2.ZERO, size))


## Three tipped cards: diamond, spade, heart.
class _Cards:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(304, 150)

	func _draw() -> void:
		var spec := [[CekihRules.Suit.DIAMONDS, -8.0, 0.0], [CekihRules.Suit.SPADES, 4.0, -10.0],
				[CekihRules.Suit.HEARTS, -3.0, 0.0]]
		for i in spec.size():
			var centre := Vector2(46 + i * 106, 75 + spec[i][2])
			draw_set_transform(centre, deg_to_rad(spec[i][1]))
			var r := Rect2(-46, -65, 92, 130)
			draw_style_box(CekihLook.box(CekihLook.INK, 17), Rect2(r.position + Vector2(-5, 3), r.size + Vector2(10, 10)))
			draw_style_box(CekihLook.box(CekihResultView.CARD_BASE, 12), Rect2(r.position + Vector2(0, 8), r.size))
			draw_style_box(CekihLook.box(CekihResultView.CARD_PAPER, 12, 5), r)
			var suit: CekihRules.Suit = spec[i][0]
			var ink := CekihLook.INK if suit == CekihRules.Suit.SPADES else CekihResultView.SUIT_RED
			CekihCardView.draw_suit(self, suit, Rect2(-23, -23, 46, 46), ink)
		draw_set_transform(Vector2.ZERO)
