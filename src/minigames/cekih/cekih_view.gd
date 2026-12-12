## The CEKIH screen: press the dingdong button under the biggest of three
## cards, first right answer +10, wrong -5, 30 seconds. Follows the "CEKIH —
## Desain Gameplay" layout at 1280x720 (bomb timer top middle, the play area
## with three cards and their lane marks, score boards P1-P4 left and P5-P8
## right, the controller at the bottom) and "Spesifikasi Implementasi
## CEKIH" (2026-12-08) for the flow: 3-2-1, play, "RUN OUT!", results,
## then back to the game picker when the player taps the results.
##
## The round itself is decided by a [CekihServer]; this screen only sends
## the local player's presses (through a [CekihPressFilter], which drops
## buttons pressed together) and draws what the server announces.
##
## Input: tap the buttons (several fingers at once count as together), or
## keys 1/2/3, Left/Down/Right, A/S/D, or a pad's d-pad left/down/right and
## X/A/B. Back (or a pad's Start) pauses and asks before leaving.
##
## Example:
##   var server := CekihServer.for_match(cfg, bots, bot_setup, rng)
##   var view := CekihView.new(cfg, server)
##   view.left.connect(view.queue_free)
##   add_child(view)
##   view.begin()
class_name CekihView
extends Control

## Back to the minigame picker (the player tapped the results, or left).
signal left
## The round ended: final standings (Array of [CekihServer.Participant]).
signal finished(participants: Array)

const MINIGAME_ID := "cekih"
const LOCAL_SLOT := 1
const BOMB_POS := Vector2(562, 10)
const HINT_TOP := 182.0
const CARDS_TOP := 236.0
const CARD_GAP := 90.0
const MARK_SIZE := Vector2(40, 14)
const BOARD_TOP := 218.0
const BOARD_GAP := 18.0
const BOARD_SIDE := 16.0
const CONTROLLER_POS := Vector2(340, 560)
## How far new cards drop in from.
const DEAL_DROP := 40.0
## A tapped button stays down at least this long, so a quick tap shows.
const MIN_DOWN_SECONDS := 0.1

var config: CekihConfig
var server: CekihServer

var _filter: CekihPressFilter
var _stage: Control
var _bomb: CekihBombTimer
var _hint: Label
var _cards: Array[CekihCardView] = []
var _tilts: Array[float] = []
## Each card's running animation (deal, or straightening on a win).
var _card_tweens: Array[Tween] = [null, null, null]
var _marks: _LaneMarks
var _boards: Dictionary = {}
var _controller: CekihController
var _count: Label
var _results: CekihResultView
var _run_out: RunOutBanner
var _ready_go: ReadyGoSound
## The standings at the round's end, for the results after "RUN OUT!".
var _final: Array = []
## The play screen's layers (photo, stage, scanlines): hidden under the
## results, which cover them whole, so they are not drawn for nothing.
var _play_layers: Array[CanvasItem] = []
var _music: AudioStreamPlayer
var _result_music: AudioStreamPlayer
var _right_sfx: AudioStreamPlayer
var _wrong_sfx: AudioStreamPlayer
var _confirm: PlayConfirm
var _rng := RandomNumberGenerator.new()

var _paused := false
var _clock_ms := 0.0
var _question_id := 0
var _questions_seen := 0
## Server time left at the last tick, and our clock then (for smoothing).
var _tick_left_ms := 0.0
var _tick_at_ms := 0.0
## "GO!" comes off when this reaches 0 (ms; 0 = not up).
var _go_left_ms := 0.0
## When each lane's cross comes off (our clock, ms; 0 = none).
var _wrong_until: Array[float] = [0.0, 0.0, 0.0]
var _duck_until_ms := 0.0
## On the results: taps count once this reaches 0 (seconds; -1 = not
## on the results).
var _tap_lock_left := -1.0
## Our clock when each lane's button may come up again; -1 while held.
var _release_at: Array[float] = [0.0, 0.0, 0.0]
## Which lane each finger or key holds (to let it up on release).
var _held_by: Dictionary = {}
var _still := false


## [param p_server] runs the round; the local player is slot 1.
func _init(p_config: CekihConfig, p_server: CekihServer) -> void:
	config = p_config
	server = p_server
	_rng.randomize()
	_still = JJUi.reduce_motion()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_filter = CekihPressFilter.new(config.chord_window_ms)
	_filter.pressed.connect(_on_filtered_press)
	_build()
	server.countdown_started.connect(_on_countdown)
	server.round_started.connect(_on_round_started)
	server.question_dealt.connect(_on_question)
	server.result.connect(_on_result)
	server.ticked.connect(_on_tick)
	server.round_ended.connect(_on_round_ended)


## Starts the round at "READY".
func begin() -> void:
	_run_out.stop()
	_show_results(false)
	_paused = false
	server.start()


## The Back key: during the round, pause and ask first; on the results,
## leave. Returns true (the press is used up).
func handle_back() -> bool:
	if _tap_lock_left >= 0.0:
		# Back is deliberate: no lock.
		_tap_lock_left = 0.0
		_leave_results()
		return true
	if _run_out.is_counting():
		# "RUN OUT!" is up: the results come by themselves.
		return true
	if _confirm:
		_confirm.close()
		_confirm = null
		_set_paused(false)
		return true
	if server.phase == CekihServer.Phase.COUNTDOWN or server.phase == CekihServer.Phase.PLAY:
		_ask_quit()
	else:
		left.emit()
	return true


## Dev/screenshots: plays the round on its own up to [param what] and holds
## there: "play" (mid-round), "right" (a right answer circled), "wrong"
## (a card crossed), "runout" ("RUN OUT!" just up), "result" (the results,
## held). The participants' presses are made up from [param demo_seed].
func show_demo(what: String, demo_seed: int = 7) -> void:
	_rng.seed = demo_seed
	begin()
	var steps := int((config.countdown_from * config.count_step_seconds + config.round_seconds * 0.27) / 0.05)
	for i in steps:
		_demo_presses(0.5)
		_step(0.05)
	match what:
		"right":
			_demo_wait_for_open()
			server.press(LOCAL_SLOT, _question_id, _demo_answer(), 420.0)
			_step_ms(config.claim_window_ms + 20.0)
		"wrong":
			_demo_wait_for_open()
			var last: CekihServer.Participant = server.participants[server.participants.size() - 1]
			server.press(last.slot, _question_id, (_demo_answer() + 1) % CekihRules.LANES, 600.0)
			_step_ms(50.0)
		"runout", "result":
			while server.phase != CekihServer.Phase.DONE:
				_demo_presses(0.25)
				_step(0.05)
			var hold := 0.4 if what == "runout" else _run_out.config.hold_seconds + 0.05
			_step_ms(hold * 1000.0)
	_set_paused(true)
	if what == "result":
		_tap_lock_left = 0.0
		_results.show_tap_prompt(true)
	set_process_input(false)


func _process(delta: float) -> void:
	if _paused:
		return
	_step(delta)


func _notification(what: int) -> void:
	# Leaving the app mid-round pauses it, and asks on the way back.
	# Deferred: this notification walks the tree, which refuses add_child.
	if what == NOTIFICATION_APPLICATION_PAUSED and server and server.phase == CekihServer.Phase.PLAY:
		_ask_quit.call_deferred()


## One frame: the server first, then our clock-driven bits.
func _step(delta: float) -> void:
	_clock_ms += delta * 1000.0
	server.advance(delta)
	_filter.advance(_clock_ms)
	if _go_left_ms > 0.0:
		_go_left_ms -= delta * 1000.0
		if _go_left_ms <= 0.0:
			_go_left_ms = 0.0
			_count.visible = false
	if server.phase == CekihServer.Phase.PLAY:
		_bomb.seconds_left = maxf(0.0, _tick_left_ms - (_clock_ms - _tick_at_ms)) / 1000.0
	for lane in CekihRules.LANES:
		if _wrong_until[lane] > 0.0 and _clock_ms >= _wrong_until[lane]:
			_wrong_until[lane] = 0.0
			_cards[lane].clear_wrong()
		if _release_at[lane] > 0.0 and _clock_ms >= _release_at[lane]:
			_release_at[lane] = 0.0
			_controller.set_down(lane, false)
	if _duck_until_ms > 0.0 and _clock_ms >= _duck_until_ms:
		_duck_until_ms = 0.0
		_music.volume_db = config.music_volume_db
	_run_out.advance(delta)
	if _tap_lock_left > 0.0:
		_tap_lock_left = maxf(0.0, _tap_lock_left - delta)
		if _tap_lock_left == 0.0:
			_results.show_tap_prompt(true)


# --- Building ------------------------------------------------------------------


func _build() -> void:
	var photo := CekihBackdrop.new(config.play_backdrop, true, 0.0)
	add_child(photo)
	_stage = PlayUi.make_stage(self)

	_bomb = CekihBombTimer.new(config.round_seconds, config.low_time_seconds)
	_bomb.position = BOMB_POS
	_stage.add_child(_bomb)

	_hint = CekihLook.label("CEKIH_HINT", CekihLook.nunito(900), 22, CekihLook.WHITE)
	CekihLook.shadow(_hint, CekihLook.INK, Vector2(2, 2), 0)
	var spaced := CekihLook.nunito(900).duplicate() as FontVariation
	spaced.spacing_glyph = 1
	_hint.add_theme_font_override("font", spaced)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(0, HINT_TOP - 4)
	_hint.size = Vector2(1280, 30)
	_hint.visible = false
	_stage.add_child(_hint)

	var row_w := CekihCardView.SIZE.x * CekihRules.LANES + CARD_GAP * (CekihRules.LANES - 1)
	var left_x := (1280.0 - row_w) * 0.5
	_marks = _LaneMarks.new()
	_marks.position = Vector2(left_x, CARDS_TOP + CekihCardView.SIZE.y + 16)
	_marks.size = Vector2(row_w, 30)
	_stage.add_child(_marks)
	for lane in CekihRules.LANES:
		var card := CekihCardView.new()
		card.position = Vector2(left_x + lane * (CekihCardView.SIZE.x + CARD_GAP), CARDS_TOP)
		card.visible = false
		_stage.add_child(card)
		_cards.append(card)
		_tilts.append(0.0)

	_controller = CekihController.new()
	_controller.position = CONTROLLER_POS
	_stage.add_child(_controller)

	_count = CekihLook.label("", CekihLook.bungee(), 150, CekihLook.WHITE, 22)
	CekihLook.shadow(_count, CekihLook.PINK, Vector2(10, 10), 22)
	_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.position = Vector2(0, 200)
	_count.size = Vector2(1280, 320)
	_count.pivot_offset = _count.size * 0.5
	_count.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
	_count.visible = false
	_stage.add_child(_count)

	var scanlines := CekihBackdrop.new(null, false, 0.18)
	add_child(scanlines)
	_play_layers = [photo, _stage, scanlines]

	_run_out = RunOutBanner.new(config.run_out)
	_run_out.done.connect(_open_results)
	add_child(_run_out)

	_results = CekihResultView.new(config)
	_results.visible = false
	add_child(_results)

	_music = _player(config.music, GameSettings.MUSIC_BUS, config.music_volume_db)
	_result_music = _player(config.result_music, GameSettings.MUSIC_BUS, config.result_music_volume_db)
	_right_sfx = _player(config.correct_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_right_sfx.max_polyphony = 4
	_wrong_sfx = _player(config.wrong_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_ready_go = ReadyGoSound.new(config.ready_go)
	add_child(_ready_go)


func _player(stream: AudioStream, bus: StringName, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = volume_db
	add_child(p)
	return p


## The score boards, by slot: 1-4 down the left, 5-8 down the right.
## Empty slots get none.
func _build_boards(participants: Array) -> void:
	for b: Control in _boards.values():
		b.queue_free()
	_boards.clear()
	for p: CekihServer.Participant in participants:
		var board := CekihScoreBoard.new(p.slot, p.is_bot(), p.bot_number)
		var row := (p.slot - 1) % 4
		var x := BOARD_SIDE if p.slot <= 4 else 1280.0 - BOARD_SIDE - CekihScoreBoard.SIZE.x
		board.position = Vector2(x, BOARD_TOP + row * (CekihScoreBoard.SIZE.y + BOARD_GAP))
		board.set_score(p.score, true)
		_stage.add_child(board)
		_boards[p.slot] = board


# --- Server events ---------------------------------------------------------------


func _on_countdown(count_from: int, _step_ms: float) -> void:
	_build_boards(server.participants)
	_filter.lock()
	_question_id = 0
	_questions_seen = 0
	for card in _cards:
		card.visible = false
	_marks.dim(-1)
	_marks.visible = false
	_hint.visible = false
	_bomb.seconds_left = config.round_seconds
	_go_left_ms = 0.0
	if count_from > 0:
		_flash_count(ReadyGoConfig.READY_TEXT)
		_ready_go.play_ready()
	if config.music:
		_music.volume_db = config.music_volume_db
		_music.play()


func _on_round_started(participants: Array, _start_at_ms: float) -> void:
	_flash_count(ReadyGoConfig.GO_TEXT)
	_ready_go.play_go()
	_go_left_ms = _ready_go.config.go_seconds * 1000.0
	_build_boards(participants)
	_marks.visible = true
	if config.music and not _music.playing:
		_music.volume_db = config.music_volume_db
		_music.play()


func _on_question(question_id: int, cards: Array, _dealt_at_ms: float) -> void:
	_question_id = question_id
	_questions_seen += 1
	_hint.visible = _questions_seen == 1 or not config.hint_first_question_only
	_marks.dim(-1)
	var flipping := false
	for lane in CekihRules.LANES:
		_wrong_until[lane] = 0.0
		var card := _cards[lane]
		_stop_card_tween(lane)
		var had_face := card.visible and card.card != null
		_tilts[lane] = _rng.randf_range(-config.card_tilt_degrees, config.card_tilt_degrees)
		var rest_y := CARDS_TOP + _rng.randf_range(-config.card_jitter_px * 0.5, config.card_jitter_px)
		if had_face and not _still and config.flip_anim_seconds > 0.0 and card.is_inside_tree():
			# Turn over to the back and again to the new face, in place.
			var reveal := Callable()
			if lane == CekihRules.LANES - 1:
				reveal = _on_faces_up.bind(question_id)
			var t := card.flip_to(cards[lane], config.flip_anim_seconds, reveal)
			t.parallel().tween_property(card, "rotation", deg_to_rad(_tilts[lane]), config.flip_anim_seconds * 0.25)
			t.parallel().tween_property(card, "position:y", rest_y, config.flip_anim_seconds * 0.25)
			card.modulate.a = 1.0
			_card_tweens[lane] = t
			flipping = true
			continue
		card.show_card(cards[lane])
		card.visible = true
		card.rotation = deg_to_rad(_tilts[lane])
		if _still or config.deal_anim_seconds <= 0.0 or not card.is_inside_tree():
			card.position.y = rest_y
			card.modulate.a = 1.0
		else:
			card.position.y = rest_y - DEAL_DROP
			card.modulate.a = 0.0
			var t := card.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_property(card, "position:y", rest_y, config.deal_anim_seconds)
			t.tween_property(card, "modulate:a", 1.0, config.deal_anim_seconds * 0.6)
			_card_tweens[lane] = t
	if flipping:
		# No presses on the backs: reaction time counts from the new faces.
		_filter.lock()
	else:
		_filter.cards_shown(_clock_ms)


## The flip of question [param question_id] has its new faces up: presses
## are taken from now, unless the question is already won or gone.
func _on_faces_up(question_id: int) -> void:
	if question_id != _question_id or server.phase != CekihServer.Phase.PLAY:
		return
	for card in _cards:
		if card.state == CekihCardView.State.RIGHT:
			return
	_filter.cards_shown(_clock_ms)


## Ends [param lane]'s card animation where it is headed, so an old one
## never moves a newer card.
func _stop_card_tween(lane: int) -> void:
	var t := _card_tweens[lane]
	if t and t.is_valid():
		t.custom_step(INF)
		t.kill()
	_card_tweens[lane] = null


func _on_result(type: CekihServer.Mark, lane: int, slot: int, score: int, question_id: int) -> void:
	if _boards.has(slot):
		_boards[slot].set_score(score)
		if type == CekihServer.Mark.CORRECT:
			_update_meters()
	if question_id != _question_id:
		return
	var p := server.participant(slot)
	var who := p.label if p else "P%d" % slot
	var color := CekihLook.player_colors(slot, p != null and p.is_bot())[0]
	if type == CekihServer.Mark.CORRECT:
		_filter.lock()
		var card := _cards[lane]
		card.mark_right(who, color)
		_wrong_until[lane] = 0.0
		_stop_card_tween(lane)
		if _still or not card.is_inside_tree():
			card.rotation = 0.0
		else:
			_card_tweens[lane] = card.create_tween()
			_card_tweens[lane].tween_property(card, "rotation", 0.0, 0.1)
		for other in CekihRules.LANES:
			_cards[other].set_dimmed(other != lane)
		_marks.dim(lane)
		_play_sfx(_right_sfx, true)
	else:
		_cards[lane].mark_wrong(who, color)
		_wrong_until[lane] = _clock_ms + config.wrong_mark_seconds * 1000.0
		_play_sfx(_wrong_sfx, false)


## Each board's meter: the player's right guesses out of the round's card
## limit (or, with no limit, out of the cards won so far).
func _update_meters() -> void:
	var out_of := config.card_limit if config.card_limit > 0 else server.cards_won()
	for slot: int in _boards:
		var p := server.participant(slot)
		_boards[slot].set_share(p.correct if p else 0, out_of)


func _on_tick(time_left_ms: float) -> void:
	_tick_left_ms = time_left_ms
	_tick_at_ms = _clock_ms
	_bomb.seconds_left = time_left_ms / 1000.0


func _on_round_ended(participants: Array) -> void:
	_filter.lock()
	_music.stop()
	_bomb.seconds_left = 0.0
	for lane in CekihRules.LANES:
		_controller.set_down(lane, false)
	_held_by.clear()
	_final = participants
	_run_out.show_banner()
	finished.emit(participants)


## After "RUN OUT!": the results, with their music.
func _open_results() -> void:
	_results.show_standings(_final)
	_show_results(true)
	_tap_lock_left = config.result_tap_lock_seconds
	_results.show_tap_prompt(_tap_lock_left <= 0.0)
	if config.result_music:
		_result_music.volume_db = config.result_music_volume_db
		_result_music.play()


## Off the results to the game picker (once; taps count only after
## [member CekihConfig.result_tap_lock_seconds]).
func _leave_results() -> void:
	if _tap_lock_left != 0.0:
		return
	_tap_lock_left = -1.0
	_result_music.stop()
	left.emit()


## A tap, click, key or pad button going down on the results.
func _results_input(event: InputEvent) -> void:
	var down := false
	if event is InputEventScreenTouch:
		down = event.pressed
	elif event is InputEventMouseButton:
		down = event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventKey:
		down = event.pressed and not event.echo
	elif event is InputEventJoypadButton:
		down = event.pressed
	if down:
		get_viewport().set_input_as_handled()
		_leave_results()


## Plays a sound effect and dips the music under it. [param overlap] lets
## several play at once; otherwise a new one cuts the last one off.
func _play_sfx(p: AudioStreamPlayer, overlap: bool) -> void:
	if p.stream == null:
		return
	if not overlap:
		p.stop()
	p.play()
	if _music.playing:
		_music.volume_db = config.music_volume_db + config.music_duck_db
		_duck_until_ms = maxf(_duck_until_ms, _clock_ms + p.stream.get_length() * 1000.0)


# --- Input -----------------------------------------------------------------------


func _input(event: InputEvent) -> void:
	if _paused or _confirm or not visible:
		return
	if _tap_lock_left >= 0.0:
		_results_input(event)
		return
	if event is InputEventScreenTouch:
		_touch(event.index, event.position, event.pressed)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_touch(-1, event.position, event.pressed)
	elif event is InputEventKey and not event.echo:
		var lane := _key_lane(event.physical_keycode)
		if lane >= 0:
			_lane_input("k%d" % event.physical_keycode, lane, event.pressed)
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_START and event.pressed:
			get_viewport().set_input_as_handled()
			handle_back()
			return
		var lane := _pad_lane(event.button_index)
		if lane >= 0:
			_lane_input("j%d" % event.button_index, lane, event.pressed)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var key := "t%d" % index
	if pressed:
		var local := _controller.get_global_transform_with_canvas().affine_inverse() * pos
		var lane := _controller.lane_at(local)
		if lane >= 0:
			_lane_input(key, lane, true)
	elif _held_by.has(key):
		_lane_input(key, _held_by[key], false)


## A button (touch, key or pad) went down or up.
func _lane_input(key: String, lane: int, down: bool) -> void:
	get_viewport().set_input_as_handled()
	if down:
		if _held_by.has(key):
			return
		_held_by[key] = lane
		_controller.set_down(lane, true)
		_release_at[lane] = -1.0
		if server.phase == CekihServer.Phase.PLAY:
			_filter.button_down(lane, _clock_ms)
	else:
		_held_by.erase(key)
		if not _held_by.values().has(lane):
			_release_at[lane] = _clock_ms + MIN_DOWN_SECONDS * 1000.0


func _on_filtered_press(lane: int, reaction_ms: float) -> void:
	server.press(LOCAL_SLOT, _question_id, lane, reaction_ms)


static func _key_lane(code: Key) -> int:
	match code:
		KEY_1, KEY_KP_1, KEY_LEFT, KEY_A:
			return 0
		KEY_2, KEY_KP_2, KEY_DOWN, KEY_S:
			return 1
		KEY_3, KEY_KP_3, KEY_RIGHT, KEY_D:
			return 2
	return -1


static func _pad_lane(button: JoyButton) -> int:
	match button:
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_X:
			return 0
		JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A:
			return 1
		JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_B:
			return 2
	return -1


# --- Countdown, pause --------------------------------------------------------------


## The results over the play screen ([param on]), or the play screen alone.
func _show_results(on: bool) -> void:
	_results.visible = on
	for layer in _play_layers:
		layer.visible = not on


func _flash_count(text: String) -> void:
	_count.visible = true
	_count.text = text
	if not _still:
		JJUi.pop(_count, 0.4, 0.25)


func _set_paused(on: bool) -> void:
	_paused = on
	_music.stream_paused = on
	_result_music.stream_paused = on
	_run_out.set_paused(on)
	_ready_go.set_paused(on)


func _ask_quit() -> void:
	if _confirm:
		return
	_set_paused(true)
	_confirm = PlayConfirm.new(PlayConfirm.Look.NORMAL, PlayIcon.Kind.LOGOUT,
			"UI_ROUND_QUIT_TITLE", "UI_ROUND_QUIT_BODY", "UI_ROUND_QUIT_GO")
	_confirm.confirmed.connect(func() -> void:
		_confirm.close()
		_confirm = null
		_music.stop()
		_run_out.stop()
		_ready_go.stop()
		left.emit())
	_confirm.cancelled.connect(func() -> void:
		_confirm = null
		_set_paused(false))
	add_child(_confirm)


# --- Demo ------------------------------------------------------------------------------


func _step_ms(ms: float) -> void:
	var left_ms := ms
	while left_ms > 0.0:
		var d := minf(left_ms, 50.0)
		_step(d / 1000.0)
		left_ms -= d


## Waits until a question is open and not yet won.
func _demo_wait_for_open() -> void:
	var guard := 200
	while guard > 0 and (_cards[0].state == CekihCardView.State.RIGHT or _cards[1].state == CekihCardView.State.RIGHT
			or _cards[2].state == CekihCardView.State.RIGHT):
		_step(0.05)
		guard -= 1
	_step(0.05)


## The open question's answer, read off the cards on screen.
func _demo_answer() -> int:
	var ranks: Array[CekihRules.Card] = []
	for card in _cards:
		ranks.append(card.card)
	return CekihRules.answer_of(ranks)


## People other than the local player press now and then: mostly right.
func _demo_presses(chance_per_second: float) -> void:
	if server.phase != CekihServer.Phase.PLAY:
		return
	for p: CekihServer.Participant in server.participants:
		if p.is_bot() or _rng.randf() > chance_per_second * 0.05:
			continue
		var lane := _demo_answer() if _rng.randf() < 0.75 else _rng.randi_range(0, CekihRules.LANES - 1)
		server.press(p.slot, _question_id, lane, _rng.randf_range(350.0, 900.0))


## The small coloured lane marks under the cards; dimmed but for the right one.
class _LaneMarks:
	extends Control

	var _bright := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Dims every mark but [param lane] (-1: none dimmed).
	func dim(lane: int) -> void:
		_bright = lane
		queue_redraw()

	func _draw() -> void:
		var step := CekihCardView.SIZE.x + CekihView.CARD_GAP
		for lane in CekihRules.LANES:
			var c := Vector2(CekihCardView.SIZE.x * 0.5 + lane * step, CekihView.MARK_SIZE.y * 0.5)
			var r := Rect2(c - CekihView.MARK_SIZE * 0.5, CekihView.MARK_SIZE)
			var a := 0.5 if _bright >= 0 and lane != _bright else 1.0
			draw_style_box(CekihLook.box(Color(CekihLook.INK, a), 14), Rect2(r.position + Vector2(-4, 0), r.size + Vector2(8, 12)))
			draw_style_box(CekihLook.box(Color(CekihLook.INK, a), 14), r.grow(4))
			draw_style_box(CekihLook.box(Color(CekihLook.LANE_COLORS[lane], a), 10), r)
