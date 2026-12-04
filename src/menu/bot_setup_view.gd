## "LAWAN BOT": pick your rival, then "Pilih minigame". From the clickable
## prototype's BotLevel screen: under a night sky over a planet
## ([BotSpaceBackdrop]), one column per difficulty, each with its robot
## ([BotRobot]), its name and a rating bar. The picked column grows and
## glows in its colour and its robot speaks up in a bubble; the others
## shrink back and dim. Picking one plays its robot's reaction and sound
## (the pro also shakes the screen). Choices, colours and sounds come from
## res://assets/data/bot_config.tres.
##
## Example:
##   var setup := BotSetupView.new(bots, BotMatchSetup.from_config(bots))
##   setup.pick_requested.connect(func(s: BotMatchSetup) -> void: open_vs(s))
##   add_child(setup)
class_name BotSetupView
extends Control

## "Pilih minigame" with this difficulty.
signal pick_requested(setup: BotMatchSetup)
signal back

## The prototype's column: size, top, and the step from one to the next.
const COLUMN_SIZE := Vector2(340, 424)
const COLUMN_TOP := 196.0
const COLUMN_STEP := 380.0
const COLUMN_RADIUS := 28
## Picked and not-picked column sizes, and how dim a not-picked one gets.
const PICKED_SCALE := 1.03
const IDLE_SCALE := 0.9
const IDLE_TINT := Color(0.72, 0.7, 0.76)
## The robot inside a column.
const ROBOT_RECT := Rect2(60, 8, 220, 250)
const NAME_TOP := 262.0
const NAME_SIZE := 46
const STATS_RECT := Rect2(50, 334, 240, 60)
const SUB_COLOR := Color("ede3ff")
const BAR_OFF := Color(1, 1, 1, 0.18)
## The screen shake when the pro is picked: offsets, each held this long.
const SHAKE: Array[Vector2] = [Vector2(-6, 3), Vector2(6, -3), Vector2(-4, 2), Vector2(4, -2), Vector2.ZERO]
const SHAKE_STEP := 0.09

var config: BotConfig
## The choices on screen; changed in place.
var setup: BotMatchSetup

var _stage: Control
var _columns: Array[_Column] = []
var _pick: Button
var _sound: AudioStreamPlayer


func _init(p_config: BotConfig, p_setup: BotMatchSetup) -> void:
	config = p_config
	setup = p_setup
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(BotSpaceBackdrop.new())
	_stage = PlayUi.make_stage(self)
	_stage.offset_transform_enabled = true

	var header := MenuHeader.new("UI_MENU_BOT", "")
	header.position = Vector2(48, 40)
	header.size = Vector2(1280 - 96, PlayUi.TAP)
	header.back_pressed.connect(func() -> void: back.emit())
	_stage.add_child(header)
	var sub := PlayUi.label("UI_BOT_SUB", 20, SUB_COLOR, 700)
	sub.position = Vector2(48 + PlayUi.TAP + 18, 104)
	_stage.add_child(sub)

	var n := config.difficulty_ids.size()
	var left := 640.0 - (COLUMN_STEP * (n - 1) + COLUMN_SIZE.x) * 0.5
	var group := ButtonGroup.new()
	for i in n:
		var col := _Column.new(config, i, group)
		col.position = Vector2(left + COLUMN_STEP * i, COLUMN_TOP)
		col.pressed.connect(_select.bind(i, true))
		_stage.add_child(col)
		_columns.append(col)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.position = Vector2(0, 640)
	actions.size = Vector2(1280 - 48, 60)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pick = PlayUi.button("UI_BOT_PICK", PlayUi.Kind.PRIMARY, 60)
	_pick.custom_minimum_size.x = 260
	_pick.add_theme_font_size_override("font_size", 26)
	# The VS screen's gong answers this tap.
	UiSfxPlayer.mark(_pick, UiSfxPlayer.Kind.NONE)
	_pick.pressed.connect(func() -> void: pick_requested.emit(setup))
	actions.add_child(_pick)
	_stage.add_child(actions)

	_sound = AudioStreamPlayer.new()
	_sound.bus = GameSettings.SFX_BUS
	add_child(_sound)

	_select(maxi(0, config.difficulty_ids.find(setup.difficulty)), false)


func _ready() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		_pick.grab_focus()


## The Back key: leave the page. Returns true (the press is used up).
func handle_back() -> bool:
	back.emit()
	return true


## "Lawan Bot · Medium": the picker's mode pill for these choices.
static func chip_text(s: BotMatchSetup) -> String:
	return "%s · %s" % [TranslationServer.translate("UI_MENU_BOT"), TranslationServer.translate(BotConfig.difficulty_key(s.difficulty))]


## The robot drawn for difficulty [param index]: easiest sleepy, hardest
## the boss, anything between eager.
static func robot_kind(index: int, count: int) -> BotRobot.Kind:
	if index <= 0:
		return BotRobot.Kind.SLEEPY
	if index >= count - 1:
		return BotRobot.Kind.BOSS
	return BotRobot.Kind.EAGER


## Picks difficulty [param index]; [param by_player] adds the robot's
## reaction, its sound and (the hardest) the shake.
func _select(index: int, by_player: bool) -> void:
	setup.difficulty = config.difficulty_ids[index]
	for i in _columns.size():
		_columns[i].set_picked(i == index, by_player)
	if not by_player:
		return
	_columns[index].robot.react()
	if index < config.pick_sounds.size() and config.pick_sounds[index]:
		_sound.stream = config.pick_sounds[index]
		_sound.volume_db = config.pick_volume_db
		_sound.play()
	if index == config.difficulty_ids.size() - 1 and index > 0:
		_shake()


func _shake() -> void:
	if JJUi.reduce_motion():
		return
	var t := create_tween()
	for off in SHAKE:
		t.tween_property(_stage, "offset_transform_position", off, SHAKE_STEP)


## One difficulty's column: robot, speech bubble, name and rating.
class _Column:
	extends Button

	var robot: BotRobot
	var _color: Color
	var _panel: Panel
	var _glow: _Glow
	var _bubble: _Bubble
	var _off: StyleBoxFlat
	var _on: StyleBoxFlat
	var _tween: Tween

	func _init(config: BotConfig, index: int, group: ButtonGroup) -> void:
		var id := config.difficulty_ids[index]
		var count := config.difficulty_ids.size()
		_color = BotConfig.pick_color(config.colors, index, PlayUi.ORANGE)
		size = COLUMN_SIZE
		pivot_offset = COLUMN_SIZE * 0.5
		toggle_mode = true
		button_group = group
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", PlayUi.focus_ring(COLUMN_RADIUS))
		# Each robot answers with its own sound instead of the click.
		UiSfxPlayer.mark(self, UiSfxPlayer.Kind.NONE)

		_off = PlayUi.box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.1), 3, COLUMN_RADIUS)
		_on = PlayUi.box(Color(1, 1, 1, 0.12), _color, 4, COLUMN_RADIUS)
		_glow = _Glow.new(_color)
		add_child(_glow)
		_panel = Panel.new()
		_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_panel)

		robot = BotRobot.new(BotSetupView.robot_kind(index, count), _color)
		robot.position = ROBOT_RECT.position
		robot.size = ROBOT_RECT.size
		add_child(robot)

		var name_label := PlayUi.heading(BotConfig.difficulty_key(id), NAME_SIZE, PlayUi.WHITE)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.position = Vector2(0, NAME_TOP)
		name_label.size = Vector2(COLUMN_SIZE.x, NAME_SIZE + 10)
		name_label.add_theme_color_override("font_outline_color", PlayUi.PURPLE_DEEP)
		name_label.add_theme_constant_override("outline_size", 8)
		name_label.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
		name_label.add_theme_constant_override("shadow_offset_x", 0)
		name_label.add_theme_constant_override("shadow_offset_y", 6)
		name_label.add_theme_constant_override("shadow_outline_size", 8)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(name_label)

		var stats := VBoxContainer.new()
		stats.position = STATS_RECT.position
		stats.size = STATS_RECT.size
		stats.add_theme_constant_override("separation", 8)
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lab := PlayUi.label("UI_BOT_LEVEL", 14, SUB_COLOR, 700)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.add_child(lab)
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 6)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for j in count:
			var seg := Panel.new()
			seg.custom_minimum_size = Vector2(0, 18)
			seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var s := PlayUi.box(_color if j <= index else BAR_OFF, Color(0, 0, 0, 0), 0, 6)
			if j <= index:
				s.shadow_color = Color(_color, 0.8)
				s.shadow_size = 4
			seg.add_theme_stylebox_override("panel", s)
			bar.add_child(seg)
		stats.add_child(bar)
		add_child(stats)

		_bubble = _Bubble.new(BotConfig.difficulty_key(id) + "_SAY")
		add_child(_bubble)

		accessibility_name = "%s. %s" % [TranslationServer.translate(BotConfig.difficulty_key(id)),
				TranslationServer.translate(BotConfig.difficulty_key(id) + "_BODY")]

	## Shows this column picked (grown, glowing, speaking) or not (shrunk,
	## dim); [param animate] springs it there.
	func set_picked(picked: bool, animate: bool) -> void:
		set_pressed_no_signal(picked)
		_panel.add_theme_stylebox_override("panel", _on if picked else _off)
		_glow.visible = picked
		var to_scale := Vector2.ONE * (PICKED_SCALE if picked else IDLE_SCALE)
		var to_tint := Color.WHITE if picked else IDLE_TINT
		if _tween:
			_tween.kill()
		if not animate or JJUi.reduce_motion():
			scale = to_scale
			modulate = to_tint
			_bubble.show_now(picked)
			return
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", to_scale, 0.35)
		_tween.tween_property(self, "modulate", to_tint, 0.3)
		_bubble.pop(picked)


## The picked column's halo: rings of its colour fading outward, outside
## the column only (its see-through middle stays clear).
class _Glow:
	extends Control

	const RINGS := 12
	const RING_STEP := 2.0
	const ALPHA := 0.55

	var _styles: Array[StyleBoxFlat] = []

	func _init(c: Color) -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in RINGS:
			var s := StyleBoxFlat.new()
			s.draw_center = false
			s.anti_aliasing = true
			s.corner_detail = 10
			var fade := 1.0 - float(i) / RINGS
			s.border_color = Color(c, ALPHA * fade * fade)
			s.set_border_width_all(int(RING_STEP) + 1)
			s.set_corner_radius_all(COLUMN_RADIUS + int(RING_STEP * (i + 1)))
			s.set_expand_margin_all(RING_STEP * (i + 1))
			_styles.append(s)

	func _draw() -> void:
		for s in _styles:
			draw_style_box(s, Rect2(Vector2.ZERO, size))


## What a robot says, in a white bubble with a tail, over its column.
class _Bubble:
	extends PanelContainer

	const TAIL := 10.0

	var _tween: Tween

	func _init(key: String) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := PlayUi.pad(PlayUi.box(PlayUi.WHITE, Color(0, 0, 0, 0), 0, 16, Vector2(0, 5)), 16, 4)
		s.shadow_color = PlayUi.PURPLE_DEEP
		add_theme_stylebox_override("panel", s)
		var l := PlayUi.heading(key, 18, PlayUi.PURPLE_DEEP)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		scale = Vector2.ZERO
		resized.connect(_place)

	func _place() -> void:
		position = Vector2((COLUMN_SIZE.x - size.x) * 0.5, -50.0)
		pivot_offset = Vector2(size.x * 0.5, size.y * 1.2)

	func _draw() -> void:
		var x := size.x * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(x - TAIL, size.y - 1), Vector2(x + TAIL, size.y - 1),
				Vector2(x, size.y + TAIL)]), PlayUi.WHITE)

	func show_now(on: bool) -> void:
		if _tween:
			_tween.kill()
		scale = Vector2.ONE if on else Vector2.ZERO

	func pop(on: bool) -> void:
		if _tween:
			_tween.kill()
		_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
		_tween.tween_property(self, "scale", Vector2.ONE if on else Vector2.ZERO, 0.3)
