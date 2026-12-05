## The "VS" splash between "Lawan Bot" and "Pilih minigame", from the
## clickable prototype's BotVs screen: the screen splits on a slant, the
## player's purple half sliding in from the left and the bot's half (in its
## difficulty colour) from the right, the player's face and name on one
## side (the character picked on "Pilih Karakter", else their initial)
## and the bot's robot ([BotRobot]) on the other. A lightning "VS"
## slams down in the middle with a gong, "SIAP-SIAP!" drops in on top and
## "Ketuk untuk lanjut" pulses at the bottom. It moves on by itself after
## [member BotConfig.vs_seconds]; a tap moves on at once.
##
## Example:
##   var vs := BotVsView.new(bots, setup, "Dimas", PlayUi.ORANGE, chars.portrait_of("koboi"))
##   vs.finished.connect(open_picker)
##   vs.back.connect(close_vs)
##   add_child(vs)
class_name BotVsView
extends Control

## Time is up or the player tapped: go on to the minigame picker.
signal finished
## The Back key: back to "Lawan Bot".
signal back

const BG := Color("1e0e3d")
const PLAYER_LIGHT := Color("9d4edd")
const PLAYER_DARK := Color("5a1f9a")
const VS_FILL := Color("ffe27a")
## Where the split runs, as a share of the width: top, then bottom.
const SPLIT_TOP := 0.58
const SPLIT_BOTTOM := 0.46
## The halves slide in; the people follow a moment later.
const SLIDE_TIME := 0.45
const WHO_DELAY := 0.1
## "VS" slams in after the halves; "SIAP-SIAP!" drops after that.
const SLAM_DELAY := 0.35
const SLAM_TIME := 0.4
const READY_DELAY := 0.55
const READY_TIME := 0.6
const TAP_DELAY := 1.0
const TAP_PULSE := 1.2
## The picked character's portrait on the player's side.
const PORTRAIT_SIZE := Vector2(280, 280)

var config: BotConfig
var setup: BotMatchSetup
## Stays until tapped, with no time limit (dev screenshots).
var hold := false:
	set(value):
		hold = value
		if hold and _timer:
			_timer.stop()

var _player_half: _Half
var _bot_half: _Half
var _player: Control
var _bot: Control
var _vs: Control
var _ready_label: Label
var _tap: Label
var _sound: AudioStreamPlayer
var _timer: Timer
var _done := false


## [param nickname] and [param face_color] draw the player's side;
## [param portrait] (the picked character) replaces the initial when set.
func _init(p_config: BotConfig, p_setup: BotMatchSetup, nickname: String, face_color: Color,
		portrait: Texture2D = null) -> void:
	config = p_config
	setup = p_setup
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	var index := maxi(0, config.difficulty_ids.find(setup.difficulty))
	var bot_color := BotConfig.pick_color(config.colors, index, PlayUi.ORANGE)
	var bot_dark := BotConfig.pick_color(config.dark_colors, index, bot_color.darkened(0.25))

	_player_half = _Half.new(true, PLAYER_LIGHT, PLAYER_DARK)
	add_child(_player_half)
	_bot_half = _Half.new(false, bot_color, bot_dark)
	add_child(_bot_half)

	var stage := PlayUi.make_stage(self)
	if portrait:
		var art := TextureRect.new()
		art.texture = portrait
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_player = _who(art, PORTRAIT_SIZE, "UI_BOT_VS_YOU", nickname, false)
		_player.position = Vector2(40, 170)
	else:
		_player = _who(_Face.new(nickname, face_color), Vector2(200, 200), "UI_BOT_VS_YOU", nickname, false)
		_player.position = Vector2(40, 220)
	stage.add_child(_player)
	var robot := BotRobot.new(BotSetupView.robot_kind(index, config.difficulty_ids.size()), bot_color)
	_bot = _who(robot, Vector2(300, 340), "UI_BOT_VS_BOT", BotConfig.difficulty_key(setup.difficulty), true)
	_bot.position = Vector2(1280 - 40 - _bot.size.x, 168)
	stage.add_child(_bot)

	_vs = _Vs.new()
	_vs.position = Vector2(640 - 150, 360 - 150)
	_vs.size = Vector2(300, 300)
	_vs.pivot_offset = Vector2(150, 150)
	stage.add_child(_vs)

	_ready_label = _shout("UI_BOT_VS_READY", 54, 8)
	_ready_label.position = Vector2(0, 44)
	_ready_label.size = Vector2(1280, 70)
	stage.add_child(_ready_label)
	_tap = PlayUi.label("UI_BOT_VS_TAP", 16, PlayUi.WHITE, 700)
	_tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tap.position = Vector2(0, 720 - 30 - 24)
	_tap.size = Vector2(1280, 24)
	_tap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_tap)

	_sound = AudioStreamPlayer.new()
	_sound.bus = GameSettings.SFX_BUS
	add_child(_sound)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_finish)
	add_child(_timer)


func _ready() -> void:
	if config.vs_sound:
		_sound.stream = config.vs_sound
		_sound.volume_db = config.vs_volume_db
		_sound.play()
	if not hold:
		_timer.start(config.vs_seconds)
	_play_in()
	if get_viewport().gui_get_focus_owner() != null:
		grab_focus()


## The Back key: back to "Lawan Bot". Returns true (the press is used up).
func handle_back() -> bool:
	if not _done:
		_done = true
		_timer.stop()
		back.emit()
	return true


func _gui_input(event: InputEvent) -> void:
	var tapped: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	tapped = tapped or (event is InputEventScreenTouch and event.pressed)
	if tapped or event.is_action_pressed("ui_accept"):
		accept_event()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_timer.stop()
	finished.emit()


func _play_in() -> void:
	_tap.modulate.a = 0.35
	if JJUi.reduce_motion():
		return
	var w := 1280.0
	_player_half.offset_transform_enabled = true
	_bot_half.offset_transform_enabled = true
	_player.offset_transform_enabled = true
	_bot.offset_transform_enabled = true
	_player_half.offset_transform_position = Vector2(-size.x, 0)
	_bot_half.offset_transform_position = Vector2(size.x, 0)
	_player.offset_transform_position = Vector2(-w * 0.5, 0)
	_bot.offset_transform_position = Vector2(w * 0.5, 0)
	_vs.scale = Vector2.ONE * 3.2
	_vs.rotation = deg_to_rad(-12.0)
	_vs.modulate.a = 0.0
	_ready_label.offset_transform_enabled = true
	_ready_label.offset_transform_position = Vector2(0, -30)
	_ready_label.modulate.a = 0.0
	_tap.modulate.a = 0.0

	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_player_half, "offset_transform_position", Vector2.ZERO, SLIDE_TIME)
	t.tween_property(_bot_half, "offset_transform_position", Vector2.ZERO, SLIDE_TIME)
	t.tween_property(_player, "offset_transform_position", Vector2.ZERO, SLIDE_TIME).set_delay(WHO_DELAY)
	t.tween_property(_bot, "offset_transform_position", Vector2.ZERO, SLIDE_TIME).set_delay(WHO_DELAY)
	t.tween_property(_vs, "scale", Vector2.ONE, SLAM_TIME).set_delay(SLAM_DELAY)
	t.tween_property(_vs, "rotation", 0.0, SLAM_TIME).set_delay(SLAM_DELAY)
	t.tween_property(_vs, "modulate:a", 1.0, SLAM_TIME * 0.5).set_delay(SLAM_DELAY)
	t.tween_property(_ready_label, "offset_transform_position", Vector2.ZERO, READY_TIME).set_delay(READY_DELAY)
	t.tween_property(_ready_label, "modulate:a", 1.0, READY_TIME * 0.5).set_delay(READY_DELAY)
	t.tween_property(_tap, "modulate:a", 0.35, 0.2).set_delay(TAP_DELAY)
	t.chain().tween_callback(func() -> void:
		var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pulse.tween_property(_tap, "modulate:a", 0.85, TAP_PULSE * 0.5)
		pulse.tween_property(_tap, "modulate:a", 0.35, TAP_PULSE * 0.5))


## One side: a picture of [param art_size] over a small label
## ([param label_key]) and a big name ([param name_text], a translation key
## when [param translate_name]).
func _who(art: Control, art_size: Vector2, label_key: String, name_text: String, translate_name: bool) -> Control:
	var col := VBoxContainer.new()
	col.size = Vector2(420, 0)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size = art_size
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(art)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var lab := PlayUi.label(label_key, 22, Color(1, 1, 1, 0.85), 800)
	# A copy keeps the bold weight; only the letter spacing is added.
	var spaced := PlayUi.text_font(800).duplicate() as FontVariation
	spaced.spacing_glyph = 4
	lab.add_theme_font_override("font", spaced)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(lab)
	var name_label := PlayUi.heading(name_text, 58, PlayUi.WHITE)
	if not translate_name:
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
	name_label.add_theme_constant_override("shadow_offset_x", 0)
	name_label.add_theme_constant_override("shadow_offset_y", 5)
	col.add_child(name_label)
	PlayUi.fit_text(name_label, 420.0, 30)
	name_label.custom_minimum_size.x = 0
	col.size = Vector2(420, col.get_combined_minimum_size().y)
	return col


## Big white words with a purple outline and a dropped shadow.
static func _shout(key: String, font_size: int, outline: int) -> Label:
	var l := PlayUi.heading(key, font_size, PlayUi.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", PlayUi.PURPLE_DEEP)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 7)
	l.add_theme_constant_override("shadow_outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## One half of the split screen, a diagonal gradient from light (top left)
## to dark (bottom right).
class _Half:
	extends Control

	var _left: bool
	var _light: Color
	var _dark: Color

	func _init(left: bool, light: Color, dark: Color) -> void:
		_left = left
		_light = light
		_dark = dark
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var top := size.x * SPLIT_TOP
		var bottom := size.x * SPLIT_BOTTOM
		var pts: PackedVector2Array
		if _left:
			pts = PackedVector2Array([Vector2.ZERO, Vector2(top, 0), Vector2(bottom, size.y), Vector2(0, size.y)])
		else:
			pts = PackedVector2Array([Vector2(top, 0), Vector2(size.x, 0), size, Vector2(bottom, size.y)])
		# A 135-degree gradient across this half's box.
		var x0 := 0.0 if _left else bottom
		var x1 := top if _left else size.x
		var span := (x1 - x0) + size.y
		var colors := PackedColorArray()
		for p in pts:
			colors.append(_light.lerp(_dark, clampf(((p.x - x0) + p.y) / span, 0.0, 1.0)))
		draw_polygon(pts, colors)


## The player's face: their first letter on an orange disc with a white
## rim and a purple ring.
class _Face:
	extends Control

	var _letter: String
	var _color: Color

	func _init(nickname: String, face_color: Color) -> void:
		_letter = PlayAvatar.initial(nickname)
		_color = face_color
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c + Vector2(0, 12), r + 6.0, PlayUi.PURPLE_DEEP, true, -1.0, true)
		draw_circle(c, r + 6.0, PlayUi.PURPLE_DEEP, true, -1.0, true)
		draw_circle(c, r, PlayUi.WHITE, true, -1.0, true)
		draw_circle(c, r - 8.0, _color, true, -1.0, true)
		var font := PlayUi.display_font(800)
		var font_size := int(r * 1.2)
		var ts := font.get_string_size(_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var base := c + Vector2(-ts.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5 - font_size * 0.08)
		draw_string(font, base, _letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PlayUi.WHITE)


## The lightning bolt with "VS" across it.
class _Vs:
	extends Control

	const BOLT := [Vector2(170, 10), Vector2(90, 160), Vector2(150, 160), Vector2(120, 290),
			Vector2(220, 120), Vector2(160, 120), Vector2(200, 10)]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bolt := PackedVector2Array(BOLT)
		draw_colored_polygon(bolt, Color(PlayUi.YELLOW, 0.95))
		var ring := bolt.duplicate()
		ring.append(bolt[0])
		draw_polyline(ring, PlayUi.PURPLE_DEEP, 8.0, true)
		var font := PlayUi.display_font(800)
		var text := TranslationServer.translate("UI_BOT_VS")
		var font_size := 150
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var base := size * 0.5 + Vector2(-ts.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5 - 8.0)
		draw_string_outline(font, base + Vector2(0, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, PlayUi.PURPLE_DEEP)
		draw_string(font, base + Vector2(0, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PlayUi.PURPLE_DEEP)
		draw_string(font, base + Vector2(0, 10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PlayUi.ORANGE)
		draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, PlayUi.PURPLE_DEEP)
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, VS_FILL)
