## The menu after onboarding ("lobi pilihan main"): three mode cards in a
## [ModeCarousel], "Main Sendiri" (practise each minigame alone, works
## offline), "Lawan Bot" (a match against bots, works offline) and "Main
## Bareng" (make a room or join one by code), under a night-market tent
## ([MenuBackdrop]). The profile chip and the gear
## open Settings.
##
## Where each card goes:
##   Main Sendiri  -> "Pilih minigame" ([MinigameSelectView]) -> the round ([MinigameRoundView])
##   Lawan Bot     -> difficulty, bots and rounds ([BotSetupView]) -> "Pilih minigame" -> the round
##   Buat room     -> a new room's lobby ([LobbyView])
##   Gabung        -> the room-code card ([RoomInputDialog]) -> that room's lobby
## Signed in with a real account, rooms are shared online
## ([SupabaseRoomService]) and invites from friends pop up on the menu
## ([InviteBanner]); otherwise rooms are bots on this phone ([MockRoomService]).
##
## Dev shortcuts (after "--"):
##   --menu-card=<n>              card n (0-2) in front (screenshots)
##   --menu-view=lobby|lobby-guest|settings|feedback|pick|pick-bot|bots|join|invite
##       open there (screenshots); "invite" shows a sample invite banner
##   --menu-view=round|round-bot|round-play|round-result
##       the round for the --menu-pick minigame: solo intro, bot intro,
##       mid-race against the bot, the result against the bot
##   --menu-pick=<minigame id>    marked on the picker (screenshots)
##   --menu-view=account|account-guest|account-logout|account-delete
##       Kelola Akun; all but -guest first sign in a mock Google test
##       account (@dimas_jago) in the mock server file
##   --menu-rooms=mock            bots on this phone even when signed in
##   --menu-seed=<n>              fixed room code and bots
class_name MenuScreen
extends Control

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
## Injectable for tests; else [SupabaseRoomService] when signed in with a
## real account, [MockRoomService] otherwise.
var room_service: RoomService
## The minigames; loaded from [constant MinigameCatalog.DEFAULT_PATH] when unset.
var catalog: MinigameCatalog
## "Lawan Bot" choices; loaded from [constant BotConfig.DEFAULT_PATH] when unset.
var bot_config: BotConfig
## The stand-in round's numbers; loaded from
## [constant MinigameRoundConfig.DEFAULT_PATH] when unset.
var round_config: MinigameRoundConfig
## Injectable for tests; randomised otherwise.
var rng: RandomNumberGenerator

var _home: Control
## The night-market tent behind the cards, shown with them.
var _tent: MenuBackdrop
var _carousel: ModeCarousel
var _login: LoginDialog
## The top-right buttons; hidden while the lobby is open.
var _chrome: Control
var _lobby: LobbyView
var _picker: MinigameSelectView
## The Lawan Bot choice the open picker plays with; null for Main Sendiri.
var _picker_bot: BotMatchSetup
var _picker_chip := ""
var _round: MinigameRoundView
var _bot_setup: BotSetupView
## The "Lawan Bot" choices, kept while the menu is open.
var _bot_choice: BotMatchSetup
## The last minigame picked, marked when the picker opens again.
var _last_minigame := ""
## The room-code or invite card on screen.
var _dialog: RoomInputDialog
var _invite_banner: InviteBanner
var _invite_timer: Timer
## Invites already shown (answered or dismissed), by id.
var _seen_invites := {}
var _settings_panel: SettingsPanel
var _toast: PlayToast
var _name_label: Label
var _face: PlayAvatar
var _chip: Button
var _music: AudioStreamPlayer
## True while a room is being made (a second tap waits).
var _carousel_busy := false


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
	if catalog == null:
		catalog = load(MinigameCatalog.DEFAULT_PATH)
	if bot_config == null:
		bot_config = load(BotConfig.DEFAULT_PATH)
	if round_config == null:
		round_config = load(MinigameRoundConfig.DEFAULT_PATH)
	_bot_choice = BotMatchSetup.from_config(bot_config)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var view := ""
	var front_card := 0
	var mock_rooms := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--menu-view="):
			view = arg.get_slice("=", 1)
		elif arg.begins_with("--menu-card="):
			front_card = int(arg.get_slice("=", 1))
		elif arg.begins_with("--menu-seed="):
			rng.seed = int(arg.get_slice("=", 1))
		elif arg == "--menu-rooms=mock":
			mock_rooms = true
		elif arg.begins_with("--menu-pick="):
			_last_minigame = arg.get_slice("=", 1)
	if room_service == null:
		room_service = _make_room_service(mock_rooms or not view.is_empty())
	_build()
	_carousel.show_card(front_card, false)
	_start_music()
	_start_invite_checks()
	match view:
		"lobby":
			_open_lobby()
		"lobby-guest":
			_join_code(LobbyRules.make_code(rng, lobby_config.code_alphabet, lobby_config.code_length))
		"settings":
			_open_settings()
		"feedback":
			_open_settings()
			_settings_panel._open_page.call_deferred("feedback", SupportPage.Kind.FEEDBACK)
		"pick":
			_open_picker(tr("UI_MENU_SOLO"))
		"pick-bot":
			_open_bot_setup()
			_open_picker(BotSetupView.chip_text(_bot_choice), _bot_choice)
		"round":
			_open_picker(tr("UI_MENU_SOLO"))
			_on_minigame_chosen(_dev_minigame())
		"round-bot", "round-play", "round-result":
			_open_bot_setup()
			_open_picker(BotSetupView.chip_text(_bot_choice), _bot_choice)
			_on_minigame_chosen(_dev_minigame())
			if view != "round-bot":
				_round.show_demo(view.get_slice("-", 1))
		"bots":
			_open_bot_setup()
		"join":
			_open_join()
		"invite":
			_show_invite({"id": "demo", "code": "7K3Q", "from_nickname": "Sari", "from_username": "sari_22"})
		"account", "account-guest", "account-logout", "account-delete":
			_dev_account(view)


## Real rooms for a real account; bots on this phone for the mock sign-in,
## a guest, or [param force_mock] (dev views and screenshots).
func _make_room_service(force_mock: bool) -> RoomService:
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	if force_mock or auth_config.use_mock or not AuthServices.store_has_session(auth_config, store):
		return MockRoomService.new(lobby_config, get_tree(), rng)
	return SupabaseRoomService.new(lobby_config, SupabaseAuthService.new(auth_config, store, get_tree()), get_tree())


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
	# The lobby keeps the plain sky; the cards stand under the tent.
	add_child(PlayBackdrop.new())
	_tent = MenuBackdrop.new()
	add_child(_tent)
	_chrome = Control.new()
	_chrome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chrome)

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
	_carousel = ModeCarousel.new(CARD_SIZE)
	_carousel.anchor_left = 0.0
	_carousel.anchor_right = 1.0
	_carousel.anchor_top = 0.5
	_carousel.anchor_bottom = 0.5
	_carousel.offset_top = -CARD_SIZE.y * 0.5 + 40
	_carousel.offset_bottom = _carousel.offset_top + _carousel.custom_minimum_size.y
	_home.add_child(_carousel)
	_carousel.add_card(_solo_card(), tr("UI_MENU_SOLO"))
	_carousel.add_card(_bot_card(), tr("UI_MENU_BOT"))
	_carousel.add_card(_group_card(), tr("UI_MENU_GROUP"))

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
	if not tag_key.is_empty():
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
	var made := _mode_card(PlayUi.ORANGE, PlayIcon.Kind.SOLO, "", PlayUi.ORANGE_DARK,
			"UI_MENU_SOLO", "UI_MENU_SOLO_BODY")
	var start := PlayUi.button("UI_MENU_START", PlayUi.Kind.ON_COLOR, 60)
	UiSfxPlayer.mark(start, UiSfxPlayer.Kind.SELECT)
	start.pressed.connect(_on_card_press.bind(func() -> void: _open_picker(tr("UI_MENU_SOLO"))))
	made[1].add_child(start)
	return made[0]


func _bot_card() -> PanelContainer:
	var made := _mode_card(PlayUi.TEAL_DARK, PlayIcon.Kind.BOT, "", PlayUi.TEAL_DARK,
			"UI_MENU_BOT", "UI_MENU_BOT_BODY")
	var start := PlayUi.button("UI_MENU_START", PlayUi.Kind.ON_COLOR, 60)
	UiSfxPlayer.mark(start, UiSfxPlayer.Kind.SELECT)
	PlayUi.set_button_text_color(start, PlayUi.TEAL_DARK)
	start.pressed.connect(_on_card_press.bind(_open_bot_setup))
	made[1].add_child(start)
	return made[0]


## Runs [param action] unless the press only ended a swipe of the cards.
func _on_card_press(action: Callable) -> void:
	if _carousel.accepts_press():
		action.call()


func _group_card() -> PanelContainer:
	var range_text := tr("UI_MENU_PLAYERS_RANGE").format({"min": lobby_config.min_players, "max": lobby_config.max_players})
	var body_text := tr("UI_MENU_GROUP_BODY").format({"max": lobby_config.max_players})
	var made := _mode_card(PlayUi.PURPLE, PlayIcon.Kind.GROUP, range_text, PlayUi.PURPLE,
			"UI_MENU_GROUP", body_text)
	var create := PlayUi.button("UI_MENU_CREATE_ROOM", PlayUi.Kind.PRIMARY, 60)
	UiSfxPlayer.mark(create, UiSfxPlayer.Kind.SELECT)
	create.pressed.connect(_on_card_press.bind(_open_lobby))
	made[1].add_child(create)
	var join := PlayUi.button("UI_MENU_JOIN", PlayUi.Kind.ON_COLOR, 50)
	UiSfxPlayer.mark(join, UiSfxPlayer.Kind.SELECT)
	join.add_theme_font_override("font", PlayUi.text_font(700))
	join.add_theme_font_size_override("font_size", PlayUi.FONT_BODY)
	PlayUi.set_button_text_color(join, PlayUi.PURPLE)
	join.pressed.connect(_on_card_press.bind(_open_join))
	made[1].add_child(join)
	return made[0]


## Hides the cards, the tent and the top bar under a full-screen page.
func _cover_home() -> void:
	_home.visible = false
	_tent.visible = false
	_chrome.visible = false
	_drop_invite_banner()


## Back to the cards (nothing else open).
func _uncover_home() -> void:
	_home.visible = true
	_tent.visible = true
	_chrome.visible = true


func _on_top(node: Node) -> void:
	add_child(node)
	move_child(_toast, -1)


## "Pilih minigame" with [param chip] as its mode pill; [param bot] is the
## Lawan Bot choice, or null for Main Sendiri.
func _open_picker(chip: String, bot: BotMatchSetup = null) -> void:
	if _picker:
		return
	_cover_home()
	if _bot_setup:
		_bot_setup.visible = false
	_picker_chip = chip
	_picker_bot = bot
	_picker = MinigameSelectView.new(catalog, chip, _last_minigame)
	_picker.chosen.connect(_on_minigame_chosen)
	_picker.back.connect(_close_picker)
	_on_top(_picker)


func _close_picker() -> void:
	if _picker:
		_picker.queue_free()
		_picker = null
	if _bot_setup:
		_bot_setup.visible = true
	else:
		_uncover_home()


## Opens the round for minigame [param id] over the picker. Until each
## minigame is built, the round is the tap-race stand-in.
func _on_minigame_chosen(id: String) -> void:
	if _round or not _picker:
		return
	_last_minigame = id
	settings.vibrate()
	_picker.visible = false
	_round = MinigameRoundView.new(catalog, round_config, id, _picker_chip, _nickname(), _picker_bot, bot_config)
	_round.left.connect(_close_round)
	_on_top(_round)


## Back from the round to the picker, with the minigame just played marked.
func _close_round() -> void:
	if _round:
		_round.queue_free()
		_round = null
	if _picker:
		_picker.visible = true
		_picker.select(catalog.ids.find(_last_minigame))


## The minigame for the round dev views: --menu-pick, else the first.
func _dev_minigame() -> String:
	return _last_minigame if catalog.ids.has(_last_minigame) else catalog.ids[0]


func _open_bot_setup() -> void:
	if _bot_setup:
		return
	_cover_home()
	_bot_setup = BotSetupView.new(bot_config, _bot_choice)
	_bot_setup.back.connect(_close_bot_setup)
	_bot_setup.pick_requested.connect(func(s: BotMatchSetup) -> void: _open_picker(BotSetupView.chip_text(s), s))
	_on_top(_bot_setup)


func _close_bot_setup() -> void:
	if _bot_setup:
		_bot_setup.queue_free()
		_bot_setup = null
	_uncover_home()


## "Buat room": makes the room (online, this waits for the server), then
## shows its lobby.
func _open_lobby() -> void:
	if _lobby or _carousel_busy:
		return
	_carousel_busy = true
	settings.vibrate()
	if not room_service.is_mock():
		_toast.show_message(tr("UI_LOBBY_CREATING"))
	var r: RoomResult = await room_service.create_room(_nickname())
	_carousel_busy = false
	if not r.ok():
		_toast.show_message(tr(r.message_key()))
		return
	_show_lobby()


func _show_lobby() -> void:
	if _lobby:
		return
	_cover_home()
	_lobby = LobbyView.new(lobby_config, room_service, _toast)
	_lobby.left.connect(_close_lobby)
	_lobby.closed.connect(func(reason: RoomResult.Status) -> void:
		_close_lobby()
		_toast.show_message(tr(_closed_message(reason))))
	_lobby.started.connect(func() -> void: _toast.show_message(tr("UI_LOBBY_STARTED_SOON")))
	_lobby.invite_requested.connect(_open_invite)
	_on_top(_lobby)


func _close_lobby() -> void:
	if _lobby:
		_lobby.queue_free()
		_lobby = null
	if _dialog:
		_dialog.queue_free()
		_dialog = null
	_uncover_home()


static func _closed_message(reason: RoomResult.Status) -> String:
	match reason:
		RoomResult.Status.OFFLINE:
			return "UI_LOBBY_LOST"
		RoomResult.Status.NOT_FOUND:
			return "UI_LOBBY_REMOVED"
	return "UI_LOBBY_CLOSED"


## "Gabung pakai kode": the room-code card.
func _open_join() -> void:
	if _dialog:
		return
	_dialog = RoomInputDialog.code_entry(lobby_config)
	_dialog.submitted.connect(_join_code)
	_dialog.dismissed.connect(func() -> void:
		_dialog = null
		_sync_carousel())
	_on_top(_dialog)
	_sync_carousel()


func _join_code(code: String) -> void:
	if _dialog:
		_dialog.set_busy(true)
	var r: RoomResult = await room_service.join_room(code, _nickname())
	if not r.ok():
		if _dialog:
			_dialog.show_error(tr(r.message_key()))
		else:
			_toast.show_message(tr(r.message_key()))
		return
	if _dialog:
		_dialog.close()
		_dialog = null
	_sync_carousel()
	_show_lobby()


## "Undang" in an online lobby: send an invite to a @username.
func _open_invite() -> void:
	if _dialog:
		return
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	_dialog = RoomInputDialog.username_entry(auth_config.username_min, auth_config.username_max)
	_dialog.submitted.connect(func(username: String) -> void:
		_dialog.set_busy(true)
		var r: RoomResult = await room_service.invite(username)
		if _dialog == null:
			return
		if not r.ok():
			_dialog.show_error(tr(r.message_key()))
			return
		var d: Dictionary = r.data if r.data is Dictionary else {}
		_dialog.close()
		_dialog = null
		_toast.show_message(tr("UI_INVITE_SENT").format({"name": str(d.get("nickname", "@" + username))})))
	_dialog.dismissed.connect(func() -> void: _dialog = null)
	_on_top(_dialog)


## Asks the server for invites every few seconds while the cards show.
func _start_invite_checks() -> void:
	if not room_service.can_invite_accounts():
		return
	_invite_timer = Timer.new()
	_invite_timer.wait_time = lobby_config.invite_poll_seconds
	_invite_timer.timeout.connect(_check_invites)
	add_child(_invite_timer)
	_invite_timer.start()
	# Deferred: the request adds a node to the root, which is still busy
	# adding this screen when the screen's _ready runs.
	_check_invites.call_deferred()


func _check_invites() -> void:
	if not _home.visible or _invite_banner or _dialog or _settings_panel or _login or _carousel_busy:
		return
	var r: RoomResult = await room_service.fetch_invites()
	if r.status == RoomResult.Status.NOT_DEPLOYED and _invite_timer:
		# The server has no rooms yet; asking again every few seconds won't help.
		_invite_timer.stop()
		return
	if not r.ok() or not _home.visible or _invite_banner or _dialog:
		return
	for invite: Variant in r.data:
		if invite is Dictionary and not _seen_invites.has(str(invite.get("id", ""))):
			_show_invite(invite)
			return


func _show_invite(invite: Dictionary) -> void:
	_drop_invite_banner()
	_seen_invites[str(invite.get("id", ""))] = true
	_invite_banner = InviteBanner.new(invite)
	_invite_banner.answered.connect(_on_invite_answered)
	_on_top(_invite_banner)


func _on_invite_answered(invite_id: String, accept: bool) -> void:
	if room_service.is_mock():
		_drop_invite_banner()
		if accept:
			_join_code(LobbyRules.make_code(rng, lobby_config.code_alphabet, lobby_config.code_length))
		return
	_invite_banner.set_busy(true)
	var r: RoomResult = await room_service.respond_invite(invite_id, accept)
	_drop_invite_banner()
	if not accept:
		return
	if r.ok():
		_show_lobby()
	else:
		_toast.show_message(tr(r.message_key()))


func _drop_invite_banner() -> void:
	if _invite_banner:
		_invite_banner.queue_free()
		_invite_banner = null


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
	var panel := _settings_panel
	panel.tree_exited.connect(func() -> void:
		if _settings_panel == panel:
			_settings_panel = null
		_sync_carousel())
	add_child(_settings_panel)
	move_child(_toast, -1)
	_sync_carousel()


func _open_login() -> void:
	var auth_config: AuthConfig = load(AccountScreen.DEFAULT_CONFIG)
	var login := LoginDialog.new(AuthServices.make(auth_config, store, get_tree()), auth_config)
	login.signed_in.connect(func(_r: AuthResult) -> void:
		store.load_from_disk()
		_refresh_profile()
		_toast.show_message(tr("AUTH_LINKED")))
	login.notice.connect(_toast.show_message)
	_login = login
	login.tree_exited.connect(func() -> void:
		if _login == login:
			_login = null
		_sync_carousel())
	add_child(login)
	move_child(_toast, -1)
	_sync_carousel()


## The cards ignore swipes, the wheel and arrow keys under Settings, the
## sign-in card or the room-code card.
func _sync_carousel() -> void:
	_carousel.enabled = _settings_panel == null and _login == null and (_dialog == null or not is_instance_valid(_dialog))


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
	elif _dialog and is_instance_valid(_dialog):
		_dialog.handle_back()
		_sync_carousel()
	elif _lobby:
		_lobby.handle_back()
	elif _round:
		_round.handle_back()
	elif _picker:
		_picker.handle_back()
	elif _bot_setup:
		_bot_setup.handle_back()
	elif _invite_banner:
		_drop_invite_banner()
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
