## The menu after onboarding ("lobi pilihan main"): two big cards,
## "Main Sendiri" (practice against bots, works offline) and "Main Bareng"
## (make a room or join one by code). The profile chip and the gear open
## Settings. "Buat room" swaps the cards for the host lobby.
##
## Dev shortcuts (after "--"):
##   --menu-view=lobby|settings   open there (screenshots)
##   --menu-view=account|account-guest|account-logout|account-delete
##       Kelola Akun; all but -guest first sign in a mock Google test
##       account (@dimas_jago) in the mock server file
##   --menu-seed=<n>              fixed room code and bots
class_name MenuScreen
extends Control

const LOGO_PATH := "res://assets/images/logo/jetang_jetong_wordmark.svg"
const DEFAULT_LOBBY_CONFIG := "res://assets/data/lobby_config.tres"
const CARD_SIZE := Vector2(430, 420)
## The name in the top-right chip: its size, and the widest it may get.
const NAME_SIZE := 22
const NAME_MAX_WIDTH := 230.0

## Injected config; the default file is loaded when none is set.
@export var lobby_config: LobbyConfig
## Loops under the menu, the lobby and Settings opened from here.
@export var music: AudioStream
@export var music_volume_db: float = -6.0
## Injectable for tests; loaded from disk otherwise.
var settings: GameSettings
## Injectable for tests; user://account.cfg otherwise.
var store: AccountStore
## Injectable for tests; a [MockRoomService] otherwise.
var room_service: RoomService
## Injectable for tests; randomised otherwise.
var rng: RandomNumberGenerator

var _home: Control
## The logo and the top-right buttons; hidden while the lobby is open.
var _chrome: Control
var _lobby: LobbyHostView
var _settings_panel: SettingsPanel
var _toast: PlayToast
var _name_label: Label
var _face: PlayAvatar
var _chip: Button
var _music: AudioStreamPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	if settings == null:
		settings = GameSettings.load_and_apply(get_viewport())
	if store == null:
		store = AccountStore.new()
		store.load_from_disk()
	if lobby_config == null:
		lobby_config = load(DEFAULT_LOBBY_CONFIG)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var view := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--menu-view="):
			view = arg.get_slice("=", 1)
		elif arg.begins_with("--menu-seed="):
			rng.seed = int(arg.get_slice("=", 1))
	if room_service == null:
		room_service = MockRoomService.new(lobby_config, get_tree(), rng)
	_build()
	_start_music()
	match view:
		"lobby":
			_open_lobby()
		"settings":
			_open_settings()
		"account", "account-guest", "account-logout", "account-delete":
			_dev_account(view)


func _start_music() -> void:
	if music == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = music
	_music.bus = GameSettings.MUSIC_BUS
	_music.volume_db = LoadingScreen.SILENT_DB
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", music_volume_db, 0.8)


func _exit_tree() -> void:
	if _music:
		_music.stop()
		_music.stream = null


func _nickname() -> String:
	return store.nickname if not store.nickname.is_empty() else tr("UI_MENU_PLAYER")


func _build() -> void:
	add_child(PlayBackdrop.new())
	_chrome = Control.new()
	_chrome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chrome)

	var logo := TextureRect.new()
	logo.texture = load(LOGO_PATH)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(28, 8)
	logo.size = Vector2(300, 180)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.accessibility_name = "Jetang Jetong"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome.add_child(logo)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = 28
	bar.offset_right = -28
	bar.add_theme_constant_override("separation", 14)
	bar.add_child(_profile_chip())
	var gear := PlayUi.icon_button(PlayIcon.Kind.GEAR, "UI_SET_TITLE")
	gear.pressed.connect(_open_settings)
	bar.add_child(gear)
	_chrome.add_child(bar)

	_home = Control.new()
	_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_home)
	var cards := HBoxContainer.new()
	cards.set_anchors_preset(Control.PRESET_CENTER)
	cards.offset_left = -CARD_SIZE.x - 20
	cards.offset_right = CARD_SIZE.x + 20
	cards.offset_top = -CARD_SIZE.y * 0.5 + 40
	cards.offset_bottom = CARD_SIZE.y * 0.5 + 40
	cards.add_theme_constant_override("separation", 40)
	_home.add_child(cards)
	cards.add_child(_solo_card())
	cards.add_child(_group_card())

	_toast = PlayToast.new()
	add_child(_toast)


func _profile_chip() -> Button:
	var chip := Button.new()
	chip.custom_minimum_size = Vector2(0, PlayUi.TAP)
	chip.focus_mode = Control.FOCUS_ALL
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.accessibility_name = "%s, %s" % [_nickname(), tr("UI_SET_TITLE")]
	var normal := PlayUi.box(PlayUi.PURPLE, PlayUi.PURPLE_DEEP, 4, PlayUi.RADIUS, Vector2(0, 5))
	var hover := PlayUi.box(PlayUi.PURPLE_LIGHT, PlayUi.PURPLE_DEEP, 4, PlayUi.RADIUS, Vector2(0, 5))
	chip.add_theme_stylebox_override("normal", normal)
	chip.add_theme_stylebox_override("hover", hover)
	chip.add_theme_stylebox_override("pressed", hover)
	chip.add_theme_stylebox_override("focus", PlayUi.focus_ring())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_face = PlayAvatar.new(_nickname(), PlayUi.ORANGE)
	_face.custom_minimum_size = Vector2(36, 36)
	_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_face)
	_name_label = PlayUi.heading(_nickname(), NAME_SIZE, PlayUi.WHITE)
	_name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_name_label)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 18)
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_child(row)
	chip.add_child(margin)
	_chip = chip
	_fit_chip()
	chip.pressed.connect(_open_settings)
	JJUi.press_feedback(chip)
	return chip


func _mode_card(bg: Color, icon: PlayIcon.Kind, tag_key: String, tag_color: Color,
		title_key: String, body_key: String) -> Array:
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(bg, PlayUi.WHITE, 6, 28, Vector2(0, 14)), 32, 28))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	var top := HBoxContainer.new()
	var art := PlayIcon.new(icon)
	art.custom_minimum_size = Vector2(104, 92)
	top.add_child(art)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var tag := PlayUi.tag(tag_key, PlayUi.WHITE, tag_color, 14)
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(tag)
	col.add_child(top)
	var title := PlayUi.heading(title_key, 46, PlayUi.WHITE)
	title.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("shadow_offset_x", 0)
	col.add_child(title)
	# 20 px bold is "large text", so white on orange passes at 3:1.
	col.add_child(PlayUi.label(body_key, 20, PlayUi.WHITE, 700, true, true))
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(push)
	return [card, col]


func _solo_card() -> PanelContainer:
	var made := _mode_card(PlayUi.ORANGE, PlayIcon.Kind.SOLO, "UI_MENU_OFFLINE_OK", PlayUi.ORANGE_DARK,
			"UI_MENU_SOLO", "UI_MENU_SOLO_BODY")
	var start := PlayUi.button("UI_MENU_START", PlayUi.Kind.ON_COLOR, 60)
	UiSfxPlayer.mark(start, UiSfxPlayer.Kind.SELECT)
	start.pressed.connect(func() -> void: _toast.show_message(tr("UI_COMING_SOON")))
	made[1].add_child(start)
	return made[0]


func _group_card() -> PanelContainer:
	var range_text := tr("UI_MENU_PLAYERS_RANGE").format({"min": lobby_config.min_players, "max": lobby_config.max_players})
	var body_text := tr("UI_MENU_GROUP_BODY").format({"max": lobby_config.max_players})
	var made := _mode_card(PlayUi.PURPLE, PlayIcon.Kind.GROUP, range_text, PlayUi.PURPLE,
			"UI_MENU_GROUP", body_text)
	var create := PlayUi.button("UI_MENU_CREATE_ROOM", PlayUi.Kind.PRIMARY, 60)
	UiSfxPlayer.mark(create, UiSfxPlayer.Kind.SELECT)
	create.pressed.connect(_open_lobby)
	made[1].add_child(create)
	var join := PlayUi.button("UI_MENU_JOIN", PlayUi.Kind.ON_COLOR, 50)
	UiSfxPlayer.mark(join, UiSfxPlayer.Kind.SELECT)
	join.add_theme_font_override("font", PlayUi.text_font(700))
	join.add_theme_font_size_override("font_size", PlayUi.FONT_BODY)
	PlayUi.set_button_text_color(join, PlayUi.PURPLE)
	join.pressed.connect(func() -> void: _toast.show_message(tr("UI_COMING_SOON")))
	made[1].add_child(join)
	return made[0]


func _open_lobby() -> void:
	if _lobby:
		return
	settings.vibrate()
	_home.visible = false
	_chrome.visible = false
	_lobby = LobbyHostView.new(lobby_config, room_service, _nickname(), _toast)
	_lobby.left.connect(_close_lobby)
	_lobby.started.connect(func() -> void: _toast.show_message(tr("UI_LOBBY_STARTED_SOON")))
	add_child(_lobby)
	move_child(_toast, -1)


func _close_lobby() -> void:
	if _lobby:
		_lobby.queue_free()
		_lobby = null
	_home.visible = true
	_chrome.visible = true


func _open_settings() -> void:
	if _settings_panel:
		return
	_settings_panel = SettingsPanel.new(settings, store)
	_settings_panel.closed.connect(func() -> void:
		_settings_panel = null
		_refresh_profile())
	# A leftover guest's "Hubungkan": the same Google card as the title.
	_settings_panel.sign_in_requested.connect(func() -> void:
		_settings_panel.queue_free()
		_settings_panel = null
		_open_login())
	_settings_panel.account_ended.connect(_on_account_ended)
	add_child(_settings_panel)
	move_child(_toast, -1)


func _open_login() -> void:
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	var login := LoginDialog.new(AuthServices.make(auth_config, store, get_tree()), auth_config)
	login.signed_in.connect(func(_r: AuthResult) -> void:
		store.load_from_disk()
		_refresh_profile()
		_toast.show_message(tr("AUTH_LINKED")))
	login.notice.connect(_toast.show_message)
	add_child(login)
	move_child(_toast, -1)


func _dev_account(view: String) -> void:
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	var svc := MockAuthService.new(auth_config, store, get_tree())
	if view == "account-guest":
		svc.sign_out()
	else:
		# A first sign-in on a fresh pretend server: the name and @username
		# come from the (pretend) Google account, as they would for real.
		svc.reset_server()
		store.nickname = ""
		store.save()
		await svc.sign_in_google()
		_refresh_profile()
	_open_settings()
	_settings_panel._open_account()
	var acc := _settings_panel._account
	while acc._card == null:
		await get_tree().process_frame
	match view:
		"account-logout":
			acc._ask_sign_out()
		"account-delete":
			acc._ask_delete()


## The name chip follows renames made on Kelola Akun.
func _refresh_profile() -> void:
	_name_label.text = _nickname()
	_face.nickname = _nickname()
	_chip.accessibility_name = "%s, %s" % [_nickname(), tr("UI_SET_TITLE")]
	_fit_chip()


## A button does not size to its children; give it the row's width. A
## long name first gets smaller text, then "...", so the chip never runs
## into the gear.
func _fit_chip() -> void:
	_name_label.add_theme_font_size_override("font_size", NAME_SIZE)
	PlayUi.fit_text(_name_label, NAME_MAX_WIDTH, 15)
	# Margins 10 + 18, avatar 36, gap 12, plus the name.
	_chip.custom_minimum_size.x = 10 + 36 + 12 + _name_label.custom_minimum_size.x + 18


## Signed out: back to the menu as a guest. Deleted: start again at the name.
## Signing in is required to play, so signing out or deleting the account
## goes back to the title, where the next tap asks to sign in.
func _on_account_ended(_deleted: bool) -> void:
	FrontNav.open_title(get_tree())
	_toast.show_message(tr("UI_ACC_SIGNED_OUT"))


func _go_back(from_system: bool) -> void:
	if _settings_panel:
		_settings_panel.handle_back()
	elif _lobby:
		_lobby.handle_back()
	elif from_system:
		AppQuit.quit_gracefully(get_tree())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			AppQuit.quit_gracefully(get_tree())
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		_go_back(false)
