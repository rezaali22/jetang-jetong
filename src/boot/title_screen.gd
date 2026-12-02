## Third screen: the Jetang Jetong wordmark over the purple sky and temple
## silhouettes, an orange "Klik untuk bermain" button, and in the top
## right the language switch, the sound switch and Settings. The version
## and the studio line sit in the bottom corners.
##
## A tap on the button, or anywhere outside the corner buttons, finishes
## the screen. With [member BootConfig.require_sign_in] on, a player with
## no Google session first gets the [LoginDialog]; the game starts once
## they have signed in.
##
## Dev shortcuts (after "--"):
##   --login-reset                 sign out first
##   --login=open|failed|offline   open the sign-in card on that view
##                                 (failed and offline also make the mock
##                                 answer that way when retried)
class_name TitleScreen
extends BootScreen

const LOGO_PATH := "res://assets/images/logo/jetang_jetong_wordmark.svg"
const AUTH_CONFIG_PATH := "res://assets/data/auth_config.tres"
const PROMPT_FONT_SIZE := 30
## How long the music takes to fade out after the tap.
const MUSIC_OUT_SECONDS := 0.5

## Set by [BootSequence]; loaded from disk when null.
var settings: GameSettings
## Injectable for tests; user://account.cfg otherwise.
var store: AccountStore
## Injectable for tests; the mock or the real service per auth_config.
var auth_service: AuthService

var _leaving: bool = false
var _auth_config: AuthConfig
var _login: LoginDialog
var _dev_login: String = ""
var _prompt: Button
var _logo: TextureRect
var _blink: Tween
var _lang_id: PanelContainer
var _lang_en: PanelContainer
var _sound_icon: PlayIcon
var _sound_button: Button
var _toast: PlayToast
var _panel: SettingsPanel


func _ready() -> void:
	if settings == null:
		settings = GameSettings.load_and_apply(get_viewport())
	_auth_config = load(AUTH_CONFIG_PATH)
	if store == null:
		store = AccountStore.new()
		store.load_from_disk()
	if auth_service == null:
		auth_service = AuthServices.make(_auth_config, store, get_tree())
	_read_dev_args()
	super()
	# Added after the base class has made every child let taps through, so
	# these buttons keep their own taps.
	_build_corners()
	settings.changed.connect(_sync_corners)
	_sync_corners()
	if _has_account():
		_sync_account()


func _build() -> void:
	add_child(PlayBackdrop.new())

	var logo := TextureRect.new()
	logo.texture = load(LOGO_PATH)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Where the prototype puts it: 880x528 centred, 62 px from the top.
	logo.anchor_left = 0.156
	logo.anchor_right = 0.844
	logo.anchor_top = 0.086
	logo.anchor_bottom = 0.82
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.accessibility_name = "Jetang Jetong"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.resized.connect(func() -> void: logo.pivot_offset = logo.size * 0.5)
	add_child(logo)
	_logo = logo

	_play_audio(config.title_music, config.title_music_volume_db, true)

	modulate.a = 0.0
	logo.pivot_offset = logo.size * 0.5
	logo.scale = Vector2(1.06, 1.06)
	var intro := _eased_tween()
	intro.tween_property(self, "modulate:a", 1.0, config.fade_seconds)
	intro.parallel().tween_property(logo, "scale", Vector2.ONE, config.fade_seconds * 1.4)
	intro.tween_callback(_show_prompt)


func _build_corners() -> void:
	_prompt = Button.new()
	_prompt.text = config.title_prompt
	_prompt.focus_mode = Control.FOCUS_ALL
	_prompt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt.add_theme_font_override("font", PlayUi.display_font(800))
	_prompt.add_theme_font_size_override("font_size", PROMPT_FONT_SIZE)
	PlayUi.set_button_text_color(_prompt, PlayUi.WHITE)
	var look := PlayUi.pad(PlayUi.box(PlayUi.ORANGE_DARK, PlayUi.WHITE, 4, 18, Vector2(0, 8)), 34, 10)
	look.expand_margin_left = 4
	look.expand_margin_right = 4
	look.expand_margin_top = 4
	look.expand_margin_bottom = 4
	var hover := look.duplicate() as StyleBoxFlat
	hover.bg_color = Color("d65a0c")
	_prompt.add_theme_stylebox_override("normal", look)
	_prompt.add_theme_stylebox_override("hover", hover)
	_prompt.add_theme_stylebox_override("pressed", hover)
	_prompt.add_theme_stylebox_override("focus", PlayUi.focus_ring(22))
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.offset_top = -210
	_prompt.offset_bottom = -146
	_prompt.offset_transform_enabled = true
	_prompt.resized.connect(func() -> void: _prompt.offset_transform_pivot = _prompt.size * 0.5)
	# The title plays its own start sound ("kaget") in _begin.
	UiSfxPlayer.mark(_prompt, UiSfxPlayer.Kind.NONE)
	_prompt.pressed.connect(_begin)
	_prompt.modulate.a = 0.0
	add_child(_prompt)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = 24
	bar.offset_right = -28
	bar.add_theme_constant_override("separation", 14)
	bar.add_child(_language_button())
	_sound_button = PlayUi.icon_button(PlayIcon.Kind.SPEAKER_ON, "TITLE_SOUND")
	_sound_icon = _sound_button.get_child(0) as PlayIcon
	_sound_button.pressed.connect(_toggle_sound)
	bar.add_child(_sound_button)
	var gear := PlayUi.icon_button(PlayIcon.Kind.GEAR, "UI_SET_TITLE")
	gear.pressed.connect(_open_settings)
	bar.add_child(gear)
	add_child(bar)

	var version := PlayUi.label("v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0"),
			PlayUi.FONT_SMALL, PlayUi.ON_DARK_MUTED, 600, false)
	version.autowrap_mode = TextServer.AUTOWRAP_OFF
	version.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_left = 28
	version.offset_bottom = -20
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(version)
	var studio := PlayUi.label(config.copyright_text, PlayUi.FONT_SMALL, PlayUi.ON_DARK_MUTED, 600, false)
	studio.autowrap_mode = TextServer.AUTOWRAP_OFF
	studio.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	studio.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	studio.grow_vertical = Control.GROW_DIRECTION_BEGIN
	studio.offset_right = -28
	studio.offset_bottom = -20
	studio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(studio)

	_toast = PlayToast.new()
	add_child(_toast)


## "ID EN" with the current language on an orange pill. One tap switches.
func _language_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, PlayUi.TAP)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "TITLE_LANGUAGE"
	b.accessibility_name = tr("TITLE_LANGUAGE")
	b.add_theme_stylebox_override("normal", PlayUi.box(PlayUi.PURPLE, PlayUi.PURPLE_DEEP, 4, PlayUi.RADIUS, Vector2(0, 5)))
	b.add_theme_stylebox_override("hover", PlayUi.box(PlayUi.PURPLE_LIGHT, PlayUi.PURPLE_DEEP, 4, PlayUi.RADIUS, Vector2(0, 5)))
	b.add_theme_stylebox_override("pressed", PlayUi.box(PlayUi.PURPLE_LIGHT, PlayUi.PURPLE_DEEP, 4, PlayUi.RADIUS, Vector2(0, 2)))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring())
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lang_id = _lang_pill("ID")
	_lang_en = _lang_pill("EN")
	row.add_child(_lang_id)
	row.add_child(_lang_en)
	b.add_child(row)
	b.pressed.connect(func() -> void:
		settings.language = "en" if settings.current_language() == "id" else "id"
		settings.notify_changed())
	JJUi.press_feedback(b)
	return b


func _lang_pill(code: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := PlayUi.heading(code, 20, PlayUi.WHITE)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


func _sync_corners() -> void:
	var lang := settings.current_language()
	for pair in [[_lang_id, "id"], [_lang_en, "en"]]:
		var on: bool = lang == pair[1]
		var pill: PanelContainer = pair[0]
		pill.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.ORANGE if on else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 8), 7, 0))
		pill.modulate.a = 1.0 if on else 0.7
	_sound_icon.kind = PlayIcon.Kind.SPEAKER_OFF if settings.muted else PlayIcon.Kind.SPEAKER_ON
	_sound_button.accessibility_name = tr("TITLE_SOUND_OFF" if settings.muted else "TITLE_SOUND")


func _toggle_sound() -> void:
	settings.muted = not settings.muted
	settings.notify_changed()
	_toast.show_message(tr("TITLE_MUTED" if settings.muted else "TITLE_UNMUTED"))


func _open_settings() -> void:
	if _panel or _leaving or _login:
		return
	_panel = SettingsPanel.new(settings, store)
	_panel.closed.connect(func() -> void: _panel = null)
	_panel.sign_in_requested.connect(func() -> void:
		_close_panel()
		_open_login())
	# Signed out or deleted: stay here; the next tap asks to sign in again.
	_panel.account_ended.connect(func(deleted: bool) -> void:
		_close_panel()
		_toast.show_message(tr("AUTH_DELETED" if deleted else "UI_ACC_SIGNED_OUT")))
	add_child(_panel)
	move_child(_toast, -1)


func _close_panel() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null


## True when the game may start: sign-in is off, or a Google session the
## backend can use is saved. A leftover guest session, or a test-build mock
## session on a phone with the real backend, does not count.
func _has_account() -> bool:
	if not config.require_sign_in:
		return true
	return AuthServices.has_session(auth_service, store)


## On launch, in the background: a fresh token, and the account's name and
## @username brought to this phone (or made, if a past sign-in could not).
## A refused session is cleared, so the next tap asks to sign in again.
func _sync_account() -> void:
	await auth_service.restore_session()


func _open_login(view: LoginDialog.View = LoginDialog.View.SIGN_IN) -> void:
	if _login or _leaving:
		return
	_login = LoginDialog.new(auth_service, _auth_config, view)
	_login.signed_in.connect(func(_r: AuthResult) -> void:
		_login = null
		_start_game())
	_login.dismissed.connect(func() -> void: _login = null)
	_login.notice.connect(_toast.show_message)
	add_child(_login)
	move_child(_toast, -1)


func _read_dev_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--login-reset":
			store.clear_session()
		elif arg.begins_with("--login="):
			_dev_login = arg.get_slice("=", 1)
	if auth_service is MockAuthService:
		var mock := auth_service as MockAuthService
		mock.offline = _dev_login == "offline"
		mock.google_cancels = _dev_login == "failed"


func _show_prompt() -> void:
	var t := create_tween()
	t.tween_property(_prompt, "modulate:a", 1.0, config.fade_seconds * 0.6)
	t.tween_callback(_start_pulse)
	if not _dev_login.is_empty():
		var views := {"failed": LoginDialog.View.FAILED, "offline": LoginDialog.View.OFFLINE}
		t.tween_callback(_open_login.bind(views.get(_dev_login, LoginDialog.View.SIGN_IN)))


## A slow grow-and-settle, so the button invites a tap without blinking.
func _start_pulse() -> void:
	if JJUi.reduce_motion():
		return
	var half := config.title_prompt_blink_seconds * 0.5
	_blink = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blink.tween_property(_prompt, "offset_transform_scale", Vector2(1.05, 1.05), half)
	_blink.tween_property(_prompt, "offset_transform_scale", Vector2.ONE, half)


func _gui_input(event: InputEvent) -> void:
	if _is_tap(event) and _panel == null and _login == null:
		accept_event()
		_begin()


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null and _login == null and event.is_action_pressed("ui_accept"):
		accept_event()
		_begin()


## The player tapped to play: ask them to sign in first if they have not.
func _begin() -> void:
	if _leaving or _login or not _past_skip_guard():
		return
	if not _has_account():
		_open_login()
		return
	_start_game()


func _start_game() -> void:
	if _leaving:
		return
	_leaving = true
	if _blink:
		_blink.kill()
	settings.vibrate()
	# The "kaget" sound plays, the logo jolts, the button pops and the
	# music fades; hand over once the sound has finished.
	var sfx_seconds := _play_sfx(config.title_start_sound, config.title_start_sound_volume_db)
	var jolt := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	jolt.tween_property(_logo, "scale", Vector2(1.14, 1.14), 0.07)
	jolt.tween_property(_logo, "scale", Vector2.ONE, 0.35)
	var shake := create_tween()
	for angle in [-0.05, 0.05, -0.03, 0.0]:
		shake.tween_property(_logo, "rotation", angle, 0.05)
	var pop := create_tween()
	pop.tween_property(_prompt, "offset_transform_scale", Vector2(1.1, 1.1), 0.08)
	pop.tween_property(_prompt, "offset_transform_scale", Vector2.ONE, 0.08)
	pop.tween_interval(maxf(MUSIC_OUT_SECONDS, sfx_seconds) - 0.16)
	if _audio:
		var out := create_tween()
		out.tween_property(_audio, "volume_db", SILENT_DB, MUSIC_OUT_SECONDS)
	pop.tween_callback(_finish)
