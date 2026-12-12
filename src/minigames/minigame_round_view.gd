## The round screen a minigame opens to. Until each minigame is built it
## runs a stand-in ([TapRound]): an intro card (the minigame's tile, how to
## play, who you face), a countdown ("READY?" or 3-2-1, then "GO!"), ten
## seconds of tapping as fast as you can (in Lawan Bot a lane race against
## the bot), "RUN OUT!", then the result with "Main lagi" and "Pilih minigame".
## After the title intro and Get Ready the menu calls [method begin_now],
## which skips the intro card.
##
## Back during the countdown or play pauses and asks before leaving.
## Lives inside the menu screen, over the minigame picker.
##
## Example:
##   var r := MinigameRoundView.new(catalog, round_config, "balap_karung",
##           tr("UI_MENU_SOLO"), "Dimas", null, bots)
##   r.left.connect(r.queue_free)
##   r.begin_now()      # straight to "READY?", no intro card
##   add_child(r)
class_name MinigameRoundView
extends Control

## Back to the minigame picker.
signal left
## A round ended (counts in [param result]); for scores, later.
signal finished(minigame_id: String, result: TapRound)

const CARD_TOP := 116.0
const CARD_SIZE := Vector2(1200, 568)
const TAP_SIDE := 190.0
const LANE_HEIGHT := 64.0
const NAME_WIDTH := 150.0

var minigame_id: String
var tap_round: TapRound

var _catalog: MinigameCatalog
var _config: MinigameRoundConfig
var _bot: BotMatchSetup
var _player_name: String
var _intro: VBoxContainer
var _play: Control
var _result: VBoxContainer
var _timer_bar: _Bar
var _timer_label: Label
var _lanes: Array[_Lane] = []
var _tap: Button
var _count_label: Label
var _count_veil: ColorRect
var _shown_count := -1
var _go_left := 0.0
var _result_title: Label
var _result_score: Label
var _result_detail: Label
var _again: Button
var _start: Button
var _paused := false
var _confirm: PlayConfirm
var _run_out: RunOutBanner


## [param bot] is the Lawan Bot choice, or null for Main Sendiri.
## [param chip_text] is the mode pill ("Main Sendiri", "Lawan Bot · Sedang").
func _init(p_catalog: MinigameCatalog, p_config: MinigameRoundConfig, p_minigame_id: String,
		chip_text: String, player_name: String, p_bot: BotMatchSetup, bots: BotConfig) -> void:
	_catalog = p_catalog
	_config = p_config
	minigame_id = p_minigame_id
	_bot = p_bot
	_player_name = player_name
	tap_round = TapRound.new(_config, _config.bot_rate(bots, _bot.difficulty) if _bot else 0.0)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var stage := PlayUi.make_stage(self)
	var header := MenuHeader.new(_catalog.name_of(minigame_id), chip_text)
	header.position = Vector2(40, 26)
	header.size = Vector2(CARD_SIZE.x, PlayUi.TAP)
	header.back_pressed.connect(handle_back)
	stage.add_child(header)

	var card := PlayUi.card()
	card.position = Vector2(40, CARD_TOP)
	card.size = CARD_SIZE
	stage.add_child(card)
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	_intro = _build_intro()
	body.add_child(_intro)
	_play = _build_play()
	body.add_child(_play)
	_result = _build_result()
	body.add_child(_result)
	_run_out = RunOutBanner.new(_config.run_out)
	_run_out.done.connect(_show_result)
	add_child(_run_out)
	_show(_intro)


func _ready() -> void:
	if tap_round.phase == TapRound.Phase.READY and get_viewport().gui_get_focus_owner() != null:
		_start.grab_focus()


## Skips the intro card: the countdown starts now. Call before or after
## adding the view.
func begin_now() -> void:
	_begin()


## The Back key: leave from the intro or the result; during the countdown
## or play, pause and ask first. Returns true (the press is used up).
func handle_back() -> bool:
	if _confirm:
		# The phone's Back key reaches here, not the dialog: it means "stay".
		_confirm.close()
		_confirm = null
		_paused = false
		return true
	if _run_out.is_counting():
		# "RUN OUT!" is up: the result comes by itself.
		return true
	if tap_round.phase == TapRound.Phase.COUNTDOWN or tap_round.phase == TapRound.Phase.PLAY:
		_ask_quit()
	else:
		left.emit()
	return true


## Dev/screenshots: jumps to "play" (mid-race), "runout" ("RUN OUT!" up,
## held) or "result".
func show_demo(what: String) -> void:
	tap_round.start()
	tap_round.phase = TapRound.Phase.PLAY
	tap_round.time_left = _config.play_seconds * 0.55
	tap_round.player_taps = 31
	tap_round.bot_taps = 27 if tap_round.has_bot else 0
	_show(_play)
	_count_veil.visible = false
	if what == "result" or what == "runout":
		tap_round.time_left = 0.0
		tap_round.player_taps = 58
		tap_round.bot_taps = 51 if tap_round.has_bot else 0
		tap_round.phase = TapRound.Phase.DONE
		if what == "result":
			_show_result()
		else:
			_sync_play()
			_tap.disabled = true
			_run_out.show_banner()
			_paused = true
	else:
		_sync_play()
		_paused = true


func _process(delta: float) -> void:
	if _paused:
		return
	_run_out.advance(delta)
	if tap_round.phase == TapRound.Phase.READY or tap_round.phase == TapRound.Phase.DONE:
		return
	var was := tap_round.phase
	tap_round.advance(delta)
	match tap_round.phase:
		TapRound.Phase.COUNTDOWN:
			var n := tap_round.countdown_number()
			if n != _shown_count:
				var first := _shown_count < 0
				_shown_count = n
				if _config.count_style == MinigameRoundConfig.CountStyle.NUMBERS:
					_flash_count(str(n))
				elif first:
					_flash_count(tr("UI_ROUND_READY"))
		TapRound.Phase.PLAY:
			if was == TapRound.Phase.COUNTDOWN:
				_flash_count(tr("UI_ROUND_GO"))
				_go_left = _config.go_seconds
				_tap.disabled = false
				_tap.grab_focus()
			if _go_left > 0.0:
				_go_left -= delta
				if _go_left <= 0.0:
					_count_veil.visible = false
			_sync_play()
		TapRound.Phase.DONE:
			_sync_play()
			_tap.disabled = true
			finished.emit(minigame_id, tap_round)
			_run_out.show_banner()


func _notification(what: int) -> void:
	# Leaving the app mid-round pauses it, and asks on the way back.
	# Deferred: this notification walks the tree, which refuses add_child.
	if what == NOTIFICATION_APPLICATION_PAUSED and tap_round and tap_round.phase == TapRound.Phase.PLAY:
		_ask_quit.call_deferred()


# --- Intro ---------------------------------------------------------------------


func _build_intro() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	var i := _catalog.ids.find(minigame_id)
	var tile := MinigameSelectView.Tile.new(minigame_id, _catalog.color_of(maxi(i, 0)), _catalog.shape_of(maxi(i, 0)), _catalog.art_of(maxi(i, 0)))
	tile.name_of = _catalog.name_of
	tile.custom_minimum_size = Vector2(560, 116)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.focus_mode = Control.FOCUS_NONE
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tile)
	var how := PlayUi.label(tr("UI_ROUND_HOW").format({"s": int(_config.play_seconds)}), 20, PlayUi.INK, 700, false, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	how.custom_minimum_size.x = 700
	how.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(how)
	var soon := PlayUi.label("UI_ROUND_SOON", PlayUi.FONT_SMALL, PlayUi.MUTED, 600)
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(soon)
	if _bot:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		var face := PlayAvatar.new(_bot.bot_name, PlayUi.AVATAR_COLORS[1 % PlayUi.AVATAR_COLORS.size()])
		face.custom_minimum_size = Vector2(40, 40)
		row.add_child(face)
		var vs := PlayUi.label(tr("UI_ROUND_VS").format({"name": _bot.bot_name,
				"level": tr(BotConfig.difficulty_key(_bot.difficulty))}), PlayUi.FONT_BODY, PlayUi.INK, 800, false)
		vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(vs)
		col.add_child(row)
	_start = PlayUi.button("UI_ROUND_START", PlayUi.Kind.PRIMARY, 64)
	_start.custom_minimum_size.x = 300
	_start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiSfxPlayer.mark(_start, UiSfxPlayer.Kind.SELECT)
	_start.pressed.connect(_begin)
	col.add_child(_start)
	return col


func _begin() -> void:
	_run_out.stop()
	tap_round.start()
	_shown_count = -1
	_paused = false
	_tap.disabled = true
	_sync_play()
	_show(_play)


# --- Play ----------------------------------------------------------------------


func _build_play() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	var clock := PlayUi.label("UI_ROUND_TIME_LEFT", PlayUi.FONT_SMALL, PlayUi.MUTED, 700)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(clock)
	_timer_bar = _Bar.new()
	_timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_bar.custom_minimum_size.y = 20
	_timer_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_timer_bar)
	_timer_label = PlayUi.heading("10", 34, PlayUi.ORANGE_DARK)
	_timer_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_timer_label.custom_minimum_size.x = 64
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_timer_label)
	col.add_child(top)

	_lanes.clear()
	_lanes.append(_Lane.new(_player_name, PlayUi.ORANGE, tr("UI_ROUND_YOU")))
	if _bot:
		_lanes.append(_Lane.new(_bot.bot_name, PlayUi.AVATAR_COLORS[1 % PlayUi.AVATAR_COLORS.size()], ""))
	for lane in _lanes:
		lane.custom_minimum_size.y = LANE_HEIGHT
		col.add_child(lane)

	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(push)
	_tap = Button.new()
	_tap.text = "UI_ROUND_TAP"
	_tap.custom_minimum_size = Vector2(TAP_SIDE, TAP_SIDE)
	_tap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Counts on the finger going down, not up: fast tapping feels right.
	_tap.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_tap.focus_mode = Control.FOCUS_ALL
	_tap.add_theme_font_override("font", PlayUi.display_font(800))
	_tap.add_theme_font_size_override("font_size", 40)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_tap.add_theme_color_override(s, PlayUi.WHITE)
	_tap.add_theme_color_override("font_disabled_color", PlayUi.DISABLED_TEXT)
	var up := PlayUi.box(PlayUi.ORANGE, PlayUi.PURPLE_DEEP, 5, 999, Vector2(0, 10))
	var down := PlayUi.box(PlayUi.ORANGE_DARK, PlayUi.PURPLE_DEEP, 5, 999, Vector2(0, 3))
	var off := PlayUi.box(PlayUi.DISABLED_BG, PlayUi.LINE, 5, 999)
	_tap.add_theme_stylebox_override("normal", up)
	_tap.add_theme_stylebox_override("hover", up)
	_tap.add_theme_stylebox_override("focus", PlayUi.focus_ring(999))
	_tap.add_theme_stylebox_override("pressed", down)
	_tap.add_theme_stylebox_override("hover_pressed", down)
	_tap.add_theme_stylebox_override("disabled", off)
	_tap.pressed.connect(_on_tap)
	_tap.resized.connect(func() -> void: _tap.offset_transform_pivot = _tap.size * 0.5)
	col.add_child(_tap)

	# The countdown, big, over a light veil.
	_count_veil = ColorRect.new()
	_count_veil.color = Color(PlayUi.CARD, 0.72)
	_count_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_count_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_count_veil)
	_count_label = PlayUi.heading("3", 150, PlayUi.ORANGE)
	_count_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_count_label.add_theme_color_override("font_outline_color", PlayUi.PURPLE_DEEP)
	_count_label.add_theme_constant_override("outline_size", 18)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_count_label.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
	_count_label.resized.connect(func() -> void: _count_label.offset_transform_pivot = _count_label.size * 0.5)
	_count_veil.add_child(_count_label)
	return root


func _on_tap() -> void:
	if not tap_round.tap():
		return
	_sync_play()
	_tap.offset_transform_enabled = true
	_tap.offset_transform_scale = Vector2(0.93, 0.93)
	var t := _tap.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_tap, "offset_transform_scale", Vector2.ONE, 0.12)


func _flash_count(text: String) -> void:
	_count_veil.visible = true
	_count_label.text = text
	JJUi.pop(_count_label, 0.4, 0.25)


func _sync_play() -> void:
	_timer_bar.ratio = tap_round.time_left / maxf(0.01, _config.play_seconds)
	_timer_label.text = str(ceili(tap_round.time_left))
	_lanes[0].set_progress(tap_round.lane_progress(tap_round.player_taps), tap_round.player_taps)
	if _lanes.size() > 1:
		_lanes[1].set_progress(tap_round.lane_progress(tap_round.bot_taps), tap_round.bot_taps)


func _ask_quit() -> void:
	if _confirm:
		return
	_paused = true
	_confirm = PlayConfirm.new(PlayConfirm.Look.NORMAL, PlayIcon.Kind.LOGOUT,
			"UI_ROUND_QUIT_TITLE", "UI_ROUND_QUIT_BODY", "UI_ROUND_QUIT_GO")
	_confirm.confirmed.connect(func() -> void:
		_confirm.close()
		_confirm = null
		left.emit())
	_confirm.cancelled.connect(func() -> void:
		_confirm = null
		_paused = false)
	add_child(_confirm)


# --- Result --------------------------------------------------------------------


func _build_result() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_result_title = PlayUi.heading("", 56, PlayUi.ORANGE)
	_result_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_result_title.add_theme_color_override("font_outline_color", PlayUi.WHITE)
	_result_title.add_theme_constant_override("outline_size", 12)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.accessibility_live = AccessibilityServer.LIVE_POLITE
	col.add_child(_result_title)
	_result_score = PlayUi.heading("", 40, PlayUi.INK)
	_result_score.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_result_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_result_score)
	_result_detail = PlayUi.label("", PlayUi.FONT_BODY, PlayUi.MUTED, 700, false)
	_result_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_result_detail)
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_again = PlayUi.button("UI_ROUND_AGAIN", PlayUi.Kind.OUTLINE, 60)
	_again.custom_minimum_size.x = 240
	_again.pressed.connect(_begin)
	row.add_child(_again)
	var pick := PlayUi.button("UI_BOT_PICK", PlayUi.Kind.PRIMARY, 60)
	pick.custom_minimum_size.x = 280
	UiSfxPlayer.mark(pick, UiSfxPlayer.Kind.SELECT)
	pick.pressed.connect(func() -> void: left.emit())
	row.add_child(pick)
	col.add_child(row)
	return col


func _show_result() -> void:
	match tap_round.outcome():
		TapRound.Outcome.WIN:
			_result_title.text = tr("UI_ROUND_WIN")
		TapRound.Outcome.LOSE:
			_result_title.text = tr("UI_ROUND_LOSE").format({"name": _bot.bot_name})
		TapRound.Outcome.TIE:
			_result_title.text = tr("UI_ROUND_TIE")
		_:
			_result_title.text = tr("UI_ROUND_DONE")
	_result_score.text = tr("UI_ROUND_TAPS").format({"n": tap_round.player_taps})
	if tap_round.has_bot:
		_result_detail.text = "%s %d  ·  %s %d" % [tr("UI_ROUND_YOU"), tap_round.player_taps, _bot.bot_name, tap_round.bot_taps]
	else:
		_result_detail.text = tr("UI_ROUND_SOON")
	_show(_result)
	JJUi.pop(_result_title, 0.6, 0.3)
	_again.grab_focus()


func _show(panel: Control) -> void:
	_intro.visible = panel == _intro
	_play.visible = panel == _play
	_result.visible = panel == _result


## A rounded bar that empties from the right (time left).
class _Bar:
	extends Control

	var ratio: float = 1.0:
		set(value):
			ratio = clampf(value, 0.0, 1.0)
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(PlayUi.box(PlayUi.TRACK, PlayUi.LINE, 2, 999), r)
		if ratio > 0.0:
			var fill := Rect2(r.position, Vector2(maxf(size.y, size.x * ratio), size.y))
			draw_style_box(PlayUi.box(PlayUi.ORANGE if ratio > 0.3 else PlayUi.RED, Color(0, 0, 0, 0), 0, 999), fill)


## One runner's lane: avatar and name, a striped track with a flag at the
## end, the runner's dot moving along it, and the tap count.
class _Lane:
	extends HBoxContainer

	var _track: _Track
	var _count: Label

	func _init(runner: String, color: Color, tag_text: String) -> void:
		add_theme_constant_override("separation", 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face := PlayAvatar.new(runner, color)
		face.custom_minimum_size = Vector2(48, 48)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(face)
		var names := VBoxContainer.new()
		names.custom_minimum_size.x = MinigameRoundView.NAME_WIDTH
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.add_theme_constant_override("separation", -2)
		var name_label := PlayUi.label(runner, PlayUi.FONT_BODY, PlayUi.INK, 800, false)
		PlayUi.fit_text(name_label, MinigameRoundView.NAME_WIDTH, 13)
		names.add_child(name_label)
		if not tag_text.is_empty():
			names.add_child(PlayUi.label(tag_text, 13, PlayUi.MUTED, 700, false))
		add_child(names)
		_track = _Track.new(color)
		_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(_track)
		_count = PlayUi.heading("0", 34, PlayUi.INK)
		_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_count.custom_minimum_size.x = 64
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_count)

	func set_progress(progress: float, taps: int) -> void:
		_track.progress = progress
		_count.text = str(taps)


class _Track:
	extends Control

	const DOT := 18.0

	var progress: float = 0.0:
		set(value):
			progress = value
			queue_redraw()

	var _color: Color

	func _init(color: Color) -> void:
		_color = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var h := 22.0
		var y := (size.y - h) * 0.5
		var track := Rect2(0, y, size.x, h)
		draw_style_box(PlayUi.box(PlayUi.TRACK, PlayUi.LINE, 2, 999), track)
		var run := DOT + (size.x - DOT * 2.0) * progress
		if progress > 0.0:
			draw_style_box(PlayUi.box(Color(_color, 0.35), Color(0, 0, 0, 0), 0, 999), Rect2(0, y, run + DOT, h))
		# The flag at the end.
		var fx := size.x - 10.0
		draw_line(Vector2(fx, y - 14), Vector2(fx, y + h + 6), PlayUi.PURPLE_DEEP, 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(fx, y - 14), Vector2(fx - 22, y - 7), Vector2(fx, y)]), PlayUi.RED)
		# The runner.
		var c := Vector2(run, size.y * 0.5)
		draw_circle(c, DOT, _color, true, -1.0, true)
		draw_circle(c, DOT, PlayUi.PURPLE_DEEP, false, 3.0, true)
