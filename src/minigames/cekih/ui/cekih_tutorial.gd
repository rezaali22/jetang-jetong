## CEKIH's how-to-play card, shown between the title intro and Get Ready
## for [member CekihConfig.tutorial_seconds], like MELEDAK's and TOTEM's:
## "CARA MAIN" slams in over the purple sunburst; the white card gives the
## rule, one little round (three cards over a small dingdong) and the
## points beside it. In the round a smaller card is pressed first (the
## cross, "−5"), then the biggest (the circle, "+10"). Under it all, the
## card order, smallest to biggest, and a bar running down the time. Like
## Get Ready, taps do nothing; Back leaves.
##
## Example:
##   var card := CekihTutorial.new(config)
##   card.finished.connect(_open_get_ready)
##   card.back.connect(_leave_pre_round)
##   add_child(card)
class_name CekihTutorial
extends Control

## Time is up: on to Get Ready.
signal finished
## The Back key: back to the picker.
signal back

const BG_A := Color("2a1650")
const BG_B := Color("341a63")
const CARD := Rect2(230, 150, 820, 390)
const TITLE_TOP := 60.0
const SLAM_SECONDS := 0.4
const CARD_IN_DELAY := 0.2
const CARD_IN_SECONDS := 0.45
const RULE := Color("7b2cbf")
const MUTED := Color("6a5a8e")
const BAR_BG := Color("e2daf0")
const BAR := Color("ff3cc8")
const GOOD := Color("17a84a")
const BAD := Color("e0202c")

## Inside the white card: the demo on the left, the points on the right.
const PAD_X := 34.0
const DEMO_W := 350.0
const CARD_SCALE := 0.5
const CARD_STEP := 16.0
const CARDS_TOP := 92.0
const PAD_SCALE := 0.45
const PAD_TOP := 236.0
const POINTS_X := 410.0
## The caption starts this far right of its number.
const CAPTION_DX := 96.0
const POINTS_Y := [168.0, 238.0]
const ORDER_Y := 346.0

## The demo round, in seconds: the wrong press, the right press, the
## marks cleared, and the loop over again. A button stays down PRESS_HOLD.
const WRONG_AT := 0.6
const RIGHT_AT := 1.5
const CLEAR_AT := 3.0
const LOOP := 3.4
const PRESS_HOLD := 0.25
## The "−5" / "+10" rises this far over this long.
const POP_SECONDS := 0.8
const POP_RISE := 22.0

## The demo cards, [rank, suit] per lane: the king is biggest, the seven
## is pressed by mistake first.
const CARDS := [[7, CekihRules.Suit.HEARTS], [13, CekihRules.Suit.SPADES], [4, CekihRules.Suit.DIAMONDS]]
const WRONG_LANE := 0

var config: CekihConfig
## Stays until Back, with no time limit (dev screenshots).
var hold := false

var _t := 0.0
var _done := false
var _stage: Control
var _card: _Card
var _cards: Array[CekihCardView] = []
var _pad: CekihController
## What the demo shows now: 0 nothing, 1 the cross, 2 the circle too.
var _shown := 0


func _init(p_config: CekihConfig) -> void:
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	accessibility_name = tr("CEKIH_HOW")
	_stage = PlayUi.make_stage(self)
	_card = _Card.new(self)
	_card.position = CARD.position
	_card.size = CARD.size
	_stage.add_child(_card)
	_build_demo()
	var pops := _Pops.new(self)
	pops.size = CARD.size
	_card.add_child(pops)
	if not JJUi.reduce_motion():
		_card.modulate.a = 0.0
		_card.scale = Vector2(0.4, 0.4)
		_card.pivot_offset = CARD.size * 0.5
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(_card, "scale", Vector2.ONE, CARD_IN_SECONDS).set_delay(CARD_IN_DELAY)
		t.tween_property(_card, "modulate:a", 1.0, 0.2).set_delay(CARD_IN_DELAY)
	_update_demo()


func _ready() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		grab_focus()


func _process(delta: float) -> void:
	_t += delta
	_update_demo()
	queue_redraw()
	_card.queue_redraw()
	if not hold and not _done and _t >= config.tutorial_seconds:
		_done = true
		finished.emit()


## The Back key: back to the picker. Returns true (the press is used up).
func handle_back() -> bool:
	if not _done:
		_done = true
		back.emit()
	return true


func _gui_input(event: InputEvent) -> void:
	# Swallow taps so they do not reach the picker underneath.
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		accept_event()


## Where card [param lane] sits inside the white card.
static func card_pos(lane: int) -> Vector2:
	var w := CekihCardView.SIZE.x * CARD_SCALE
	var row := w * CekihRules.LANES + CARD_STEP * (CekihRules.LANES - 1)
	return Vector2(PAD_X + (DEMO_W - row) * 0.5 + lane * (w + CARD_STEP), CARDS_TOP)


func _build_demo() -> void:
	for lane in CekihRules.LANES:
		# Scaled through a holder: show_card puts the card's own scale.x back to 1.
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.scale = Vector2(CARD_SCALE, CARD_SCALE)
		holder.position = card_pos(lane)
		_card.add_child(holder)
		var view := CekihCardView.new()
		view.show_card(CekihRules.Card.new(CARDS[lane][0], CARDS[lane][1]))
		holder.add_child(view)
		_cards.append(view)
	_pad = CekihController.new()
	_pad.scale = Vector2(PAD_SCALE, PAD_SCALE)
	_pad.position = Vector2(PAD_X + (DEMO_W - CekihController.SIZE.x * PAD_SCALE) * 0.5, PAD_TOP)
	_card.add_child(_pad)


## Where the demo is in its loop (seconds). With reduced motion it stays
## on the end: the cross and the circle both up.
func _phase() -> float:
	if JJUi.reduce_motion():
		return RIGHT_AT + POP_SECONDS + 0.1
	return fposmod(_t, LOOP)


## The lane of the biggest card (the right press).
func right_lane() -> int:
	var cards: Array[CekihRules.Card] = []
	for v in _cards:
		cards.append(v.card)
	return CekihRules.answer_of(cards)


## Presses, marks and clears the demo cards for the time now.
func _update_demo() -> void:
	var ph := _phase()
	var right := right_lane()
	var still := JJUi.reduce_motion()
	_pad.set_down(WRONG_LANE, not still and ph >= WRONG_AT and ph < WRONG_AT + PRESS_HOLD)
	_pad.set_down(right, not still and ph >= RIGHT_AT and ph < RIGHT_AT + PRESS_HOLD)
	var shown := 0
	if ph >= RIGHT_AT and ph < CLEAR_AT:
		shown = 2
	elif ph >= WRONG_AT and ph < CLEAR_AT:
		shown = 1
	if shown != _shown:
		_shown = shown
		for i in _cards.size():
			var v := _cards[i]
			v.show_card(v.card)
			if shown >= 1 and i == WRONG_LANE:
				v.mark_wrong("P1", CekihLook.SLOT_COLORS[0])
			if shown == 2:
				if i == right:
					v.mark_right("P1", CekihLook.SLOT_COLORS[0])
				else:
					v.set_dimmed(true)
	# The wrong card shakes for a moment.
	var shaking := not still and ph >= WRONG_AT and ph < WRONG_AT + 0.35
	var holder := _cards[WRONG_LANE].get_parent() as Control
	holder.position.x = card_pos(WRONG_LANE).x + (sin(_t * 70.0) * 4.0 if shaking else 0.0)


func _draw() -> void:
	var r := get_rect()
	draw_rect(Rect2(Vector2.ZERO, r.size), BG_A)
	var mid := _stage.position + Vector2(640, 720 * 0.42)
	var reach := r.size.length()
	for i in 24:
		var a := deg_to_rad(i * 15.0 + 7.5) - PI * 0.5
		var b := a + deg_to_rad(7.5)
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2(cos(a), sin(a)) * reach, mid + Vector2(cos(b), sin(b)) * reach]), BG_B)
	# "CARA MAIN" slams in, in four steps.
	var k := floorf(minf(1.0, _t / SLAM_SECONDS) * 4.0) / 4.0
	if k <= 0.0:
		return
	var font := CekihLook.bungee()
	var text := tr("CEKIH_HOW")
	var fs := 60
	var w := CekihLook.text_width(font, text, fs)
	var s := lerpf(3.0, 1.0, k)
	draw_set_transform(_stage.position + Vector2(640, TITLE_TOP + fs * 0.5), deg_to_rad(-8.0 * (1.0 - k)), Vector2(s, s))
	var top_left := Vector2(-w * 0.5, -fs * 0.5)
	CekihLook.outlined_text(self, font, top_left + Vector2(6, 6), text, fs, Color(CekihLook.INK, k), 0)
	CekihLook.outlined_text(self, font, top_left, text, fs, Color(CekihLook.YELLOW, k), 10)
	draw_set_transform(Vector2.ZERO)


## The white card: the rule, the points, the card order, the time bar.
class _Card extends Control:
	var view: CekihTutorial

	func _init(v: CekihTutorial) -> void:
		view = v
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(CekihLook.box(PlayUi.PURPLE_DEEP, 32), Rect2(Vector2(0, 12), size).grow(6))
		draw_style_box(CekihLook.box(PlayUi.PURPLE_DEEP, 32), r.grow(6))
		draw_style_box(CekihLook.box(PlayUi.CARD, 26), r)
		var cfg := view.config
		var bold := CekihLook.nunito(900)
		draw_string(bold, Vector2(0, 58), view.tr("CEKIH_RULE"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, RULE)
		# The points: a big coloured number, then what it is for.
		var big := CekihLook.bungee()
		var rows := [["+%d" % cfg.points_correct, view.tr("CEKIH_HOW_RIGHT"), GOOD],
				["−%d" % absi(cfg.points_wrong), view.tr("CEKIH_HOW_WRONG"), BAD]]
		for i in rows.size():
			var y: float = POINTS_Y[i]
			draw_string(big, Vector2(POINTS_X, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 40, rows[i][2])
			draw_string(bold, Vector2(POINTS_X + CAPTION_DX, y - 6), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT,
					size.x - POINTS_X - CAPTION_DX - PAD_X, 24, PlayUi.PURPLE_DEEP)
		draw_string(CekihLook.nunito(800), Vector2(0, ORDER_Y), view.tr("CEKIH_HOW_ORDER"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, MUTED)
		var k := 1.0 if view.hold else clampf(view._t / cfg.tutorial_seconds, 0.0, 1.0)
		var bar := Rect2(PAD_X, size.y - 24, size.x - PAD_X * 2.0, 10)
		draw_style_box(CekihLook.box(BAR_BG, 5), bar)
		if k > 0.0:
			draw_style_box(CekihLook.box(BAR, 5), Rect2(bar.position, Vector2(maxf(10.0, bar.size.x * k), bar.size.y)))


## The "−5" and "+10" rising off the pressed cards, over the cards.
class _Pops extends Control:
	var view: CekihTutorial

	func _init(v: CekihTutorial) -> void:
		view = v
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var font := CekihLook.bungee()
		var fs := 30
		var cfg := view.config
		for wrong in [true, false]:
			var ph := view._phase() - (WRONG_AT if wrong else RIGHT_AT)
			if ph < 0.0 or ph > POP_SECONDS:
				continue
			var text := "−%d" % absi(cfg.points_wrong) if wrong else "+%d" % cfg.points_correct
			var lane := WRONG_LANE if wrong else view.right_lane()
			var at := CekihTutorial.card_pos(lane) + Vector2(CekihCardView.SIZE.x * CARD_SCALE * 0.5, 4.0 - POP_RISE * ph / POP_SECONDS)
			var w := CekihLook.text_width(font, text, fs)
			CekihLook.outlined_text(self, font, at - Vector2(w * 0.5, fs * 0.5), text, fs,
					CekihLook.LANE_COLORS[2] if not wrong else CekihLook.LOW_RED, 8)
