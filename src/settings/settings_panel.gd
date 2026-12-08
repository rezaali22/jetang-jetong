## The Settings screen, opened from the title and the menu: sound (music,
## effects, vibration), display (language, graphics quality), the account
## and support links. Every change is saved at once.
##
## Laid out exactly as the clickable prototype's Settings screen: its own
## dimmed sky (nothing of the screen underneath shows), "Pengaturan" top
## right, a 960 px card 120 px from the top with two columns, and
## "Perubahan tersimpan otomatis" under it. Sizes are the prototype's
## pixels at the 1280x720 design size.
##
## Example:
##   var panel := SettingsPanel.new(settings, store)
##   panel.closed.connect(_on_settings_closed)
##   panel.account_requested.connect(_on_account_requested)
##   add_child(panel)
class_name SettingsPanel
extends Control

## The player closed the panel (X, Back or Escape).
signal closed
## A guest tapped "Hubungkan" on Kelola Akun: open the sign-in screens.
signal sign_in_requested
## The player signed out ([param deleted] false) or deleted the account
## or this phone's profile ([param deleted] true) on Kelola Akun.
signal account_ended(deleted: bool)

const CARD_WIDTH := 960.0
const CARD_TOP := 120.0
## Wait after the last slider move before saving, in seconds.
const SAVE_DELAY := 0.4
const QUALITY_KEYS: PackedStringArray = ["UI_SET_Q_AUTO", "UI_SET_Q_LOW", "UI_SET_Q_MEDIUM", "UI_SET_Q_HIGH"]
## Language names are written in their own language, never translated.
const LANGUAGE_NAMES: PackedStringArray = ["Bahasa Indonesia", "English"]
## Prototype text sizes.
const SECTION_SIZE := 19
const ROW_TEXT := 14
const SMALL_TEXT := 13
const LINK_COLOR := Color("6b5a8e")
const FOOTER_COLOR := Color("e4daf7")
const DONATE_BG := Color("d9600b")

var settings: GameSettings
var store: AccountStore

var _music: HSlider
var _music_value: Label
var _sfx: HSlider
var _sfx_value: Label
var _vibration: PlaySwitch
var _language: PlaySegmented
var _quality: PlaySegmented
var _frame: Control
var _close: Button
var _toast: PlayToast
var _credits: Control
var _account: AccountScreen
var _page: SupportPage
var _who_face: PlayAvatar
var _who_name: Label
var _save_timer: Timer
var _stage: Control


func _init(p_settings: GameSettings, p_store: AccountStore) -> void:
	settings = p_settings
	store = p_store
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Settings (and Kelola Akun, opened over it) is the one place buttons click.
	UiSfxPlayer.click_zone(self)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY
	_save_timer.timeout.connect(settings.notify_changed)
	add_child(_save_timer)
	_build()


func _ready() -> void:
	JJUi.pop(_frame, 0.96, 0.2)
	# Keyboard and gamepad players start on the close button.
	if get_viewport() and get_viewport().gui_get_focus_owner() != null:
		_close.grab_focus()


## Closes the credits if open, else the panel. Returns true (the Back
## press is used up).
func handle_back() -> bool:
	if is_instance_valid(_account):
		return _account.handle_back()
	if is_instance_valid(_page):
		return _page.handle_back()
	if _credits and _credits.visible:
		_credits.visible = false
		return true
	close()
	return true


func close() -> void:
	if not _save_timer.is_stopped():
		_save_timer.stop()
		settings.notify_changed()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		handle_back()


func _build() -> void:
	var sky := PlayBackdrop.new()
	sky.dimmed = true
	add_child(sky)
	_stage = PlayUi.make_stage(self)

	# Card and title are centred as a block, so a wide phone keeps the
	# prototype's layout in the middle.
	var title := PlayUi.heading("UI_SET_TITLE", 40, PlayUi.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = CARD_WIDTH * 0.5 - 500
	title.offset_right = CARD_WIDTH * 0.5
	title.offset_top = 40
	title.offset_bottom = 88
	title.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 4)
	_stage.add_child(title)

	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_frame.offset_left = -CARD_WIDTH * 0.5
	_frame.offset_right = CARD_WIDTH * 0.5
	_frame.offset_top = CARD_TOP
	_frame.offset_bottom = CARD_TOP
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.offset_transform_enabled = true
	_frame.offset_transform_pivot = Vector2(CARD_WIDTH * 0.5, 260)
	_stage.add_child(_frame)
	var card := PanelContainer.new()
	var look := PlayUi.box(PlayUi.CARD, PlayUi.FRAME, 6, 28, Vector2(0, 12))
	look.content_margin_left = 40
	look.content_margin_right = 40
	look.content_margin_top = 56
	look.content_margin_bottom = 32
	card.add_theme_stylebox_override("panel", look)
	card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_frame.add_child(card)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 48)
	card.add_child(cols)
	cols.add_child(_build_left())
	cols.add_child(_build_right())

	# 16 px inside the 6 px frame, like every card's corner button.
	var inset := 6 + PlayUi.CORNER_INSET
	_close = PlayUi.back_button("UI_CLOSE", PlayIcon.Kind.CLOSE)
	_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_close.offset_left = -inset - PlayUi.CORNER_BUTTON
	_close.offset_right = -inset
	_close.offset_top = inset
	_close.offset_bottom = inset + PlayUi.CORNER_BUTTON
	_close.pressed.connect(close)
	_frame.add_child(_close)

	var saved := PlayUi.label("UI_SET_AUTOSAVED", 15, FOOTER_COLOR, 600)
	saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	saved.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	saved.offset_top = -40
	saved.offset_bottom = -18
	_stage.add_child(saved)

	_toast = PlayToast.new()
	add_child(_toast)


func _build_left() -> VBoxContainer:
	var col := _column()

	var sound := _section("UI_SET_SOUND")
	var m := _slider_row("UI_SET_MUSIC", settings.music_percent)
	_music = m[0]
	_music_value = m[1]
	sound.add_child(m[2])
	_music.value_changed.connect(func(v: float) -> void:
		settings.music_percent = int(v)
		_after_slider(_music_value, v))
	var s := _slider_row("UI_SET_SFX", settings.sfx_percent)
	_sfx = s[0]
	_sfx_value = s[1]
	sound.add_child(s[2])
	_sfx.value_changed.connect(func(v: float) -> void:
		settings.sfx_percent = int(v)
		_after_slider(_sfx_value, v))
	var vib := HBoxContainer.new()
	vib.custom_minimum_size = Vector2(0, 44)
	var vib_label := _text("UI_SET_VIBRATION", ROW_TEXT, PlayUi.INK)
	vib_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vib.add_child(_pad_left(vib_label, 4))
	_vibration = PlaySwitch.new(settings.vibration, "UI_SET_VIBRATION")
	_vibration.toggled.connect(func(on: bool) -> void:
		settings.vibration = on
		settings.notify_changed()
		settings.vibrate())
	vib.add_child(_vibration)
	sound.add_child(vib)
	col.add_child(sound)

	var display := _section("UI_SET_DISPLAY")
	var lang_box := _labelled("UI_SET_LANGUAGE")
	_language = PlaySegmented.new(LANGUAGE_NAMES, GameSettings.LANGUAGES.find(settings.current_language()), false, true)
	_language.accessibility_name = tr("UI_SET_LANGUAGE")
	_language.changed.connect(func(i: int) -> void:
		settings.language = GameSettings.LANGUAGES[i]
		settings.notify_changed())
	lang_box.add_child(_language)
	display.add_child(lang_box)
	var quality_box := _labelled("UI_SET_QUALITY")
	_quality = PlaySegmented.new(QUALITY_KEYS, int(settings.graphics), true, true)
	_quality.accessibility_name = tr("UI_SET_QUALITY")
	_quality.changed.connect(func(i: int) -> void:
		settings.graphics = i as GameSettings.Quality
		settings.notify_changed()
		settings.apply_graphics(get_viewport()))
	quality_box.add_child(_quality)
	display.add_child(quality_box)
	col.add_child(display)

	var reset := PlayUi.link("UI_SET_RESET", LINK_COLOR, SMALL_TEXT)
	reset.custom_minimum_size = Vector2(0, 40)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(_reset)
	col.add_child(_pad_left(reset, 4))
	return col


func _build_right() -> VBoxContainer:
	var col := _column()
	var nickname := store.nickname if not store.nickname.is_empty() else tr("UI_MENU_PLAYER")
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	var signed_in := AuthServices.store_has_session(auth_config, store)

	var account := _section("UI_SET_ACCOUNT")
	if not signed_in:
		# No account yet: nothing to show or manage, only the way in.
		account.add_child(PlayUi.label("UI_SET_NOT_SIGNED_IN", 14, PlayUi.MUTED, 600, true, true))
		var sign_in := LoginDialog.google_button("AUTH_GOOGLE")
		sign_in.pressed.connect(func() -> void: sign_in_requested.emit())
		account.add_child(sign_in)
		col.add_child(account)
		_build_support(col)
		return col
	var who := PanelContainer.new()
	who.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.TRACK, Color(0, 0, 0, 0), 0, 14), 10, 10))
	var who_row := HBoxContainer.new()
	who_row.add_theme_constant_override("separation", 14)
	who.add_child(who_row)
	_who_face = PlayAvatar.new(nickname, PlayUi.ORANGE)
	_who_face.ring = true
	_who_face.custom_minimum_size = Vector2(46, 46)
	who_row.add_child(_who_face)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_who_name = PlayUi.heading(nickname, SECTION_SIZE, PlayUi.INK)
	_who_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_who_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_who_name.clip_text = true
	PlayUi.fit_text(_who_name, 300, 14)
	names.add_child(_who_name)
	var how := "UI_SET_GUEST"
	if store.signed_in():
		how = "UI_SET_SIGNED_IN_GOOGLE" if store.provider == "google" else ("UI_SET_GUEST" if store.provider == "guest" else "UI_SET_SIGNED_IN")
	names.add_child(PlayUi.label(how, 12, PlayUi.MUTED, 600))
	who_row.add_child(names)
	account.add_child(who)
	var manage := _outline_button("UI_SET_MANAGE_ACCOUNT")
	manage.pressed.connect(_open_account)
	account.add_child(manage)
	col.add_child(account)
	_build_support(col)
	return col


func _build_support(col: VBoxContainer) -> void:
	var support := _section("UI_SET_SUPPORT")
	var links := VBoxContainer.new()
	links.add_theme_constant_override("separation", 0)
	links.add_child(_link_row("UI_SET_FEEDBACK", PlayIcon.Kind.CHEVRON_RIGHT, _open_page.bind("feedback", SupportPage.Kind.FEEDBACK)))
	links.add_child(_link_row("UI_SET_PRIVACY", PlayIcon.Kind.CHEVRON_RIGHT, _open_page.bind("privacy", SupportPage.Kind.DOCUMENT)))
	links.add_child(_link_row("UI_SET_TERMS", PlayIcon.Kind.CHEVRON_RIGHT, _open_page.bind("terms", SupportPage.Kind.DOCUMENT)))
	links.add_child(_link_row("UI_SET_CREDITS", PlayIcon.Kind.CHEVRON_RIGHT, _show_credits))
	support.add_child(links)
	var donate_gap := Control.new()
	donate_gap.custom_minimum_size = Vector2(0, 4)
	support.add_child(donate_gap)
	support.add_child(_donate_button())
	col.add_child(support)


# --- Pieces ---------------------------------------------------------------------


func _column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 24)
	return col


## A section: purple Baloo heading, then its rows 10 px apart.
func _section(key: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.add_child(PlayUi.heading(key, SECTION_SIZE, PlayUi.PURPLE))
	return box


## A small label over a control, 6 px apart ("Bahasa" over the picker).
func _labelled(key: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_text(key, ROW_TEXT, PlayUi.INK))
	return box


func _text(key: String, font_size: int, color: Color) -> Label:
	var l := PlayUi.label(key, font_size, color, 700)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _pad_left(c: Control, px: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", px)
	m.size_flags_horizontal = c.size_flags_horizontal
	m.add_child(c)
	return m


## [slider, value label, row]: 110 px label, the slider, 40 px value.
func _slider_row(label_key: String, percent: int) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var name_label := _text(label_key, ROW_TEXT, PlayUi.INK)
	name_label.custom_minimum_size = Vector2(110, 0)
	row.add_child(name_label)
	var s := PlayUi.slider()
	s.value = percent
	s.custom_minimum_size = Vector2(0, 30)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.accessibility_name = tr(label_key)
	row.add_child(s)
	var value := PlayUi.label(_percent(percent), SMALL_TEXT, PlayUi.MUTED, 700, false)
	value.custom_minimum_size = Vector2(40, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	return [s, value, row]


## "Kelola akun": white, 3 px dark-purple border, 42 px high.
func _outline_button(key: String) -> Button:
	var b := Button.new()
	b.text = key
	b.custom_minimum_size = Vector2(0, 42)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", PlayUi.box(PlayUi.WHITE, PlayUi.PURPLE_DEEP, 3, 12))
	b.add_theme_stylebox_override("hover", PlayUi.box(PlayUi.TRACK, PlayUi.PURPLE_DEEP, 3, 12))
	b.add_theme_stylebox_override("pressed", PlayUi.box(PlayUi.TRACK, PlayUi.PURPLE_DEEP, 3, 12))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(12))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", ROW_TEXT)
	PlayUi.set_button_text_color(b, PlayUi.PURPLE_DEEP)
	JJUi.press_feedback(b)
	return b


## A support row: 40 px high, text left, a lilac mark right, a 2 px line under.
func _link_row(label_key: String, icon: PlayIcon.Kind, action: Callable) -> Button:
	var b := Button.new()
	b.text = label_key
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 40)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var line := PlayUi.pad(PlayUi.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0), 4, 0)
	line.border_width_bottom = 2
	line.border_color = PlayUi.TRACK
	var hover := line.duplicate() as StyleBoxFlat
	hover.bg_color = Color(PlayUi.PURPLE, 0.05)
	b.add_theme_stylebox_override("normal", line)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(4))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", ROW_TEXT)
	PlayUi.set_button_text_color(b, PlayUi.INK)
	var mark := PlayIcon.new(icon, PlayUi.FRAME)
	mark.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	mark.offset_left = -24
	mark.offset_right = -4
	mark.offset_top = 10
	mark.offset_bottom = -10
	b.add_child(mark)
	b.pressed.connect(action)
	return b


## "Donasi": burnt orange, 4 px dark-purple border and shadow, a heart.
func _donate_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = tr("UI_SET_DONATE")
	b.add_theme_stylebox_override("normal", PlayUi.box(DONATE_BG, PlayUi.PURPLE_DEEP, 4, 12, Vector2(0, 4)))
	b.add_theme_stylebox_override("hover", PlayUi.box(PlayUi.ORANGE, PlayUi.PURPLE_DEEP, 4, 12, Vector2(0, 4)))
	b.add_theme_stylebox_override("pressed", PlayUi.box(PlayUi.ORANGE, PlayUi.PURPLE_DEEP, 4, 12, Vector2(0, 1)))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(12))
	var inner := HBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 10)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heart := PlayIcon.new(PlayIcon.Kind.HEART, PlayUi.WHITE)
	heart.custom_minimum_size = Vector2(22, 22)
	heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(heart)
	var label := PlayUi.heading("UI_SET_DONATE", 18, PlayUi.WHITE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(label)
	b.add_child(inner)
	b.pressed.connect(_open_page.bind("donate", SupportPage.Kind.DONATE))
	JJUi.press_feedback(b)
	return b


# --- Actions --------------------------------------------------------------------


## Kelola Akun, over this panel. Back returns here with the name updated.
func _open_account() -> void:
	if is_instance_valid(_account):
		return
	_account = AccountScreen.new(store)
	_account.closed.connect(func() -> void:
		var nickname := store.nickname if not store.nickname.is_empty() else tr("UI_MENU_PLAYER")
		_who_name.text = nickname
		_who_name.remove_theme_font_size_override("font_size")
		_who_name.add_theme_font_size_override("font_size", SECTION_SIZE)
		PlayUi.fit_text(_who_name, 300, 14)
		_who_face.nickname = nickname
		_account.queue_free()
		_account = null)
	_account.signed_out.connect(func() -> void: account_ended.emit(false))
	_account.deleted.connect(func() -> void: account_ended.emit(true))
	_account.link_requested.connect(func() -> void: sign_in_requested.emit())
	add_child(_account)
	move_child(_toast, -1)


func _after_slider(value_label: Label, v: float) -> void:
	value_label.text = _percent(int(v))
	settings.apply_audio()
	_save_timer.start()


func _reset() -> void:
	settings.reset_to_defaults()
	settings.notify_changed()
	settings.apply_graphics(get_viewport())
	_music.set_value_no_signal(settings.music_percent)
	_music_value.text = _percent(settings.music_percent)
	_sfx.set_value_no_signal(settings.sfx_percent)
	_sfx_value.text = _percent(settings.sfx_percent)
	_vibration.set_on(settings.vibration)
	_language.select(GameSettings.LANGUAGES.find(settings.current_language()))
	_quality.select(int(settings.graphics))
	_toast.show_message(tr("UI_SET_RESET_DONE"))


## A Dukungan page (text from the database), over this panel.
func _open_page(slug: String, page_kind: SupportPage.Kind) -> void:
	if is_instance_valid(_page):
		return
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	var page := SupportPage.new(slug, page_kind, SupportContent.from_config(get_tree(), auth_config),
			settings.current_language(), null, store)
	page.closed.connect(func() -> void: _page = null)
	page.sign_in_requested.connect(func() -> void: sign_in_requested.emit())
	_page = page
	add_child(page)
	move_child(_toast, -1)


func _show_credits() -> void:
	if _credits == null:
		_credits = Control.new()
		_credits.set_anchors_preset(Control.PRESET_FULL_RECT)
		_credits.mouse_filter = Control.MOUSE_FILTER_STOP
		var veil := ColorRect.new()
		veil.color = PlayUi.DIM
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_credits.add_child(veil)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		_credits.add_child(center)
		var card := PlayUi.card()
		card.custom_minimum_size = Vector2(620, 0)
		center.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 14)
		card.add_child(col)
		col.add_child(PlayUi.heading("UI_SET_CREDITS", 32))
		col.add_child(PlayUi.label("UI_CREDITS_BODY", PlayUi.FONT_SMALL, PlayUi.MUTED, 600, true, true))
		var ok := PlayUi.button("UI_CLOSE")
		ok.pressed.connect(func() -> void: _credits.visible = false)
		col.add_child(ok)
		add_child(_credits)
		move_child(_toast, -1)
	_credits.visible = true


static func _percent(v: int) -> String:
	return "%d%%" % v
