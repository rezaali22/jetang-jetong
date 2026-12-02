## The account screens: age check, how to come in, the e-mail form, the
## profile, a celebration, then the game. One white card on the right
## changes content per step; the jagoan on the left react to the player.
## A returning player sees only "Welcome back" for a moment.
##
## Opened by the loading screen (boot_config next_scene_path).
##
## Dev shortcuts (after "--"):
##   --auth-reset                 forget the age answer, session and mock accounts
##   --auth-step=<step>           age, welcome, email, signin, profile, account, celebrate
##   --auth-age=child|teen|adult  answer the age check
##   --auth-guest                 profile/account steps as a guest
##   --auth-mock=offline|cancel   make the mock service fail
##   --auth-apple                 show the Apple button off iOS
##   --auth-seed=<n>              fixed random picks (repeatable screenshots)
##   --auth-demo=<name>           act on the first screen: decade, google,
##                                email-errors, password, dice, delete
class_name AuthScreen
extends Control

const DEFAULT_CONFIG := "res://assets/data/auth_config.tres"
const LOGO_PATH := "res://assets/images/logo/jetang_jetong_logo_clear.png"
const GOOGLE_ICON_PATH := "res://assets/images/auth/google_g.svg"
const CARD_WIDTH := 600.0
const CARD_MARGIN := 44.0
const DEV_STEPS := {
	"age": AuthFlow.Step.AGE,
	"welcome": AuthFlow.Step.WELCOME,
	"email": AuthFlow.Step.EMAIL,
	"signin": AuthFlow.Step.EMAIL,
	"profile": AuthFlow.Step.PROFILE,
	"account": AuthFlow.Step.ACCOUNT,
	"celebrate": AuthFlow.Step.CELEBRATE,
}
const DEV_AGES := {"child": 9, "teen": 15, "adult": 25}

## Injected config; the default file is loaded when none is set.
@export var config: AuthConfig
## Injectable for tests; built from [member config] otherwise.
var service: AuthService
## Injectable for tests; user://account.cfg otherwise.
var store: AccountStore
## Injectable for tests; the system clock otherwise.
var this_year: int = 0
## Injectable for tests; randomised otherwise.
var rng: RandomNumberGenerator
## Opens at this step instead of the usual first one (-1). Set by
## [method FrontNav.open_auth] when Settings opens sign-in or the account.
var start_step: int = -1
## When set, Back from a screen with nothing behind it goes to this scene
## instead of leaving the app (the account screens opened from Settings).
var return_scene_path: String = ""

var _step: AuthFlow.Step = AuthFlow.Step.AGE
var _session: AuthResult
var _crowd: JagoanCrowd
var _holder: Control
var _card: PanelContainer
var _panel: AuthPanel
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _overlay: Control
var _google_icon: Texture2D
var _kb_height: int = -1
var _keyboard_mode: bool = false
var _busy: bool = false
var _nick_draft: String = ""
var _char_draft: String = ""
var _email_mode: EmailPanel.Mode = EmailPanel.Mode.SIGN_UP
var _dev_step: int = -1
var _dev_guest: bool = false
var _dev_demo: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# The back button is ours: it steps back through the forms and only
	# leaves the app from the first screen.
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	if config == null:
		config = load(DEFAULT_CONFIG)
	if store == null:
		store = AccountStore.new()
		store.load_from_disk()
	if this_year == 0:
		this_year = int(Time.get_date_dict_from_system()["year"])
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if service == null:
		service = AuthServices.make(config, store, get_tree())
	_google_icon = load(GOOGLE_ICON_PATH)
	_read_dev_args()
	_build()
	# Only phones and tablets have an on-screen keyboard to dodge.
	set_process(DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD))
	get_viewport().gui_focus_changed.connect(_on_focus_changed)

	var restored: AuthResult = await service.restore_session()
	if restored.ok():
		_session = restored
	var first := AuthFlow.first_step(store.birth_year > 0, restored.ok(), restored.ok() and restored.profile != null)
	if start_step >= 0:
		first = start_step as AuthFlow.Step
	if _dev_step >= 0:
		first = _dev_step as AuthFlow.Step
		await _dev_prepare(first)
	_crowd.enter()
	_go(first)
	if not _dev_demo.is_empty():
		_run_demo(_dev_demo)


func _build() -> void:
	var sky := ColorRect.new()
	sky.color = JJPalette.NAVY
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)

	# Rays behind the crowd: the logo's burst, quiet, pointing at the cast.
	var rays := Starburst.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays.offset_right = -(CARD_WIDTH + CARD_MARGIN)
	rays.center_ratio = Vector2(0.5, 0.62)
	rays.color = Color(JJPalette.DUSK, 0.55)
	add_child(rays)
	add_child(TempleSkyline.new())

	_crowd = JagoanCrowd.new(config)
	_crowd.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crowd.offset_right = -(CARD_WIDTH + CARD_MARGIN)
	add_child(_crowd)

	# Small logo top left: the brand stays on screen without the title art.
	var logo := TextureRect.new()
	logo.texture = load(LOGO_PATH)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(10, 6)
	logo.size = Vector2(200, 140)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)

	_holder = Control.new()
	_holder.anchor_left = 1.0
	_holder.anchor_right = 1.0
	_holder.anchor_bottom = 1.0
	_holder.offset_left = -(CARD_WIDTH + CARD_MARGIN)
	_holder.offset_right = -CARD_MARGIN
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(column)
	_card = JJUi.card()
	_card.offset_transform_enabled = true
	column.add_child(_card)

	if service.is_mock():
		# Honest label: in this build no real Google account is touched.
		var tag := PanelContainer.new()
		var ts := JJUi.box(JJPalette.YELLOW, JJPalette.INK, 3, 10)
		ts.content_margin_left = 12
		ts.content_margin_right = 12
		ts.content_margin_top = 4
		ts.content_margin_bottom = 4
		tag.add_theme_stylebox_override("panel", ts)
		var tag_label := JJUi.label(tr("AUTH_TEST_MODE"), 16, JJPalette.INK, true)
		tag_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		tag.add_child(tag_label)
		tag.anchor_left = 1.0
		tag.anchor_right = 1.0
		tag.anchor_top = 1.0
		tag.anchor_bottom = 1.0
		tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
		tag.offset_left = -14
		tag.offset_right = -14
		tag.offset_top = -14
		tag.offset_bottom = -14
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tag)

	_toast = PanelContainer.new()
	var toast_style := JJUi.box(JJPalette.INK, JJPalette.WHITE, 3, 16, Vector2(0, 6))
	toast_style.content_margin_left = 22
	toast_style.content_margin_right = 22
	toast_style.content_margin_top = 10
	toast_style.content_margin_bottom = 12
	_toast.add_theme_stylebox_override("panel", toast_style)
	_toast_label = JJUi.label("", 21, JJPalette.WHITE, true)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast.add_child(_toast_label)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	add_child(_toast)


# --- Steps -----------------------------------------------------------------


func _go(step: AuthFlow.Step) -> void:
	_step = step
	_crowd.duck(false)
	match step:
		AuthFlow.Step.AGE:
			_crowd.crowd()
			var p := AgePanel.new(config, this_year)
			p.year_chosen.connect(_on_year)
			_show(p)
			_crowd.say(tr("AUTH_BUBBLE_AGE"))
		AuthFlow.Step.WELCOME:
			_crowd.crowd()
			var p := WelcomePanel.new(config, _band(), service.apple_available(), _google_icon)
			p.method_chosen.connect(_on_method)
			_show(p)
			_crowd.say(tr("AUTH_BUBBLE_CHILD") if _band() == AuthRules.AgeBand.CHILD else tr("AUTH_BUBBLE_WELCOME"))
		AuthFlow.Step.EMAIL:
			_crowd.crowd()
			var p := EmailPanel.new(config, _email_mode)
			p.back_pressed.connect(_go_back)
			p.submitted.connect(_on_email_submit)
			p.forgot_pressed.connect(_on_forgot)
			p.field_focus.connect(_on_field_focus)
			_show(p)
			_crowd.say(tr("AUTH_BUBBLE_EMAIL"))
		AuthFlow.Step.PROFILE:
			_prepare_drafts()
			var p := ProfilePanel.new(config, _nick_draft, _char_draft, _session.is_guest())
			p.character_picked.connect(_on_character)
			p.nickname_edited.connect(_on_nickname)
			p.dice_rolled.connect(_on_dice)
			p.submitted.connect(_on_profile_submit)
			_show(p)
			_crowd.spotlight(_char_draft, _plate_text())
			_crowd.say(tr("AUTH_BUBBLE_PICK"))
		AuthFlow.Step.CELEBRATE:
			_celebrate(tr("AUTH_READY").format({"name": _session.profile.nickname}), true, config.celebrate_seconds)
		AuthFlow.Step.WELCOME_BACK:
			_celebrate(tr("AUTH_WELCOME_BACK").format({"name": _session.profile.nickname}), false, config.welcome_back_seconds)
		AuthFlow.Step.ACCOUNT:
			var p := AccountPanel.new(config, _session, _google_icon)
			p.link_google_pressed.connect(_on_link_google)
			p.sign_out_pressed.connect(_on_sign_out)
			p.delete_confirmed.connect(_on_delete)
			_show(p)
			var profile := _session.profile
			_crowd.spotlight(profile.character_id, profile.nickname)
			_crowd.say(tr("AUTH_BUBBLE_HOME"))


## Swaps the card's content: the card stays put and the new step slides in,
## so the player sees one place changing rather than a new screen.
func _show(p: AuthPanel) -> void:
	var first := _panel == null
	if _panel:
		_card.remove_child(_panel)
		_panel.queue_free()
	_panel = p
	p.toast_requested.connect(_show_toast)
	_card.add_child(p)
	if JJUi.reduce_motion():
		pass
	elif first:
		JJUi.pop(_card, 0.9, 0.35)
	else:
		p.offset_transform_enabled = true
		p.modulate.a = 0.0
		p.offset_transform_position = Vector2(40, 0)
		var t := p.create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		t.tween_property(p, "modulate:a", 1.0, config.swap_seconds)
		t.tween_property(p, "offset_transform_position", Vector2.ZERO, config.swap_seconds)
	if _keyboard_mode:
		p.focus_first.call_deferred()


func _band() -> AuthRules.AgeBand:
	return AuthRules.age_band(store.birth_year, this_year, config.child_age, config.adult_age)


# --- Age and sign-in ---------------------------------------------------------


func _on_year(year: int) -> void:
	store.birth_year = year
	store.save()
	_crowd.hop()
	_go(AuthFlow.Step.WELCOME)


func _on_method(method: String, button: Button) -> void:
	if _busy:
		return
	if method == "email":
		_email_mode = EmailPanel.Mode.SIGN_UP
		_go(AuthFlow.Step.EMAIL)
		return
	_set_busy(true, button)
	var r: AuthResult
	match method:
		"google":
			r = await service.sign_in_google()
		"apple":
			r = await service.sign_in_apple()
		_:
			r = await service.sign_in_guest()
	_set_busy(false)
	_after_auth(r)


func _on_email_submit(mode: EmailPanel.Mode, email: String, password: String, button: Button) -> void:
	if _busy:
		return
	_set_busy(true, button)
	var r: AuthResult
	if mode == EmailPanel.Mode.SIGN_UP:
		r = await service.sign_up_email(email, password)
	else:
		r = await service.sign_in_email(email, password)
	_set_busy(false)
	_after_auth(r)


func _on_forgot(email: String, button: Button) -> void:
	if _busy:
		return
	_set_busy(true, button)
	var r: AuthResult = await service.send_password_reset(email)
	_set_busy(false)
	if r.ok():
		_panel.show_banner(tr("AUTH_RESET_SENT"), AuthPanel.Banner.SUCCESS)
		_crowd.say(tr("AUTH_BUBBLE_EMAIL"))
	else:
		_show_failure(r.status)


func _after_auth(r: AuthResult) -> void:
	if r.ok():
		_session = r
		_crowd.cheer()
		_go(AuthFlow.after_sign_in(r.profile != null))
		return
	_show_failure(r.status)


## Says what went wrong in the card, with the one action that helps most.
func _show_failure(status: AuthResult.Status) -> void:
	if status == AuthResult.Status.CANCELLED:
		_panel.show_banner(tr("AUTH_CANCELLED"), AuthPanel.Banner.NOTE)
		_crowd.say(tr("AUTH_BUBBLE_WELCOME"))
		return
	_crowd.flinch()
	_crowd.say(tr("AUTH_BUBBLE_ERROR"))
	var text := tr(AuthResult.error_key(status))
	var email_panel := _panel as EmailPanel
	match status:
		AuthResult.Status.OFFLINE:
			if _step == AuthFlow.Step.WELCOME and _band() != AuthRules.AgeBand.CHILD:
				_panel.show_banner(text, AuthPanel.Banner.ERROR, tr("AUTH_GUEST_SHORT"), _on_method.bind("guest", null))
			else:
				_panel.show_banner(text)
		AuthResult.Status.EMAIL_IN_USE:
			if email_panel:
				_panel.show_banner(text, AuthPanel.Banner.ERROR, tr("AUTH_TAB_SIGNIN"), email_panel.set_mode.bind(EmailPanel.Mode.SIGN_IN))
			else:
				_panel.show_banner(text)
		AuthResult.Status.EMAIL_IN_USE_GOOGLE:
			if email_panel:
				_panel.show_banner(text, AuthPanel.Banner.ERROR, tr("AUTH_USE_GOOGLE"), _on_method.bind("google", null))
			else:
				_panel.show_banner(text)
		_:
			_panel.show_banner(text)


func _on_field_focus(which: String) -> void:
	match which:
		"password":
			_crowd.duck(true)
			_crowd.say(tr("AUTH_BUBBLE_PASSWORD"))
		"email":
			_crowd.duck(false)
			_crowd.say(tr("AUTH_BUBBLE_EMAIL"))
		_:
			_crowd.duck(false)


# --- Profile -----------------------------------------------------------------


func _prepare_drafts() -> void:
	var p := _session.profile if _session else null
	if p:
		_char_draft = p.character_id
		_nick_draft = p.nickname
	if _char_draft.is_empty() and not config.character_ids.is_empty():
		_char_draft = config.character_ids[rng.randi_range(0, config.character_ids.size() - 1)]
	if _nick_draft.is_empty() and _session:
		_nick_draft = AuthRules.nickname_from_name(_session.display_name, config.nickname_max)
	if not AuthRules.validate_nickname(_nick_draft, config.nickname_min, config.nickname_max, config.blocked_words).is_empty():
		_nick_draft = _random_nickname()


func _random_nickname() -> String:
	return AuthRules.random_nickname(rng, config.nickname_firsts, config.nickname_seconds, config.nickname_max, _nick_draft)


func _plate_text() -> String:
	return _nick_draft if not _nick_draft.is_empty() else "?"


func _on_character(id: String) -> void:
	_char_draft = id
	_crowd.spotlight(id, _plate_text())
	_crowd.say(tr("AUTH_BUBBLE_PICKED"))


func _on_nickname(text: String) -> void:
	_nick_draft = text
	_crowd.set_nameplate(_plate_text())


func _on_dice() -> void:
	_nick_draft = _random_nickname()
	(_panel as ProfilePanel).set_nickname(_nick_draft)
	_crowd.set_nameplate(_plate_text())
	_crowd.say(tr("AUTH_BUBBLE_HELLO").format({"name": _nick_draft}))
	_crowd.hop()


func _on_profile_submit(nickname: String, character_id: String, button: Button) -> void:
	if _busy:
		return
	_set_busy(true, button)
	var r: AuthResult = await service.save_profile(PlayerProfile.make(nickname, character_id))
	_set_busy(false)
	if r.ok():
		_session = r
		_go(AuthFlow.Step.CELEBRATE)
	else:
		_show_failure(r.status)


# --- Account -----------------------------------------------------------------


func _on_link_google(button: Button) -> void:
	if _busy:
		return
	_set_busy(true, button)
	var r: AuthResult = await service.link_google()
	_set_busy(false)
	if r.ok():
		_session = r
		_show_toast(tr("AUTH_LINKED"))
		_crowd.cheer()
		_go(AuthFlow.Step.ACCOUNT)
	elif r.status == AuthResult.Status.EMAIL_IN_USE_GOOGLE:
		_crowd.flinch()
		_panel.show_banner(tr("AUTH_ERR_GOOGLE_TAKEN"))
	elif r.status == AuthResult.Status.CANCELLED:
		_panel.show_banner(tr("AUTH_CANCELLED"), AuthPanel.Banner.NOTE)
	else:
		_show_failure(r.status)


func _on_sign_out() -> void:
	if _busy:
		return
	service.sign_out()
	_forget_player()
	_go(AuthFlow.Step.WELCOME)


func _on_delete(button: Button) -> void:
	if _busy:
		return
	_set_busy(true, button)
	var r: AuthResult = await service.delete_account()
	_set_busy(false)
	if r.ok():
		_forget_player()
		_show_toast(tr("AUTH_DELETED"))
		_go(AuthFlow.Step.WELCOME)
	else:
		(_panel as AccountPanel).cancel_confirm()
		_show_failure(r.status)


func _forget_player() -> void:
	_session = null
	_nick_draft = ""
	_char_draft = ""


# --- Celebration ---------------------------------------------------------------


## Full-screen moment: the burst from the logo, the player's jagoan, their
## name. Tapping skips it. Leaves for the game, or the account card while
## there is no game yet.
func _celebrate(text: String, confetti: bool, seconds: float) -> void:
	_holder.visible = false
	_crowd.visible = false
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = JJPalette.NAVY
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	var rays := Starburst.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays.center_ratio = Vector2(0.5, 0.44)
	rays.color = Color(JJPalette.DUSK, 0.9)
	if not JJUi.reduce_motion():
		rays.spin_speed = 0.3
	_overlay.add_child(rays)

	var burst := BurstBadge.new()
	burst.anchor_left = 0.5
	burst.anchor_right = 0.5
	burst.anchor_top = 0.42
	burst.anchor_bottom = 0.42
	burst.offset_left = -270
	burst.offset_right = 270
	burst.offset_top = -270
	burst.offset_bottom = 270
	burst.offset_transform_enabled = true
	_overlay.add_child(burst)

	var profile := _session.profile
	var tex := config.texture_for(profile.character_id)
	var hero := TextureRect.new()
	var hero_size := Vector2(300, 440)
	if tex:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(Vector2.ZERO, Vector2(tex.get_size().x, tex.get_size().y * config.crop_for(profile.character_id)))
		hero.texture = atlas
		var h := minf(size.y * 0.62, atlas.region.size.y * JagoanCrowd.MAX_UPSCALE)
		hero_size = Vector2(h * atlas.region.size.x / atlas.region.size.y, h)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Stands on the name plate, centred.
	hero.anchor_left = 0.5
	hero.anchor_right = 0.5
	hero.anchor_top = 0.74
	hero.anchor_bottom = 0.74
	hero.offset_left = -hero_size.x * 0.5
	hero.offset_right = hero_size.x * 0.5
	hero.offset_top = -hero_size.y
	hero.offset_transform_enabled = true
	hero.offset_transform_pivot_ratio = Vector2(0.5, 1.0)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(hero)

	# The line rides on a tilted plate like the profile's name plate, which
	# also hides the sticker's crop line.
	var title := PanelContainer.new()
	var ps := JJUi.box(JJPalette.YELLOW, JJPalette.INK, 7, 20, Vector2(0, 10))
	ps.content_margin_left = 40
	ps.content_margin_right = 40
	ps.content_margin_top = 8
	ps.content_margin_bottom = 12
	title.add_theme_stylebox_override("panel", ps)
	var line := JJUi.title(text, 60)
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_child(line)
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.anchor_top = 0.71
	title.anchor_bottom = 0.71
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_transform_enabled = true
	title.offset_transform_rotation = deg_to_rad(-3.0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(title)

	if confetti and not JJUi.reduce_motion():
		var c := Confetti.new()
		c.rng = rng
		c.seconds = seconds
		_overlay.add_child(c)

	if not JJUi.reduce_motion():
		JJUi.pop(burst, 0.2, 0.5)
		var spin := burst.create_tween().set_loops(3)
		spin.tween_property(burst, "offset_transform_rotation", deg_to_rad(8.0), 0.4).set_trans(Tween.TRANS_SINE)
		spin.tween_property(burst, "offset_transform_rotation", deg_to_rad(-8.0), 0.4).set_trans(Tween.TRANS_SINE)
		JJUi.pop(hero, 0.5, 0.45)
		JJUi.pop(title, 0.3, 0.4)

	var done := func() -> void: _end_celebration()
	_overlay.gui_input.connect(func(event: InputEvent) -> void:
		if _is_tap(event):
			done.call())
	await get_tree().create_timer(seconds).timeout
	done.call()


func _end_celebration() -> void:
	if _overlay == null:
		return
	var overlay := _overlay
	_overlay = null
	if not config.next_scene_path.is_empty():
		get_tree().change_scene_to_file(config.next_scene_path)
		return
	_crowd.visible = true
	_holder.visible = true
	_go(AuthFlow.Step.ACCOUNT)
	var t := overlay.create_tween()
	t.tween_property(overlay, "modulate:a", 0.0, 0.25)
	t.tween_callback(overlay.queue_free)


# --- Shared ------------------------------------------------------------------


func _set_busy(on: bool, button: Button = null) -> void:
	_busy = on
	if is_instance_valid(_panel):
		_panel.set_busy(on, button)
	if on:
		_crowd.say(tr("AUTH_BUBBLE_BUSY"))


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.reset_size()
	var x := (size.x - _toast.size.x) * 0.5
	_toast.position = Vector2(x, -_toast.size.y)
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast, "position:y", 18.0, 0.3)
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(_toast, "position:y", -_toast.size.y - 10.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


func _go_back(from_system: bool = false) -> void:
	if _busy or _overlay:
		return
	match _step:
		AuthFlow.Step.EMAIL:
			_go(AuthFlow.back_from(_step))
		AuthFlow.Step.PROFILE:
			# A half-made account: sign out; signing in again resumes here.
			service.sign_out()
			_forget_player()
			_go(AuthFlow.back_from(_step))
		AuthFlow.Step.ACCOUNT:
			var account := _panel as AccountPanel
			if account and account.confirming():
				account.cancel_confirm()
			else:
				_leave(from_system)
		_:
			_leave(from_system)


## Nothing behind this screen: back to [member return_scene_path] when
## opened from Settings, else (system Back only) out of the app.
func _leave(from_system: bool) -> void:
	if not return_scene_path.is_empty():
		get_tree().change_scene_to_file.call_deferred(return_scene_path)
	elif from_system:
		AppQuit.quit_gracefully(get_tree())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			AppQuit.quit_gracefully(get_tree())
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back(true)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		_keyboard_mode = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		_keyboard_mode = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		_go_back(false)


static func _is_tap(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return false


# --- On-screen keyboard ------------------------------------------------------


func _process(_delta: float) -> void:
	var kb := DisplayServer.virtual_keyboard_get_height()
	if kb != _kb_height:
		_kb_height = kb
		_update_lift()


func _on_focus_changed(_control: Control) -> void:
	_update_lift()


## In landscape the phone keyboard covers about half the screen. Lift the
## card just enough that the field being typed in stays above it.
func _update_lift() -> void:
	if _holder == null or not is_processing():
		return
	var current := -_holder.position.y
	var target := 0.0
	var focus := get_viewport().gui_get_focus_owner()
	if _kb_height > 0 and focus is LineEdit and _card.is_ancestor_of(focus):
		var window_h := float(maxi(1, DisplayServer.window_get_size().y))
		var kb := float(_kb_height) * size.y / window_h
		var field_bottom := focus.get_global_rect().end.y + current
		target = clampf(field_bottom + 18.0 - (size.y - kb), 0.0, size.y * 0.6)
	if is_equal_approx(target, current):
		return
	var t := _holder.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(_holder, "position:y", -target, 0.2)


# --- Dev shortcuts -------------------------------------------------------------


func _read_dev_args() -> void:
	var mock := service as MockAuthService
	for arg in OS.get_cmdline_user_args():
		var key := arg.get_slice("=", 0)
		var value := arg.get_slice("=", 1) if arg.contains("=") else ""
		match key:
			"--auth-reset":
				store.reset_all()
				if mock:
					mock.reset_server()
			"--auth-age":
				store.birth_year = this_year - int(DEV_AGES.get(value, 25))
				store.save()
			"--auth-step":
				_dev_step = int(DEV_STEPS.get(value, -1))
				if value == "signin":
					_email_mode = EmailPanel.Mode.SIGN_IN
			"--auth-guest":
				_dev_guest = true
			"--auth-mock":
				if mock:
					mock.offline = value == "offline"
					mock.google_cancels = value == "cancel"
			"--auth-apple":
				if mock:
					mock.force_apple = true
			"--auth-seed":
				rng.seed = int(value)
			"--auth-demo":
				_dev_demo = value


## Signs in (and makes a profile) when a dev shortcut starts at a step that
## needs one.
func _dev_prepare(step: AuthFlow.Step) -> void:
	var needs_session := step in [AuthFlow.Step.PROFILE, AuthFlow.Step.ACCOUNT, AuthFlow.Step.CELEBRATE]
	if needs_session and _session == null:
		var was_offline := false
		var mock := service as MockAuthService
		if mock:
			was_offline = mock.offline
			mock.offline = false
		if _dev_guest:
			_session = await service.sign_in_guest()
		else:
			_session = await service.sign_in_google()
		if mock:
			mock.offline = was_offline
	var needs_profile := step in [AuthFlow.Step.ACCOUNT, AuthFlow.Step.CELEBRATE]
	if needs_profile and _session and _session.profile == null:
		_prepare_drafts()
		_session = await service.save_profile(PlayerProfile.make(_nick_draft, _char_draft))


func _run_demo(demo: String) -> void:
	await get_tree().create_timer(0.8).timeout
	match demo:
		"decade":
			if _panel is AgePanel:
				(_panel as AgePanel).pick_decade(1990)
		"google":
			if _panel is WelcomePanel:
				(_panel as WelcomePanel).press("google")
		"email-errors":
			if _panel is EmailPanel:
				(_panel as EmailPanel).fill("budi@gmial.com", "1234")
				(_panel as EmailPanel).submit()
		"password":
			_on_field_focus("password")
		"dice":
			if _panel is ProfilePanel:
				_on_dice()
		"delete":
			if _panel is AccountPanel:
				(_panel as AccountPanel).ask_delete()
