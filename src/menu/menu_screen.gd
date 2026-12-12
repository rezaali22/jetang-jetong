## The menu after onboarding ("lobi pilihan main"): three mode tickets
## ([MenuTicket]) in a [ModeCarousel], "Main Sendiri" (practise each minigame alone, works
## offline), "Lawan Bot" (a match against bots, works offline) and "Main
## Bareng" (make a room or join one by code), under a night-market tent
## ([MenuBackdrop]). The profile chip and the gear
## open Settings.
##
## Where each card goes:
##   Main Sendiri  -> "Pilih karakter" ([CharSelectView]) -> "Pilih minigame"
##                    ([MinigameSelectView]) -> the round
##   Lawan Bot     -> pick the bot ([BotSetupView]) -> "Pilih karakter"
##                    -> the VS splash ([BotVsView]) -> "Pilih minigame" -> the round
##   the round     -> the minigame's description slammed in under its name
##                    ([MinigameTitleIntro], text from [MinigameIntroTexts])
##                    -> "GET READY!" ([GetReadyView]) -> READY? GO!
##                    ([MinigameRoundView]); Back from the first two returns
##                    to the picker
## The character picked is kept only while the menu is open (it marks the
## next "Pilih karakter" and shows on the VS splash); it is not saved.
##   Buat room     -> a new room's lobby ([LobbyView])
##   Gabung        -> the room-code card ([RoomInputDialog]) -> that room's lobby
## Signed in with a real account, rooms are shared online
## ([SupabaseRoomService]) and invites from friends pop up on the menu
## ([InviteBanner]); otherwise rooms are bots on this phone ([MockRoomService]).
##
## Dev shortcuts (after "--"):
##   --menu-card=<n>              card n (0-2) in front (screenshots)
##   --menu-view=lobby|lobby-guest|settings|feedback|pick|pick-bot|bots|bots-vs|chars|chars-bot|join|invite
##       open there (screenshots); "invite" shows a sample invite banner;
##       "bots-vs" is the VS splash, held until tapped; "chars" is "Pilih
##       karakter" for Main Sendiri, "chars-bot" for Lawan Bot
##   --menu-char=<character id>   the character picked (screenshots)
##   --menu-bot=<difficulty id>   the bot picked on "Lawan Bot" (screenshots)
##   --menu-view=tear             the front ticket's stub tears off (and
##       comes back), nothing opens (screenshots of the animation)
##   --menu-view=round|round-bot|round-play|round-runout|round-result
##       the round for the --menu-pick minigame, past the title intro and
##       Get Ready: solo "READY?", bot "READY?", mid-race against the bot,
##       "RUN OUT!", the result against the bot
##   --menu-view=cekih|cekih-play|cekih-right|cekih-wrong|cekih-runout|cekih-result
##       CEKIH with P1-P4 and two bots, playing itself: the 3-2-1, then held
##       mid-round, on a right answer, on a wrong one, on "RUN OUT!", or on
##       the results
##   --menu-view=cekih-how        CEKIH's how-to-play card, held
##   --menu-view=meledak|meledak-play|meledak-sudden|meledak-runout|meledak-result
##       MELEDAK Main Sendiri (P1 + ghosts): its 3-2-1, or playing itself
##       and held a moment in, in sudden death, on "RUN OUT!", or on the
##       score screen;
##       with --menu-bot, Lawan Bot instead (P1 + ghosts + one bot at that level)
##   --menu-view=meledak-how      MELEDAK's how-to-play card, held (Lawan
##       Bot's wording with --menu-bot)
##   --menu-view=totem|totem-play|totem-wrong|totem-finish|totem-stop|totem-result
##       TOTEM Main Sendiri (P1 alone; with --menu-bot, Lawan Bot: one bot
##       at that level): its 3-2-1, or playing itself (P1 too) and held a
##       moment in, on a wrong press, on the first finish, on "RUN OUT!", or on
##       the results
##   --menu-seats=<2..8>          TOTEM with that many seats, bots standing
##       in for the other players (the multiplayer layout)
##   --menu-view=totem-how        TOTEM's how-to-play card, held
##   --menu-pick=<minigame id>    marked on the picker (screenshots)
##   --menu-view=intro-maze|intro-bomb|ready-1|ready-2|ready-3
##       the title intro for the --menu-pick minigame in one look (it runs
##       on into Get Ready and the round), or one Get Ready screen, held
##   --menu-hold=<seconds>        the intro freezes this far in (screenshots)
##   --menu-view=account|account-guest|account-logout|account-delete
##       Kelola Akun; all but -guest first sign in a mock Google test
##       account (@dimas_jago) in the mock server file
##   --menu-rooms=mock            bots on this phone even when signed in
##   --menu-seed=<n>              fixed room code and bots
class_name MenuScreen
extends Control

const DEFAULT_LOBBY_CONFIG := "res://assets/data/lobby_config.tres"
const CARD_SIZE := MenuTicket.SIZE
## Ticket colours (fill, then text and button text), from the prototype.
const TICKET_SOLO := Color("f06f0e")
const TICKET_SOLO_DARK := Color("c2510a")
const TICKET_BOT := Color("13897d")
const TICKET_BOT_DARK := Color("0b5e55")
const TICKET_GROUP := Color("7b2cbf")
const TICKET_GROUP_DARK := Color("55208c")
## The name in the top-right chip: its size, and the widest it may get.
const NAME_SIZE := 22
const NAME_MAX_WIDTH := 230.0
## Changing screens dips through the sky: the old one fades out first
## ([constant SCREEN_OUT_TIME]), then the new one fades in, rising
## [constant PAGE_RISE] px ([constant SCREEN_IN_TIME]), so two busy
## screens never show through each other.
const SCREEN_OUT_TIME := 0.14
const SCREEN_IN_TIME := 0.22
const PAGE_RISE := 18.0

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
## "Pilih karakter" choices; loaded from [constant CharSelectConfig.DEFAULT_PATH] when unset.
var char_config: CharSelectConfig
## The stand-in round's numbers; loaded from
## [constant MinigameRoundConfig.DEFAULT_PATH] when unset.
var round_config: MinigameRoundConfig
## The title intro and Get Ready; loaded from
## [constant MinigameIntroConfig.DEFAULT_PATH] when unset.
var intro_config: MinigameIntroConfig
## The minigames' names and short intro descriptions (database, kept on the phone).
var intro_texts: MinigameIntroTexts
## CEKIH's numbers, sounds and pictures; loaded from
## [constant CekihConfig.DEFAULT_PATH] when unset.
var cekih_config: CekihConfig
## MELEDAK's numbers and sounds; loaded from
## [constant MeledakConfig.DEFAULT_PATH] when unset.
var meledak_config: MeledakConfig
## TOTEM's numbers, sounds and pictures; loaded from
## [constant TotemConfig.DEFAULT_PATH] when unset.
var totem_config: TotemConfig
## Injectable for tests; randomised otherwise.
var rng: RandomNumberGenerator

var _home: Control
## The night-market tent behind the cards, shown with them.
var _tent: MenuBackdrop
## The plain sky under every page; hidden while the tent covers it.
var _sky: PlayBackdrop
## The menu fading out or in as a page comes or goes.
var _home_fade: Tween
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
## CEKIH, the first real minigame, in place of the stand-in round.
var _cekih: CekihView
## MELEDAK (3D, under the HUD): covers the menu like CEKIH.
var _meledak: MeledakView
## MELEDAK's how-to-play card, between its title intro and Get Ready.
var _tutorial: MeledakTutorial
## CEKIH's how-to-play card, between its title intro and Get Ready.
var _cekih_how: CekihTutorial
## TOTEM (containers on cargo ships): covers the menu like CEKIH.
var _totem: TotemView
## Dev: TOTEM with this many seats, bots for the others (0: the mode's own field).
var _dev_seats := 0
## TOTEM's how-to-play card, between its title intro and Get Ready.
var _totem_how: TotemTutorial
## The pages under CEKIH, hidden and stopped while it covers them, with the
## process mode each had: { CanvasItem: ProcessMode }.
var _under_cekih := {}
## The minigame's name slammed in, then "GET READY!", before the round.
var _title_intro: MinigameTitleIntro
var _get_ready: GetReadyView
var _music_fade: Tween
var _bot_setup: BotSetupView
## The VS splash between "Lawan Bot" and the picker.
var _vs: BotVsView
## "Pilih karakter", before the picker (Main Sendiri) or the VS splash.
var _char_select: CharSelectView
## The character picked this session ("" until the first pick).
var _character := ""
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
	# Off the main thread now, so opening "Pilih minigame" does not stall.
	catalog.preload_art()
	if bot_config == null:
		bot_config = load(BotConfig.DEFAULT_PATH)
	if char_config == null:
		char_config = load(CharSelectConfig.DEFAULT_PATH)
	if round_config == null:
		round_config = load(MinigameRoundConfig.DEFAULT_PATH)
	if intro_config == null:
		intro_config = load(MinigameIntroConfig.DEFAULT_PATH)
	if intro_texts == null:
		intro_texts = MinigameIntroTexts.from_config(get_tree(), load(AccountScreen.DEFAULT_CONFIG))
		# In the background: the copy saved last time is used until it answers.
		# Deferred: its request joins the tree root, which is still busy
		# adding children while this scene is the first one to load.
		intro_texts.fetch_all.call_deferred()
	catalog.name_lookup = intro_texts.name_for
	if cekih_config == null:
		cekih_config = load(CekihConfig.DEFAULT_PATH)
	if meledak_config == null:
		meledak_config = load(MeledakConfig.DEFAULT_PATH)
	if totem_config == null:
		totem_config = load(TotemConfig.DEFAULT_PATH)
	_bot_choice = BotMatchSetup.from_config(bot_config)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var view := ""
	var front_card := 0
	var mock_rooms := false
	var hold_at := -1.0
	var dev_bot := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--menu-view="):
			view = arg.get_slice("=", 1)
		elif arg.begins_with("--menu-card="):
			front_card = int(arg.get_slice("=", 1))
		elif arg.begins_with("--menu-seed="):
			rng.seed = int(arg.get_slice("=", 1))
		elif arg == "--menu-rooms=mock":
			mock_rooms = true
		elif arg.begins_with("--menu-hold="):
			hold_at = float(arg.get_slice("=", 1))
		elif arg.begins_with("--menu-pick="):
			_last_minigame = arg.get_slice("=", 1)
		elif arg.begins_with("--menu-bot="):
			var bot_id := arg.get_slice("=", 1)
			if bot_config.difficulty_ids.has(bot_id):
				_bot_choice.difficulty = bot_id
				dev_bot = true
		elif arg.begins_with("--menu-seats="):
			_dev_seats = clampi(int(arg.get_slice("=", 1)), 0, 8)
		elif arg.begins_with("--menu-char="):
			var char_id := arg.get_slice("=", 1)
			if char_config.ids.has(char_id):
				_character = char_id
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
			_picker.visible = false
			_open_round(_dev_minigame())
		"round-bot", "round-play", "round-runout", "round-result":
			_open_bot_setup()
			_open_picker(BotSetupView.chip_text(_bot_choice), _bot_choice)
			_picker.visible = false
			_open_round(_dev_minigame())
			if view != "round-bot" and _round:
				_round.show_demo(view.get_slice("-", 1))
		"cekih", "cekih-play", "cekih-right", "cekih-wrong", "cekih-runout", "cekih-result":
			_open_picker(tr("UI_MENU_SOLO"))
			_picker.visible = false
			_last_minigame = CekihView.MINIGAME_ID
			_open_cekih(CekihServer.with_field(cekih_config, 4, 2, 1, rng))
			if view != "cekih":
				_cekih.show_demo.call_deferred(view.get_slice("-", 1), rng.randi())
		"cekih-how":
			_open_picker(tr("UI_MENU_SOLO"))
			_picker.visible = false
			_fade_music(false)
			_open_cekih_how(CekihView.MINIGAME_ID)
			_cekih_how.hold = true
		"meledak", "meledak-play", "meledak-sudden", "meledak-runout", "meledak-result":
			_open_meledak_picker(dev_bot)
			_picker.visible = false
			_last_minigame = MeledakView.MINIGAME_ID
			_open_meledak()
			if view != "meledak":
				_meledak.show_demo.call_deferred(view.get_slice("-", 1))
		"meledak-how":
			_open_meledak_picker(dev_bot)
			_picker.visible = false
			_fade_music(false)
			_open_tutorial(MeledakView.MINIGAME_ID)
			_tutorial.hold = true
		"totem", "totem-play", "totem-wrong", "totem-finish", "totem-stop", "totem-result":
			_open_meledak_picker(dev_bot)
			_picker.visible = false
			_last_minigame = TotemView.MINIGAME_ID
			_open_totem()
			if view != "totem":
				_totem.show_demo.call_deferred(view.get_slice("-", 1), rng.randi())
		"totem-how":
			_open_meledak_picker(dev_bot)
			_picker.visible = false
			_fade_music(false)
			_open_totem_how(TotemView.MINIGAME_ID)
			_totem_how.hold = true
		"intro-maze", "intro-bomb":
			_open_picker(tr("UI_MENU_SOLO"))
			_picker.visible = false
			_fade_music(false)
			_open_title_intro(_dev_minigame(), MinigameIntroConfig.Look.MAZE if view == "intro-maze" else MinigameIntroConfig.Look.BOMB)
			_title_intro.hold_at = hold_at
		"ready-1", "ready-2", "ready-3":
			_open_picker(tr("UI_MENU_SOLO"))
			_picker.visible = false
			_fade_music(false)
			var k := clampi(int(view.get_slice("-", 1)) - 1, 0, maxi(0, intro_config.get_ready_videos.size() - 1))
			_open_get_ready(_dev_minigame(), intro_config.get_ready_videos[k] if not intro_config.get_ready_videos.is_empty() else null)
			_get_ready.hold = true
		"bots":
			_open_bot_setup()
		"bots-vs":
			_open_bot_setup()
			_open_vs(_bot_choice)
			_vs.hold = true
		"chars":
			_open_solo()
		"chars-bot":
			_open_bot_setup()
			_pick_character_for_bot(_bot_choice)
		"join":
			_open_join()
		"invite":
			_show_invite({"id": "demo", "code": "7K3Q", "from_nickname": "Sari", "from_username": "sari_22"})
		"tear":
			(_carousel.front_card() as MenuTicket).tear(func() -> void: pass)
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
	_sky = PlayBackdrop.new()
	# The tent covers the whole screen: no need to draw the sky under it.
	_sky.visible = false
	add_child(_sky)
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
	# The tickets stand centred on the screen, as in the prototype.
	_carousel.offset_top = -CARD_SIZE.y * 0.5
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


func _solo_card() -> MenuTicket:
	var ticket := MenuTicket.new(TICKET_SOLO, TICKET_SOLO_DARK, "000127", TicketIcon.Kind.SOLO,
			"UI_MENU_SOLO", "UI_MENU_SOLO_BODY", "UI_MENU_TICKET_SOLO")
	var start := ticket.add_button("UI_MENU_START")
	start.pressed.connect(_on_card_press.bind(ticket, _open_solo))
	return ticket


func _bot_card() -> MenuTicket:
	var ticket := MenuTicket.new(TICKET_BOT, TICKET_BOT_DARK, "000251", TicketIcon.Kind.BOT,
			"UI_MENU_BOT", "UI_MENU_BOT_BODY", "UI_MENU_TICKET_BOT")
	var start := ticket.add_button("UI_MENU_START")
	start.pressed.connect(_on_card_press.bind(ticket, _open_bot_setup))
	return ticket


## Tears [param ticket]'s stub and then runs [param action], unless the
## press only ended a swipe of the cards or the stub is already torn.
func _on_card_press(ticket: MenuTicket, action: Callable) -> void:
	if _carousel.accepts_press() and not ticket.is_torn():
		ticket.tear(action)


func _group_card() -> MenuTicket:
	var ticket := MenuTicket.new(TICKET_GROUP, TICKET_GROUP_DARK, "000388", TicketIcon.Kind.GROUP,
			"UI_MENU_GROUP", "UI_MENU_GROUP_BODY", "UI_MENU_TICKET_GROUP",
			{"min": lobby_config.min_players, "max": lobby_config.max_players})
	var create := ticket.add_button("UI_MENU_CREATE_ROOM")
	create.pressed.connect(_on_card_press.bind(ticket, _open_lobby))
	var join := ticket.add_button("UI_MENU_JOIN")
	join.pressed.connect(_on_card_press.bind(ticket, _open_join))
	return ticket


## Fades the cards, the tent and the top bar out to the sky, ahead of a
## full-screen page.
func _cover_home() -> void:
	_drop_invite_banner()
	if not _home.visible:
		return
	_sky.visible = true
	_carousel.enabled = false
	if _home_fade:
		_home_fade.kill()
	if JJUi.reduce_motion():
		_hide_home()
		return
	_home_fade = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for n: CanvasItem in [_home, _tent, _chrome]:
		_home_fade.tween_property(n, "modulate:a", 0.0, SCREEN_OUT_TIME)
	_home_fade.chain().tween_callback(_hide_home)


func _hide_home() -> void:
	for n: CanvasItem in [_home, _tent, _chrome]:
		n.visible = false
		n.modulate.a = 1.0


## Back to the cards (nothing else open): once the page has faded, they
## fade in over the sky, every ticket whole again.
func _uncover_home() -> void:
	if _home_fade:
		_home_fade.kill()
	for card in _carousel.get_cards():
		var ticket := card as MenuTicket
		if ticket and ticket.is_torn():
			ticket.mend(true)
	for n: CanvasItem in [_home, _tent, _chrome]:
		n.visible = true
	_sync_carousel()
	if JJUi.reduce_motion():
		_sky.visible = false
		return
	_home_fade = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for n: CanvasItem in [_home, _tent, _chrome]:
		n.modulate.a = 0.0
		_home_fade.tween_property(n, "modulate:a", 1.0, SCREEN_IN_TIME).set_delay(SCREEN_OUT_TIME)
	_home_fade.chain().tween_callback(func() -> void: _sky.visible = false)


## Adds a full-screen page on top; once the screen under it has faded, it
## fades in, rising a little.
func _show_page(page: Control) -> void:
	_on_top(page)
	if JJUi.reduce_motion():
		return
	page.modulate.a = 0.0
	page.offset_transform_enabled = true
	page.offset_transform_position = Vector2(0, PAGE_RISE)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(page, "modulate:a", 1.0, SCREEN_IN_TIME).set_delay(SCREEN_OUT_TIME)
	t.tween_property(page, "offset_transform_position", Vector2.ZERO, SCREEN_IN_TIME).set_delay(SCREEN_OUT_TIME)


## Takes a page away: it stops taking input at once, fades and is freed.
func _dismiss(page: Control) -> void:
	page.process_mode = Node.PROCESS_MODE_DISABLED
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if JJUi.reduce_motion():
		page.queue_free()
		return
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(page, "modulate:a", 0.0, SCREEN_OUT_TIME)
	t.tween_callback(page.queue_free)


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
	_show_page(_picker)


func _close_picker() -> void:
	if _picker:
		_dismiss(_picker)
		_picker = null
	if _bot_setup:
		_bot_setup.visible = true
	else:
		_uncover_home()


## Starts minigame [param id] from the picker: its title intro, then Get
## Ready, then the round. Until each minigame is built, the round is the
## tap-race stand-in (CEKIH is built: [CekihView]).
func _on_minigame_chosen(id: String) -> void:
	if _round or _cekih or _meledak or _totem or _title_intro or _tutorial or _cekih_how or _totem_how or _get_ready or not _picker:
		return
	_last_minigame = id
	settings.vibrate()
	_picker.visible = false
	_fade_music(false)
	_open_title_intro(id, intro_config.pick_look(rng))


## The title intro brings its own sound and cuts in hard, as in the artifact.
func _open_title_intro(id: String, look: MinigameIntroConfig.Look) -> void:
	var description := intro_texts.text_for(id, TranslationServer.get_locale()) if intro_texts else ""
	_title_intro = MinigameTitleIntro.new(intro_config, catalog.name_of(id), look, description)
	_title_intro.finished.connect(func() -> void:
		if id == MeledakView.MINIGAME_ID:
			_open_tutorial(id)
		elif id == CekihView.MINIGAME_ID:
			_open_cekih_how(id)
		elif id == TotemView.MINIGAME_ID:
			_open_totem_how(id)
		else:
			_open_get_ready(id, intro_config.pick_get_ready(rng)))
	_title_intro.back.connect(_leave_pre_round)
	_on_top(_title_intro)


## MELEDAK's how-to-play card, held long enough to read, then Get Ready.
func _open_tutorial(id: String) -> void:
	_tutorial = MeledakTutorial.new(meledak_config, _picker_bot == null)
	_tutorial.finished.connect(func() -> void: _open_get_ready(id, intro_config.pick_get_ready(rng)))
	_tutorial.back.connect(_leave_pre_round)
	_on_top(_tutorial)
	if _title_intro:
		_title_intro.queue_free()
		_title_intro = null


## CEKIH's how-to-play card, held long enough to read, then Get Ready.
func _open_cekih_how(id: String) -> void:
	_cekih_how = CekihTutorial.new(cekih_config)
	_cekih_how.finished.connect(func() -> void: _open_get_ready(id, intro_config.pick_get_ready(rng)))
	_cekih_how.back.connect(_leave_pre_round)
	_on_top(_cekih_how)
	if _title_intro:
		_title_intro.queue_free()
		_title_intro = null


## TOTEM's how-to-play card, held long enough to read, then Get Ready.
func _open_totem_how(id: String) -> void:
	_totem_how = TotemTutorial.new(totem_config)
	_totem_how.finished.connect(func() -> void: _open_get_ready(id, intro_config.pick_get_ready(rng)))
	_totem_how.back.connect(_leave_pre_round)
	_on_top(_totem_how)
	if _title_intro:
		_title_intro.queue_free()
		_title_intro = null


func _open_get_ready(id: String, stream: VideoStream) -> void:
	_get_ready = GetReadyView.new(intro_config, stream)
	_get_ready.finished.connect(_open_round.bind(id))
	_get_ready.back.connect(_leave_pre_round)
	_on_top(_get_ready)
	if _title_intro:
		_title_intro.queue_free()
		_title_intro = null
	if _tutorial:
		_tutorial.queue_free()
		_tutorial = null
	if _cekih_how:
		_cekih_how.queue_free()
		_cekih_how = null
	if _totem_how:
		_totem_how.queue_free()
		_totem_how = null


## The round, straight to "READY?" (no intro card).
func _open_round(id: String) -> void:
	if id == CekihView.MINIGAME_ID:
		_open_cekih(CekihServer.for_match(cekih_config, bot_config, _picker_bot, rng))
		return
	if id == MeledakView.MINIGAME_ID:
		_open_meledak()
		return
	if id == TotemView.MINIGAME_ID:
		_open_totem()
		return
	_round = MinigameRoundView.new(catalog, round_config, id, _picker_chip, _nickname(), _picker_bot, bot_config)
	_round.left.connect(_close_round)
	_round.begin_now()
	_on_top(_round)
	if _get_ready:
		_get_ready.queue_free()
		_get_ready = null
	_fade_music(true)


## CEKIH, straight to its 3-2-1. It brings its own music, so the menu's
## stays down until it closes.
func _open_cekih(server: CekihServer) -> void:
	_cekih = CekihView.new(cekih_config, server)
	_cekih.left.connect(_close_round)
	_on_top(_cekih)
	if _get_ready:
		_get_ready.queue_free()
		_get_ready = null
	_freeze_under_cekih(_cekih)
	_cekih.begin()
	_fade_music(false)


## MELEDAK, straight to its 3-2-1: Main Sendiri plays the ghosts, Lawan
## Bot the ghosts plus one bot at the picked level. Its 3D arena draws under every
## page, so the menu's pages are hidden while it is up; it brings its own music.
func _open_meledak() -> void:
	var level := bot_config.difficulty_ids.find(_picker_bot.difficulty) if _picker_bot else -1
	if _picker_bot and level < 0:
		level = clampi(bot_config.default_difficulty, 0, bot_config.difficulty_ids.size() - 1)
	_meledak = MeledakView.new(meledak_config, rng.randi(), level)
	_meledak.left.connect(_close_round)
	_on_top(_meledak)
	if _get_ready:
		_get_ready.queue_free()
		_get_ready = null
	_freeze_under_cekih(_meledak)
	_meledak.begin()
	_fade_music(false)


## TOTEM, straight to its 3-2-1: Lawan Bot plays one bot at the picked
## level, Main Sendiri is P1 alone against the clock. It brings its own
## music. [member _dev_seats] (dev) fills that many seats with bots instead.
func _open_totem() -> void:
	var names := PackedStringArray()
	for d in bot_config.difficulty_ids:
		names.append(tr(BotConfig.difficulty_key(d)))
	var server := TotemServer.for_match(totem_config, bot_config, _picker_bot, rng)
	if _dev_seats > 1:
		var levels := PackedInt32Array()
		for i in _dev_seats - 1:
			levels.append(i % maxi(1, bot_config.difficulty_ids.size()))
		server = TotemServer.with_field(totem_config, 1, levels, rng)
	_totem = TotemView.new(totem_config, server, names)
	_totem.left.connect(_close_round)
	_on_top(_totem)
	if _get_ready:
		_get_ready.queue_free()
		_get_ready = null
	_freeze_under_cekih(_totem)
	_totem.begin()
	_fade_music(false)


## CEKIH (or MELEDAK or TOTEM, [param cover]) covers the whole screen: the menu under
## it neither draws nor runs until it closes, so the round gets the frame to itself.
func _freeze_under_cekih(cover: Control) -> void:
	for child in get_children():
		if child == cover or child == _toast or not child is CanvasItem:
			continue
		var page := child as CanvasItem
		# Hidden already, or on its way out (see _dismiss).
		if not page.visible or page.is_queued_for_deletion() or page.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		_under_cekih[page] = page.process_mode
		page.visible = false
		page.process_mode = Node.PROCESS_MODE_DISABLED


## Back from CEKIH: the pages under it as they were.
func _thaw_under_cekih() -> void:
	for page: CanvasItem in _under_cekih:
		if is_instance_valid(page):
			page.process_mode = _under_cekih[page]
			page.visible = true
	_under_cekih.clear()


## Dev views: the picker MELEDAK starts from, Lawan Bot's ([param bot])
## or Main Sendiri's.
func _open_meledak_picker(bot: bool) -> void:
	if bot:
		_open_bot_setup()
		_open_picker(BotSetupView.chip_text(_bot_choice), _bot_choice)
	else:
		_open_picker(tr("UI_MENU_SOLO"))


## Back from the title intro or Get Ready: to the picker.
func _leave_pre_round() -> void:
	for page: Control in [_title_intro, _tutorial, _cekih_how, _totem_how, _get_ready]:
		if page:
			_dismiss(page)
	_title_intro = null
	_tutorial = null
	_cekih_how = null
	_totem_how = null
	_get_ready = null
	_fade_music(true)
	_close_round()


## The menu music steps aside for the intro's own sound ([param on] false)
## and comes back for the round.
func _fade_music(on: bool) -> void:
	if not _music:
		return
	if _music_fade:
		_music_fade.kill()
	_music_fade = create_tween()
	_music_fade.tween_property(_music, "volume_db", music_volume_db if on else LoadingScreen.SILENT_DB, 0.6 if on else 0.25)


## Back from the round to the picker, with the minigame just played marked.
func _close_round() -> void:
	if _round:
		_dismiss(_round)
		_round = null
	if _cekih:
		_thaw_under_cekih()
		_dismiss(_cekih)
		_cekih = null
		_fade_music(true)
	if _meledak:
		_thaw_under_cekih()
		_dismiss(_meledak)
		_meledak = null
		_fade_music(true)
	if _totem:
		_thaw_under_cekih()
		_dismiss(_totem)
		_totem = null
		_fade_music(true)
	if _picker:
		_picker.visible = true
		_picker.select(catalog.ids.find(_last_minigame))


## The minigame for the round dev views: --menu-pick, else the first.
func _dev_minigame() -> String:
	return _last_minigame if catalog.ids.has(_last_minigame) else catalog.ids[0]


## Main Sendiri: "Pilih karakter", then "Pilih minigame".
func _open_solo() -> void:
	_open_char_select(func() -> void: _open_picker(tr("UI_MENU_SOLO")))


## Lawan Bot after the bot is picked: "Pilih karakter" over "Lawan Bot",
## then the VS splash for [param s].
func _pick_character_for_bot(s: BotMatchSetup) -> void:
	_open_char_select(func() -> void: _open_vs(s))


## "Pilih karakter" as a full page; once a character is confirmed it is
## kept in [member _character] and [param next] runs.
func _open_char_select(next: Callable) -> void:
	if _char_select or _picker or _vs:
		return
	_cover_home()
	if _bot_setup:
		_bot_setup.visible = false
	_char_select = CharSelectView.new(char_config, _character)
	_char_select.chosen.connect(func(id: String) -> void:
		_character = id
		_close_char_select(_bot_setup != null)
		next.call())
	_char_select.back.connect(_close_char_select.bind(true))
	_show_page(_char_select)


## Takes "Pilih karakter" away; with [param restore], the page under it
## ("Lawan Bot", else the cards) shows again.
func _close_char_select(restore: bool) -> void:
	if _char_select:
		_dismiss(_char_select)
		_char_select = null
	if not restore:
		return
	if _bot_setup:
		_bot_setup.visible = true
	else:
		_uncover_home()


func _open_bot_setup() -> void:
	if _bot_setup:
		return
	_cover_home()
	_bot_setup = BotSetupView.new(bot_config, _bot_choice)
	_bot_setup.back.connect(_close_bot_setup)
	_bot_setup.pick_requested.connect(_pick_character_for_bot)
	_show_page(_bot_setup)


## The VS splash for [param s] over "Lawan Bot"; then the picker.
func _open_vs(s: BotMatchSetup) -> void:
	if _vs or _picker:
		return
	settings.vibrate()
	_vs = BotVsView.new(bot_config, s, _nickname(), _face.color, char_config.portrait_of(_character))
	_vs.finished.connect(func() -> void:
		_close_vs()
		_open_picker(BotSetupView.chip_text(s), s))
	_vs.back.connect(_close_vs)
	_show_page(_vs)


func _close_vs() -> void:
	if _vs:
		_dismiss(_vs)
		_vs = null


func _close_bot_setup() -> void:
	if _bot_setup:
		_dismiss(_bot_setup)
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
	_show_page(_lobby)


func _close_lobby() -> void:
	if _lobby:
		_dismiss(_lobby)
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
	if not _home.visible or _home.modulate.a < 1.0 or _invite_banner or _dialog or _settings_panel or _login or _carousel_busy:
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
	elif _cekih:
		_cekih.handle_back()
	elif _meledak:
		_meledak.handle_back()
	elif _totem:
		_totem.handle_back()
	elif _get_ready:
		_get_ready.handle_back()
	elif _tutorial:
		_tutorial.handle_back()
	elif _cekih_how:
		_cekih_how.handle_back()
	elif _totem_how:
		_totem_how.handle_back()
	elif _title_intro:
		_title_intro.handle_back()
	elif _picker:
		_picker.handle_back()
	elif _char_select:
		_char_select.handle_back()
	elif _vs:
		_vs.handle_back()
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
