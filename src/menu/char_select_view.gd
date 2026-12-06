## "PILIH KARAKTER": the arcade-style character select before a match,
## from the clickable prototype's CharSelect screen. A pixel-art planet sky
## on a CRT screen between two purple side panels; six slots in two
## columns (the characters, then locked "?" slots), a clock counting down
## from [member CharSelectConfig.seconds] and "PILIH KARAKTERMU!" blinking
## at the bottom.
##
## Tapping a slot (or the arrow keys) moves the cursor there with the
## "Klik tombol" sound; tapping the slot under the cursor again (or Enter)
## confirms it with the "wuuung-weng": the screen flashes, the pick grows,
## the rest dim and "SIAP!" slams in. After
## [member CharSelectConfig.ready_hold_seconds] it emits [signal chosen].
## When the clock runs out, the slot under the cursor is taken (the first
## character if the cursor sits on a locked slot).
##
## The pick only lives inside the match; nothing is saved to the profile.
##
## Example:
##   var cs := CharSelectView.new(load(CharSelectConfig.DEFAULT_PATH), "koboi")
##   cs.chosen.connect(func(id: String) -> void: start_match(id))
##   cs.back.connect(close_select)
##   add_child(cs)
class_name CharSelectView
extends Control

## The player confirmed character [param id].
signal chosen(id: String)
## The back button or the Back key.
signal back

## The side panels (light top, dark bottom) and the line on their inner edge.
const SIDE_TOP := Color("1e0e3d")
const SIDE_BOTTOM := Color("140828")
const SIDE_EDGE := Color("3c1361")
## The CRT screen between the side panels, in stage pixels.
const SCREEN_RECT := Rect2(150, 0, 980, 720)
## Slot centres in stage pixels, in slot order (two columns, three rows).
const SLOT_CENTERS: Array[Vector2] = [Vector2(500, 160), Vector2(780, 160), Vector2(436, 330),
		Vector2(844, 330), Vector2(500, 500), Vector2(780, 500)]
## Smaller than the other pages' titles, so the top slot's "1P" tag clears it.
const TITLE_SIZE := 40
const BLINK_COLOR := Color("ffc93c")
const TIME_SHADOW := Color("c2510a")
## The confirm: the white flash, "SIAP!" slamming in, and the pick growing.
const FLASH_TIME := 0.45
const READY_DELAY := 0.15
const READY_TIME := 0.4
const READY_FROM := 3.0
const PICK_SCALE := 1.55
const PICK_TIME := 0.35
const DIM := Color(0.3, 0.29, 0.32)
const DIM_TIME := 0.3

var config: CharSelectConfig

var _slots: Array[_Slot] = []
var _cursor := 0
var _left := 0
var _done := false
var _time_label: Label
var _blink: Label
var _ready_label: Label
var _flash: ColorRect
var _clock: Timer
var _blink_tween: Tween
var _move_voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _confirm_voice: AudioStreamPlayer


## [param current_id] is the pick to start on (the last one this session);
## "" starts on [member CharSelectConfig.default_index].
func _init(p_config: CharSelectConfig, current_id: String = "") -> void:
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var stage := PlayUi.make_stage(self)

	var screen := _Screen.new(config.background)
	screen.position = SCREEN_RECT.position
	screen.size = SCREEN_RECT.size
	stage.add_child(screen)
	stage.add_child(_SideEdges.new())

	var header := MenuHeader.new("UI_CS_TITLE", "", TITLE_SIZE)
	header.position = Vector2(SCREEN_RECT.position.x + 18, 18)
	header.size = Vector2(640, PlayUi.TAP)
	header.back_pressed.connect(func() -> void: handle_back())
	stage.add_child(header)

	var clock := VBoxContainer.new()
	clock.add_theme_constant_override("separation", 0)
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.position = Vector2(SCREEN_RECT.end.x - 20 - 120, 20)
	clock.size = Vector2(120, 80)
	var time_caption := _outlined(PlayUi.heading("UI_CS_TIME", 18, PlayUi.WHITE), PlayUi.PURPLE_DEEP, 4, Vector2(0, 2))
	time_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(time_caption)
	_time_label = _outlined(PlayUi.heading("", 46, BLINK_COLOR), PlayUi.PURPLE_DEEP, 8, Vector2(3, 4), TIME_SHADOW)
	_time_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(_time_label)
	stage.add_child(clock)

	_blink = _outlined(PlayUi.heading("UI_CS_BLINK", 30, BLINK_COLOR), PlayUi.PURPLE_DEEP, 6, Vector2(0, 4))
	_blink.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blink.position = Vector2(SCREEN_RECT.position.x, 640)
	_blink.size = Vector2(SCREEN_RECT.size.x, 50)
	var spaced := PlayUi.display_font(800).duplicate() as FontVariation
	spaced.spacing_glyph = 2
	_blink.add_theme_font_override("font", spaced)
	stage.add_child(_blink)

	var slots := maxi(config.slot_count, config.ids.size())
	for i in mini(slots, SLOT_CENTERS.size()):
		var id := config.id_at(i)
		var slot := _Slot.new(id, config.portrait_of(id), CharSelectConfig.name_key(id) if not id.is_empty() else "")
		slot.position = SLOT_CENTERS[i] - _Slot.SIZE * 0.5
		slot.pressed.connect(_on_slot_pressed.bind(i))
		stage.add_child(slot)
		_slots.append(slot)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.position = SCREEN_RECT.position
	_flash.size = SCREEN_RECT.size
	stage.add_child(_flash)

	_ready_label = _outlined(PlayUi.heading("UI_CS_READY", 84, BLINK_COLOR), PlayUi.PURPLE_DEEP, 10, Vector2(6, 7), TIME_SHADOW)
	_ready_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ready_label.position = Vector2(SCREEN_RECT.position.x, 290)
	_ready_label.size = Vector2(SCREEN_RECT.size.x, 110)
	_ready_label.pivot_offset = _ready_label.size * 0.5
	_ready_label.visible = false
	stage.add_child(_ready_label)

	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = GameSettings.SFX_BUS
		add_child(p)
		_move_voices.append(p)
	_confirm_voice = AudioStreamPlayer.new()
	_confirm_voice.bus = GameSettings.SFX_BUS
	add_child(_confirm_voice)

	_clock = Timer.new()
	_clock.wait_time = 1.0
	_clock.timeout.connect(_tick)
	add_child(_clock)

	_left = config.seconds
	_show_time()
	_cursor = clampi(config.start_slot(current_id), 0, _slots.size() - 1)
	for i in _slots.size():
		_slots[i].set_selected(i == _cursor, false)


func _ready() -> void:
	_clock.start()
	if not JJUi.reduce_motion():
		_blink_tween = create_tween().set_loops()
		_blink_tween.tween_callback(func() -> void: _blink.modulate.a = 1.0)
		_blink_tween.tween_interval(0.5)
		_blink_tween.tween_callback(func() -> void: _blink.modulate.a = 0.0)
		_blink_tween.tween_interval(0.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	# The side panels' gradient fills the whole screen; the CRT screen covers
	# the middle, so wide phones show more panel, never an empty edge.
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	draw_polygon(pts, PackedColorArray([SIDE_TOP, SIDE_TOP, SIDE_BOTTOM, SIDE_BOTTOM]))


## The Back key or the back button: leave, unless the pick is already
## confirmed. Returns true (the press is used up).
func handle_back() -> bool:
	if not _done:
		_done = true
		_clock.stop()
		back.emit()
	return true


## The slot under the cursor.
func cursor() -> int:
	return _cursor


## Moves the cursor to [param slot] with the move sound (no sound when it
## is already there). Does nothing once the pick is confirmed.
func move_to(slot: int) -> void:
	if _done or slot < 0 or slot >= _slots.size() or slot == _cursor:
		return
	_slots[_cursor].set_selected(false, true)
	_cursor = slot
	_slots[_cursor].set_selected(true, true)
	_play_move(config.move_sound, config.move_volume_db)


## Confirms the slot under the cursor: a locked slot shakes with the
## locked sound; a character plays the confirm and, after the "SIAP!",
## emits [signal chosen].
func confirm() -> void:
	if _done:
		return
	var slot := _slots[_cursor]
	if slot.id.is_empty():
		slot.nope()
		_play_move(config.locked_sound, config.locked_volume_db)
		return
	_done = true
	_clock.stop()
	_play(_confirm_voice, config.confirm_sound, config.confirm_volume_db)
	_play_chosen()
	var t := create_tween()
	t.tween_interval(config.ready_hold_seconds)
	t.tween_callback(func() -> void: chosen.emit(slot.id))


func _on_slot_pressed(slot: int) -> void:
	if slot == _cursor:
		confirm()
	else:
		move_to(slot)


func _unhandled_input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	var direction := Vector2i.ZERO
	if event.is_action_pressed("ui_left", true):
		direction = Vector2i.LEFT
	elif event.is_action_pressed("ui_right", true):
		direction = Vector2i.RIGHT
	elif event.is_action_pressed("ui_up", true):
		direction = Vector2i.UP
	elif event.is_action_pressed("ui_down", true):
		direction = Vector2i.DOWN
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		confirm()
		return
	if direction != Vector2i.ZERO:
		accept_event()
		move_to(CharSelectConfig.neighbor(_cursor, direction, _slots.size()))


func _tick() -> void:
	if _done:
		return
	_left = maxi(0, _left - 1)
	_show_time()
	if _left > 0:
		return
	if _slots[_cursor].id.is_empty():
		move_to(0)
	confirm()


func _show_time() -> void:
	_time_label.text = "%02d" % _left


func _play_chosen() -> void:
	if _blink_tween:
		_blink_tween.kill()
	_blink.visible = false
	var picked := _slots[_cursor]
	picked.set_chosen()
	picked.z_index = 2
	_ready_label.visible = true
	if JJUi.reduce_motion():
		for s in _slots:
			if s != picked:
				s.modulate = DIM
		return
	_flash.color.a = 0.95
	var t := create_tween().set_parallel()
	t.tween_property(_flash, "color:a", 0.0, FLASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for s in _slots:
		if s != picked:
			t.tween_property(s, "modulate", DIM, DIM_TIME)
	t.tween_property(picked, "scale", Vector2.ONE * PICK_SCALE, PICK_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ready_label.scale = Vector2.ONE * READY_FROM
	_ready_label.modulate.a = 0.0
	t.tween_property(_ready_label, "scale", Vector2.ONE, READY_TIME).set_delay(READY_DELAY).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_ready_label, "modulate:a", 1.0, READY_TIME * 0.5).set_delay(READY_DELAY)
	# Then "SIAP!" blinks three times.
	var b := create_tween()
	b.tween_interval(0.6)
	for i in 3:
		b.tween_callback(func() -> void: _ready_label.modulate.a = 0.0)
		b.tween_interval(0.15)
		b.tween_callback(func() -> void: _ready_label.modulate.a = 1.0)
		b.tween_interval(0.15)


func _play_move(stream: AudioStream, volume_db: float) -> void:
	var p := _move_voices[_next_voice]
	_next_voice = (_next_voice + 1) % _move_voices.size()
	_play(p, stream, volume_db)


static func _play(p: AudioStreamPlayer, stream: AudioStream, volume_db: float) -> void:
	if stream == null:
		return
	p.stream = stream
	p.volume_db = volume_db
	p.play()


func _exit_tree() -> void:
	for p in _move_voices:
		p.stop()
		p.stream = null
	_confirm_voice.stop()
	_confirm_voice.stream = null


## [param l] with an [param outline] of [param width] and a hard shadow at
## [param shadow] (in [param shadow_color], the outline's colour by default).
static func _outlined(l: Label, outline: Color, width: int, shadow: Vector2,
		shadow_color: Color = Color(0, 0, 0, 0)) -> Label:
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", width)
	l.add_theme_color_override("font_shadow_color", shadow_color if shadow_color.a > 0 else outline)
	l.add_theme_constant_override("shadow_offset_x", int(shadow.x))
	l.add_theme_constant_override("shadow_offset_y", int(shadow.y))
	l.add_theme_constant_override("shadow_outline_size", width)
	return l


## The CRT screen: the pixel sky, the glowing pedestal under the slots, then
## scanlines, a dark vignette and an inner rim on top.
class _Screen:
	extends Control

	const PEDESTAL_CENTER := Vector2(490, 588)
	## Pedestal rings, outermost first: half-size, colour.
	const RINGS: Array[Array] = [[Vector2(148, 31.7), Color("3c1361")], [Vector2(140, 29.9), Color("5a2fa0")],
			[Vector2(93, 20), Color("2ec4b6")], [Vector2(59, 12.7), Color("5df0e2")]]
	const SCANLINE := Color(0, 0, 0, 0.22)
	const RIM := Color("120626")
	const GLOW := Color(0.365, 0.941, 0.886)

	func _init(bg: Texture2D) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		if bg:
			var sky := TextureRect.new()
			sky.texture = bg
			sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sky.stretch_mode = TextureRect.STRETCH_SCALE
			sky.set_anchors_preset(Control.PRESET_FULL_RECT)
			sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sky)
		var pedestal := _Pedestal.new()
		pedestal.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(pedestal)
		var vignette := TextureRect.new()
		var g := Gradient.new()
		g.set_offset(0, 0.55)
		g.set_color(0, Color(0, 0, 0, 0))
		g.set_offset(1, 1.0)
		g.set_color(1, Color(0, 0, 0, 0.55))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 1.0)
		gt.width = 128
		gt.height = 96
		vignette.texture = gt
		vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vignette.stretch_mode = TextureRect.STRETCH_SCALE
		vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vignette)
		var lines := _Scanlines.new()
		lines.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(lines)

	class _Pedestal:
		extends Control

		func _init() -> void:
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _draw() -> void:
			for ring: Array in RINGS:
				var half: Vector2 = ring[0]
				draw_set_transform(PEDESTAL_CENTER, 0.0, Vector2(1.0, half.y / half.x))
				draw_circle(Vector2.ZERO, half.x, ring[1], true, -1.0, true)
			draw_set_transform(Vector2.ZERO)

	class _Scanlines:
		extends Control

		func _init() -> void:
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _draw() -> void:
			var y := 0.0
			while y < size.y:
				draw_rect(Rect2(0, y, size.x, 2), SCANLINE)
				y += 4.0
			# The soft teal glow inside the rim, then the rim itself.
			for i in 6:
				var inset := 6.0 + i * 6.0
				draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0),
						Color(GLOW, 0.05 * (6 - i) / 6.0), false, 6.0)
			draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), RIM, false, 6.0)


## The dark line on each side panel's inner edge.
class _SideEdges:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		draw_rect(Rect2(SCREEN_RECT.position.x - 4, 0, 4, SCREEN_RECT.size.y), SIDE_EDGE)
		draw_rect(Rect2(SCREEN_RECT.end.x, 0, 4, SCREEN_RECT.size.y), SIDE_EDGE)


## One slot: a riveted purple frame with the character's portrait in a
## dark window and the name under it, or a locked "?". Under the cursor it
## turns orange, grows a little, gets a dashed yellow ring and a "1P" tag,
## and its character moves (each in their own way).
class _Slot:
	extends Button

	const SIZE := Vector2(116, 116)
	const BORDER := 5
	const RADIUS := 20
	const FILL := Color("5a2fa0")
	const FILL_ON := Color("f06f0e")
	const FILL_LOCKED := Color("3e2e63")
	const WINDOW := Color("1e0e3d")
	const LOCK_INK := Color("5a3a94")
	const INK := Color("3c1361")
	const BOLT := Color("ffc93c")
	const RING := Color("ffc93c")
	const SELECTED_SCALE := 1.08
	## The portrait sits 116 px wide, a little up and left in the window.
	const PORTRAIT_RECT := Rect2(-12, -6, 116, 116)
	## The window's place inside the frame.
	const WINDOW_RECT := Rect2(12, 12, 92, 92)
	## The dashed ring: its two sizes (it ticks between them) and its dashes.
	const RING_OUT := Rect2(-7, -7, 130, 130)
	const RING_IN := Rect2(-2, -2, 120, 120)
	const RING_PERIOD := 0.9
	const DASH := 10.0
	const GAP := 8.0
	## Each character's move: period in seconds, and keyframes of
	## [time 0..1, x offset, y offset, rotation in degrees].
	const MOVES := {
		"futuris": [1.4, [[0.0, 0, 0, 0], [0.2, 0, -6, -4], [0.4, 0, 0, 3], [0.6, 0, -3, 0], [1.0, 0, 0, 0]]],
		"koboi": [1.8, [[0.0, 0, 0, 0], [0.3, 0, 0, -9], [0.55, 0, 0, 4], [0.75, 0, 0, 0], [1.0, 0, 0, 0]]],
		"agen": [2.0, [[0.0, 0, 0, 0], [0.25, -4, 0, 0], [0.5, 0, 0, 0], [0.75, 4, 0, 0], [1.0, 0, 0, 0]]],
	}
	## Where each character turns from, as a share of the portrait.
	const PIVOTS := {"futuris": Vector2(0.5, 0.9), "koboi": Vector2(0.5, 0.95), "agen": Vector2(0.5, 0.5)}

	## "" for a locked slot.
	var id: String

	var _selected := false
	var _chosen := false
	var _t := 0.0
	var _portrait: TextureRect
	var _shine: _Shine
	var _tag: PanelContainer
	var _name: Label
	var _scale_tween: Tween

	func _init(p_id: String, portrait: Texture2D, name_key: String) -> void:
		id = p_id
		size = SIZE
		pivot_offset = SIZE * 0.5
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not id.is_empty() else Control.CURSOR_FORBIDDEN
		accessibility_name = TranslationServer.translate(name_key if not id.is_empty() else "UI_CS_SOON")
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, empty)
		UiSfxPlayer.mark(self, UiSfxPlayer.Kind.NONE)
		offset_transform_enabled = true

		var window := Panel.new()
		window.position = WINDOW_RECT.position
		window.size = WINDOW_RECT.size
		window.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		window.add_theme_stylebox_override("panel", PlayUi.box(WINDOW, Color(0, 0, 0, 0), 0, 12))
		add_child(window)
		if id.is_empty():
			var q := PlayUi.heading("?", 60, LOCK_INK)
			q.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.set_anchors_preset(Control.PRESET_FULL_RECT)
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			window.add_child(q)
		else:
			_portrait = TextureRect.new()
			_portrait.texture = portrait
			_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_portrait.position = PORTRAIT_RECT.position
			_portrait.size = PORTRAIT_RECT.size
			_portrait.pivot_offset = PORTRAIT_RECT.size * PIVOTS.get(id, Vector2(0.5, 0.5))
			_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			window.add_child(_portrait)
			if id == "agen":
				_shine = _Shine.new()
				_shine.set_anchors_preset(Control.PRESET_FULL_RECT)
				window.add_child(_shine)
		var rim := Panel.new()
		rim.position = WINDOW_RECT.position
		rim.size = WINDOW_RECT.size
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rim_box := PlayUi.box(Color(0, 0, 0, 0), INK, 3, 12)
		rim_box.draw_center = false
		rim.add_theme_stylebox_override("panel", rim_box)
		add_child(rim)

		if not id.is_empty():
			_name = CharSelectView._outlined(PlayUi.heading(name_key, 24, PlayUi.WHITE), INK, 6, Vector2(0, 3))
			_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_name.position = Vector2(-60, SIZE.y - 2)
			_name.size = Vector2(SIZE.x + 120, 34)
			add_child(_name)
			_tag = PanelContainer.new()
			_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tag.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(BOLT, Color(0, 0, 0, 0), 0, 4, Vector2(0, 3), INK), 7, 1))
			var tag_label := PlayUi.heading("UI_CS_1P", 16, INK)
			tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tag.add_child(tag_label)
			_tag.position = Vector2(-22, -20)
			_tag.offset_transform_enabled = true
			add_child(_tag)
		_set_process_for_state()

	## Puts the slot under the cursor or takes it away.
	func set_selected(on: bool, animate: bool) -> void:
		_selected = on
		_t = 0.0
		z_index = 1 if on else 0
		if _tag:
			_tag.visible = on
		var to := Vector2.ONE * (SELECTED_SCALE if on else 1.0)
		if _scale_tween:
			_scale_tween.kill()
		if animate and not JJUi.reduce_motion():
			_scale_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_scale_tween.tween_property(self, "scale", to, 0.2)
		else:
			scale = to
		if not on:
			_rest()
		_set_process_for_state()
		queue_redraw()

	## The pick is confirmed: the ring and tag go; the character keeps moving.
	func set_chosen() -> void:
		_chosen = true
		if _scale_tween:
			_scale_tween.kill()
		if _tag:
			_tag.visible = false
		queue_redraw()

	## A quick sideways shake: this slot cannot be picked.
	func nope() -> void:
		if JJUi.reduce_motion():
			return
		offset_transform_position = Vector2.ZERO
		var t := create_tween()
		for x in [-6.0, 6.0, -4.0, 4.0, 0.0]:
			t.tween_property(self, "offset_transform_position:x", x, 0.08)

	func _set_process_for_state() -> void:
		set_process(_selected)

	func _rest() -> void:
		if _portrait:
			_portrait.position = PORTRAIT_RECT.position
			_portrait.rotation = 0.0
		if _shine:
			_shine.set_phase(0.0)
		if _tag:
			_tag.offset_transform_position = Vector2.ZERO

	func _process(delta: float) -> void:
		var before := _t
		_t += delta
		# The ring and the "1P" tag tick between two steps.
		if int(before / (RING_PERIOD * 0.5)) != int(_t / (RING_PERIOD * 0.5)):
			queue_redraw()
		if _tag:
			_tag.offset_transform_position.y = -3.0 if fmod(_t, 0.5) >= 0.25 else 0.0
		if _portrait == null or JJUi.reduce_motion():
			return
		var move: Array = MOVES.get(id, [])
		if move.is_empty():
			return
		var period: float = move[0]
		var p := fmod(_t, period) / period
		var keys: Array = move[1]
		for k in range(1, keys.size()):
			var b: Array = keys[k]
			if p <= b[0]:
				var a: Array = keys[k - 1]
				var w := smoothstep(0.0, 1.0, (p - a[0]) / maxf(0.0001, b[0] - a[0]))
				_portrait.position = PORTRAIT_RECT.position + Vector2(lerpf(a[1], b[1], w), lerpf(a[2], b[2], w))
				_portrait.rotation = deg_to_rad(lerpf(a[3], b[3], w))
				break
		if _shine:
			_shine.set_phase(p)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, SIZE)
		var fill := FILL_LOCKED if id.is_empty() else (FILL_ON if _selected else FILL)
		if _selected and not id.is_empty():
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(FILL_ON, 0.0)
			glow.set_corner_radius_all(RADIUS)
			glow.shadow_color = Color(FILL_ON, 0.75)
			glow.shadow_size = 14
			draw_style_box(glow, r)
		draw_style_box(PlayUi.box(INK, Color(0, 0, 0, 0), 0, RADIUS), Rect2(Vector2(0, 6), SIZE))
		draw_style_box(PlayUi.box(fill, INK, BORDER, RADIUS), r)
		for c: Vector2 in [Vector2(7, 7), Vector2(SIZE.x - 7, 7), Vector2(7, SIZE.y - 7), Vector2(SIZE.x - 7, SIZE.y - 7)]:
			draw_circle(c, 6.0, INK, true, -1.0, true)
			draw_circle(c, 4.0, BOLT, true, -1.0, true)
		if _selected and not _chosen:
			var ring := RING_IN if fmod(_t, RING_PERIOD) >= RING_PERIOD * 0.5 and not JJUi.reduce_motion() else RING_OUT
			_draw_dashed_round_rect(ring, 24.0, RING, 4.0)

	## A dashed outline of the rounded rect [param rect].
	func _draw_dashed_round_rect(rect: Rect2, radius: float, color: Color, width: float) -> void:
		var pts := _round_rect_points(rect, radius)
		var on := true
		var left := DASH
		var dash := PackedVector2Array([pts[0]])
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var seg := a.distance_to(b)
			var at := 0.0
			while seg - at > left:
				at += left
				var p := a.lerp(b, at / seg)
				if on:
					dash.append(p)
					draw_polyline(dash, color, width, true)
				dash = PackedVector2Array([p])
				on = not on
				left = DASH if on else GAP
			left -= seg - at
			if on:
				dash.append(b)
		if on and dash.size() > 1:
			draw_polyline(dash, color, width, true)

	static func _round_rect_points(rect: Rect2, radius: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var corners := [
			[rect.position + Vector2(rect.size.x - radius, radius), -90.0],
			[rect.end - Vector2(radius, radius), 0.0],
			[rect.position + Vector2(radius, rect.size.y - radius), 90.0],
			[rect.position + Vector2(radius, radius), 180.0],
		]
		for c: Array in corners:
			for s in 7:
				var ang := deg_to_rad(c[1] + s * 15.0)
				pts.append(c[0] + Vector2(cos(ang), sin(ang)) * radius)
		pts.append(pts[0])
		return pts


## A white glint sweeping across the agent's window now and then.
class _Shine:
	extends Control

	const WIDTH := 30.0
	const SKEW := 16.7

	var _x := -40.0
	var _alpha := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## [param p] is the place in the move's cycle (0..1): the glint crosses
	## between 0.55 and 0.85, brightest at 0.6.
	func set_phase(p: float) -> void:
		var x := -40.0
		var a := 0.0
		if p > 0.55 and p < 0.85:
			x = lerpf(-40.0, 110.0, smoothstep(0.55, 0.85, p))
			a = smoothstep(0.55, 0.6, p) if p < 0.6 else 1.0 - smoothstep(0.6, 0.85, p)
		elif p >= 0.85:
			x = 110.0
		if x != _x or a != _alpha:
			_x = x
			_alpha = a
			queue_redraw()

	func _draw() -> void:
		if _alpha <= 0.0:
			return
		var h := size.y
		var clear := Color(1, 1, 1, 0)
		var white := Color(1, 1, 1, 0.7 * _alpha)
		var mid := _x + WIDTH * 0.5
		draw_polygon(PackedVector2Array([Vector2(_x + SKEW, 0), Vector2(mid + SKEW, 0), Vector2(mid - SKEW, h), Vector2(_x - SKEW, h)]),
				PackedColorArray([clear, white, white, clear]))
		draw_polygon(PackedVector2Array([Vector2(mid + SKEW, 0), Vector2(_x + WIDTH + SKEW, 0), Vector2(_x + WIDTH - SKEW, h), Vector2(mid - SKEW, h)]),
				PackedColorArray([white, clear, clear, white]))
