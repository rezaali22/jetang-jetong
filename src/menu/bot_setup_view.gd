## "LAWAN BOT": pick how hard the one bot plays, then "Pilih minigame".
## Three big difficulty tiles (Santai, Sedang, Jago, with a 1-3 pip
## rating). Choices come from res://assets/data/bot_config.tres.
##
## Example:
##   var setup := BotSetupView.new(bots, BotMatchSetup.from_config(bots))
##   setup.pick_requested.connect(func(s: BotMatchSetup) -> void: open_picker(s))
##   add_child(setup)
class_name BotSetupView
extends Control

## "Pilih minigame" with this difficulty.
signal pick_requested(setup: BotMatchSetup)
signal back

const CARD_TOP := 116.0
const CARD_SIZE := Vector2(1200, 568)
const TICK_SIZE := 40.0

var config: BotConfig
## The choices on screen; changed in place.
var setup: BotMatchSetup

var _tiles: Array[Button] = []
var _pick: Button


func _init(p_config: BotConfig, p_setup: BotMatchSetup) -> void:
	config = p_config
	setup = p_setup
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var stage := PlayUi.make_stage(self)
	var header := MenuHeader.new("UI_MENU_BOT", "")
	header.position = Vector2(40, 26)
	header.size = Vector2(CARD_SIZE.x, PlayUi.TAP)
	header.back_pressed.connect(func() -> void: back.emit())
	stage.add_child(header)

	var card := PlayUi.card()
	card.position = Vector2(40, CARD_TOP)
	card.size = CARD_SIZE
	stage.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)

	col.add_child(PlayUi.section("UI_BOT_LEVEL"))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 24)
	tiles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tiles)
	var group := ButtonGroup.new()
	for i in config.difficulty_ids.size():
		var tile := _difficulty_tile(i, group)
		tiles.add_child(tile)
		_tiles.append(tile)

	col.add_child(_gap(6))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	_pick = PlayUi.button("UI_BOT_PICK", PlayUi.Kind.PRIMARY, 60)
	_pick.custom_minimum_size.x = 280
	UiSfxPlayer.mark(_pick, UiSfxPlayer.Kind.SELECT)
	_pick.pressed.connect(func() -> void: pick_requested.emit(setup))
	actions.add_child(_pick)
	col.add_child(actions)

	_select_difficulty(maxi(0, config.difficulty_ids.find(setup.difficulty)))


func _ready() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		_pick.grab_focus()


## The Back key: leave the page. Returns true (the press is used up).
func handle_back() -> bool:
	back.emit()
	return true


## "Lawan Bot · Sedang": the picker's mode pill for these choices.
static func chip_text(s: BotMatchSetup) -> String:
	return "%s · %s" % [TranslationServer.translate("UI_MENU_BOT"), TranslationServer.translate(BotConfig.difficulty_key(s.difficulty))]


func _difficulty_tile(index: int, group: ButtonGroup) -> Button:
	var id := config.difficulty_ids[index]
	var color := config.colors[index] if index < config.colors.size() else PlayUi.PURPLE
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = group
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var off := PlayUi.box(color, color.darkened(0.3), 3, 26, Vector2(0, 8))
	var hover := PlayUi.box(color.lightened(0.08), color.darkened(0.3), 3, 26, Vector2(0, 8))
	var on := PlayUi.box(color, PlayUi.WHITE, 6, 26, Vector2(0, 8))
	on.set_expand_margin_all(4)
	on.shadow_color = PlayUi.ORANGE
	on.shadow_size = 5
	on.shadow_offset = Vector2.ZERO
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(26))
	UiSfxPlayer.mark(b, UiSfxPlayer.Kind.CLICK)
	JJUi.press_feedback(b)
	b.resized.connect(func() -> void: b.offset_transform_pivot = b.size * 0.5)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 28
	col.offset_right = -28
	col.offset_top = 20
	col.offset_bottom = -20
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pips := _Pips.new(index + 1, config.difficulty_ids.size())
	pips.custom_minimum_size = Vector2(30 * config.difficulty_ids.size() - 8, 22)
	pips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pips)
	var title := PlayUi.heading(BotConfig.difficulty_key(id), 52, PlayUi.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", PlayUi.PURPLE_DEEP)
	title.add_theme_constant_override("outline_size", 10)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)
	# 18 px bold white passes 4.5:1 on all three tile colours.
	var body := PlayUi.label(BotConfig.difficulty_key(id) + "_BODY", PlayUi.FONT_BODY, PlayUi.WHITE, 700, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Always two lines tall, so the pips and names line up across tiles.
	body.custom_minimum_size.y = ceilf(2.0 * PlayUi.text_font(700).get_height(PlayUi.FONT_BODY)) + 4.0
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(body)
	b.add_child(col)

	var tick := Panel.new()
	tick.name = "Tick"
	tick.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tick.offset_left = -18 - TICK_SIZE
	tick.offset_right = -18
	tick.offset_top = 18
	tick.offset_bottom = 18 + TICK_SIZE
	tick.add_theme_stylebox_override("panel", PlayUi.box(PlayUi.WHITE, Color(0, 0, 0, 0), 0, 999))
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PlayUi.add_icon(tick, PlayIcon.Kind.CHECK, color, 0.2)
	tick.visible = false
	b.add_child(tick)

	b.accessibility_name = "%s. %s" % [tr(BotConfig.difficulty_key(id)), tr(BotConfig.difficulty_key(id) + "_BODY")]
	b.pressed.connect(_select_difficulty.bind(index))
	return b


func _select_difficulty(index: int) -> void:
	setup.difficulty = config.difficulty_ids[index]
	for i in _tiles.size():
		_tiles[i].set_pressed_no_signal(i == index)
		(_tiles[i].find_child("Tick", true, false) as Control).visible = i == index


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The difficulty rating: [param on] filled dots out of [param total].
class _Pips:
	extends Control

	var _on: int
	var _total: int

	func _init(on: int, total: int) -> void:
		_on = on
		_total = total
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.y * 0.5, 11.0)
		for i in _total:
			var c := Vector2(r + i * (r * 2.0 + 8.0), size.y * 0.5)
			if i < _on:
				draw_circle(c, r, PlayUi.WHITE, true, -1.0, true)
			else:
				draw_circle(c, r - 1.0, Color(1, 1, 1, 0.55), false, 2.5, true)
