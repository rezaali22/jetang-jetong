## "Kelola Akun", opened from Settings. Laid out as the clickable
## prototype's Account screen: its own dimmed sky, the title top right,
## a 960 px card 156 px from the top with two columns, and the player ID
## and "Perubahan tersimpan otomatis" along the bottom.
##
## Left: Profil (avatar, display name typed by hand, the unique @username
## with a live "Tersedia" check) and Sinkronisasi (the linked Google
## account, shown only: there is no "Putuskan", as Google is the only way
## to sign in). Right: Sesi ("Keluar dari akun") and Zona bahaya ("Hapus
## akun", behind a type-HAPUS confirm).
##
## A leftover guest session (from before sign-in became required) sees the
## same screen with what applies: the name, "Hubungkan" to Google, no
## username (it needs an account) and "Hapus data di HP ini".
##
## Example:
##   var acc := AccountScreen.new(store)
##   acc.closed.connect(acc.queue_free)
##   acc.signed_out.connect(_on_signed_out)
##   add_child(acc)
class_name AccountScreen
extends Control

## Back to Settings.
signal closed
## The player signed out (they keep playing as a guest on this phone).
signal signed_out
## The account (or a guest's local profile) was deleted.
signal deleted
## A guest tapped "Hubungkan": open the sign-in screens.
signal link_requested

const DEFAULT_CONFIG := "res://assets/data/auth_config.tres"
const GOOGLE_ICON_PATH := "res://assets/images/auth/google_g.svg"
const CARD_WIDTH := 960.0
const CARD_TOP := 156.0
## Wait after the last key before saving or checking, in seconds.
const TYPE_DELAY := 0.6
const FIELD_BORDER := Color("c9c1da")
const DANGER_BORDER := Color("e3a5a5")
const DANGER_BG := Color("fff4f4")
const DANGER_INK := Color("6b2a2a")
const FOOTER_COLOR := Color("e4daf7")

var store: AccountStore
## Injectable for tests; built from the auth config otherwise.
var service: AuthService
var config: AuthConfig

var _session: AuthResult
var _frame: Control
var _card: PanelContainer
var _toast: PlayToast
var _footer_id: Label
var _face: PlayAvatar
var _name_field: LineEdit
var _name_hint: Label
var _user_field: LineEdit
var _user_box: PanelContainer
var _user_status: HBoxContainer
var _user_status_icon: PlayIcon
var _user_status_text: Label
var _user_hint: Label
var _user_token: int = 0
var _name_timer: Timer
var _user_timer: Timer
var _dialog: PlayConfirm
var _stage: Control


func _init(p_store: AccountStore, p_service: AuthService = null, p_config: AuthConfig = null) -> void:
	store = p_store
	service = p_service
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	if config == null:
		config = load(DEFAULT_CONFIG)
	if service == null:
		service = AuthServices.make(config, store, get_tree())
	_name_timer = _timer(_save_name)
	_user_timer = _timer(_check_username)
	var sky := PlayBackdrop.new()
	sky.dimmed = true
	add_child(sky)
	_stage = PlayUi.make_stage(self)
	var restored: AuthResult = await service.restore_session()
	_session = restored if restored.ok() else null
	_build()


## Closes a dialog if one is open, else the screen. Returns true (the
## Back press is used up).
func handle_back() -> bool:
	if is_instance_valid(_dialog):
		if not _dialog.busy():
			_dialog.close()
		return true
	_leave()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		handle_back()


func _signed_in() -> bool:
	return _session != null and _session.provider != "guest"


func _leave() -> void:
	if not _name_timer.is_stopped():
		_name_timer.stop()
		_save_name()
	closed.emit()


# --- Layout ---------------------------------------------------------------------


func _build() -> void:
	var title := PlayUi.heading("UI_ACC_TITLE", 40, PlayUi.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = CARD_WIDTH * 0.5 - 500
	title.offset_right = CARD_WIDTH * 0.5
	title.offset_top = 76
	title.offset_bottom = 124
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
	_stage.add_child(_frame)
	_fill_card()

	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_left = -CARD_WIDTH * 0.5
	bottom.offset_right = CARD_WIDTH * 0.5
	bottom.offset_top = -40
	bottom.offset_bottom = -18
	_footer_id = PlayUi.label("", 14, FOOTER_COLOR, 600, false)
	_footer_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_footer_id)
	if _signed_in():
		bottom.add_child(PlayUi.label("UI_SET_AUTOSAVED", 14, FOOTER_COLOR, 600))
	_stage.add_child(bottom)
	_update_footer()

	_toast = PlayToast.new()
	add_child(_toast)


## (Re)builds the card, e.g. after Google is disconnected.
func _fill_card() -> void:
	if _card:
		_frame.remove_child(_card)
		_card.queue_free()
	_card = PanelContainer.new()
	var look := PlayUi.box(PlayUi.CARD, PlayUi.FRAME, 6, 28, Vector2(0, 12))
	look.content_margin_left = 40
	look.content_margin_right = 40
	# Room for the round back button (16 px inset + 48 px) plus a gap.
	look.content_margin_top = 6 + PlayUi.CORNER_INSET + PlayUi.CORNER_BUTTON + 10
	look.content_margin_bottom = 28
	_card.add_theme_stylebox_override("panel", look)
	_card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_frame.add_child(_card)
	if _signed_in():
		var cols := HBoxContainer.new()
		cols.add_theme_constant_override("separation", 48)
		_card.add_child(cols)
		cols.add_child(_build_left())
		cols.add_child(_build_right())
	else:
		_card.add_child(_build_empty())

	var back := PlayUi.back_button("UI_ACC_BACK")
	# 16 px inside the 6 px frame, like the X in Settings.
	var inset := 6 + PlayUi.CORNER_INSET
	back.position = Vector2(inset, inset)
	back.size = Vector2(PlayUi.CORNER_BUTTON, PlayUi.CORNER_BUTTON)
	back.pressed.connect(_leave)
	_frame.add_child(back)
	# The back chevron belongs to this card build; free it with the card.
	_card.tree_exiting.connect(back.queue_free)


## Nobody signed in: no name, username or ID to manage, only the way in.
func _build_empty() -> CenterContainer:
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(0, 300)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(440, 0)
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(72, 72)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", PlayUi.box(LoginDialog.BADGE_ORANGE, Color(0, 0, 0, 0), 0, 999))
	PlayUi.add_icon(badge, PlayIcon.Kind.USER, PlayUi.ORANGE_DARK, 0.236)
	col.add_child(badge)
	var title := PlayUi.heading("UI_ACC_EMPTY_TITLE", 30, PlayUi.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var body := PlayUi.label("UI_ACC_EMPTY_BODY", 15, PlayUi.MUTED, 600, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(body)
	var google := LoginDialog.google_button("AUTH_GOOGLE")
	google.pressed.connect(func() -> void: link_requested.emit())
	col.add_child(google)
	return center


## The account's display name: from the database, or from Google for a new
## account (both settled by restore_session before this screen is built).
func _account_name() -> String:
	if _session and _session.profile and not _session.profile.nickname.is_empty():
		return _session.profile.nickname
	return store.nickname


func _build_left() -> VBoxContainer:
	var col := _column()

	var profile := _section("UI_ACC_PROFILE", PlayUi.PURPLE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_face = PlayAvatar.new(_account_name(), PlayUi.ORANGE)
	_face.ring = true
	_face.custom_minimum_size = Vector2(72, 72)
	_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_face)
	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", 6)
	name_col.add_child(_small("UI_ACC_NAME", 13, PlayUi.MUTED, 700))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	_name_field = _field(_account_name())
	_name_field.max_length = config.nickname_max + 4
	_name_field.accessibility_name = tr("UI_ACC_NAME")
	_name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_field.text_changed.connect(func(_t: String) -> void: _on_name_typed())
	name_row.add_child(_name_field)
	name_col.add_child(name_row)
	_name_hint = _small("UI_ACC_NAME_HINT", 12, PlayUi.MUTED, 600)
	name_col.add_child(_name_hint)
	row.add_child(name_col)
	profile.add_child(row)
	profile.add_child(_build_username())
	col.add_child(profile)

	var sync := _section("UI_ACC_SYNC", PlayUi.PURPLE)
	var sync_col := VBoxContainer.new()
	sync_col.add_theme_constant_override("separation", 6)
	var provider_row := _ProviderRow.new()
	provider_row.add_theme_constant_override("separation", 12)
	provider_row.custom_minimum_size = Vector2(0, 50)
	var g := TextureRect.new()
	g.texture = load(GOOGLE_ICON_PATH)
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.custom_minimum_size = Vector2(28, 22)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	provider_row.add_child(g)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", 0)
	who.add_child(_small(_provider_name(), 14, PlayUi.INK, 700, false))
	var sub := AuthRules.mask_email(_session.email) if _signed_in() and not _session.email.is_empty() else tr("UI_ACC_NOT_LINKED")
	who.add_child(_small(sub, 12, PlayUi.MUTED, 600, false))
	provider_row.add_child(who)
	# No "Putuskan": Google is the only way in, so disconnecting it would
	# lock the player out of their own account (removed 2026-12-03).
	if not _signed_in():
		var act := _small_button("UI_ACC_LINK")
		act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act.pressed.connect(func() -> void: link_requested.emit())
		provider_row.add_child(act)
	sync_col.add_child(provider_row)
	sync_col.add_child(_small("UI_ACC_SYNC_NOTE" if _signed_in() else "UI_ACC_SYNC_NOTE_GUEST", 12, PlayUi.MUTED, 600))
	sync.add_child(sync_col)
	col.add_child(sync)
	return col


func _build_username() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	var label := _small("UI_ACC_USERNAME", 13, PlayUi.MUTED, 700)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	_user_status = HBoxContainer.new()
	_user_status.add_theme_constant_override("separation", 4)
	_user_status_icon = PlayIcon.new(PlayIcon.Kind.CHECK, PlayUi.GREEN)
	_user_status_icon.custom_minimum_size = Vector2(14, 14)
	_user_status_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_user_status.add_child(_user_status_icon)
	_user_status_text = _small("", 12, PlayUi.GREEN, 700, false)
	_user_status.add_child(_user_status_text)
	head.add_child(_user_status)
	box.add_child(head)

	_user_box = PanelContainer.new()
	_user_box.custom_minimum_size = Vector2(0, 42)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var at := _small("@", 16, PlayUi.MUTED, 700, false)
	at.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(at)
	_user_field = LineEdit.new()
	_user_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_user_field.max_length = config.username_max
	_user_field.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_user_field.accessibility_name = tr("UI_ACC_USERNAME")
	_user_field.placeholder_text = tr("UI_ACC_USERNAME_PLACEHOLDER")
	_user_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_user_field.add_theme_font_override("font", PlayUi.text_font(700))
	_user_field.add_theme_font_size_override("font_size", 16)
	_user_field.add_theme_color_override("font_color", PlayUi.INK)
	_user_field.add_theme_color_override("font_placeholder_color", Color("8a7fa6"))
	_user_field.add_theme_color_override("font_uneditable_color", PlayUi.DISABLED_TEXT)
	_user_field.add_theme_color_override("caret_color", PlayUi.PURPLE)
	var clear := StyleBoxEmpty.new()
	for s in ["normal", "focus", "read_only"]:
		_user_field.add_theme_stylebox_override(s, clear)
	_user_field.text_changed.connect(_on_username_typed)
	row.add_child(_user_field)
	_user_box.add_child(row)
	box.add_child(_user_box)
	_user_hint = _small("", 12, PlayUi.MUTED, 600)
	_user_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_user_hint)

	if _signed_in():
		_user_field.text = _session.username
		_set_user_state(UserState.SAVED if not _session.username.is_empty() else UserState.EMPTY)
	else:
		# A username is unique across players, so it needs an account.
		_user_field.editable = false
		_user_field.placeholder_text = ""
		_set_user_state(UserState.GUEST)
	return box


func _build_right() -> VBoxContainer:
	var col := _column()
	if _signed_in():
		var session := _section("UI_ACC_SESSION", PlayUi.PURPLE)
		var out := _outline_button("UI_ACC_SIGN_OUT", PlayUi.PURPLE_DEEP)
		out.pressed.connect(_ask_sign_out)
		session.add_child(out)
		col.add_child(session)

	var danger := _section("UI_ACC_DANGER", PlayUi.RED)
	var zone := _DangerZone.new()
	var zone_col := VBoxContainer.new()
	zone_col.add_theme_constant_override("separation", 10)
	var body := _small("UI_ACC_DANGER_BODY" if _signed_in() else "UI_ACC_DANGER_BODY_GUEST", 13, DANGER_INK, 600)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zone_col.add_child(body)
	var delete := _outline_button("UI_ACC_DELETE" if _signed_in() else "UI_ACC_DELETE_GUEST", PlayUi.RED)
	delete.pressed.connect(_ask_delete)
	zone_col.add_child(delete)
	zone.add_child(zone_col)
	danger.add_child(zone)
	col.add_child(danger)
	return col


# --- Name and username ------------------------------------------------------------


enum UserState { EMPTY, TYPING, CHECKING, AVAILABLE, SAVED, INVALID, TAKEN, GUEST, OFFLINE }


func _on_name_typed() -> void:
	var key := AuthRules.validate_nickname(_name_field.text, config.nickname_min, config.nickname_max, config.blocked_words)
	var bad := not key.is_empty() and not AuthRules.clean_nickname(_name_field.text).is_empty()
	_name_hint.text = tr(key).format({"min": config.nickname_min, "max": config.nickname_max}) if bad else tr("UI_ACC_NAME_HINT")
	_name_hint.add_theme_color_override("font_color", PlayUi.RED if bad else PlayUi.MUTED)
	_style_field(_name_field, PlayUi.RED if bad else FIELD_BORDER)
	_face.nickname = AuthRules.clean_nickname(_name_field.text)
	if key.is_empty():
		_name_timer.start()
	else:
		_name_timer.stop()


## Saves the typed name to the account first; the phone's copy follows
## only once the database has it, so the two never disagree.
func _save_name() -> void:
	var nick := AuthRules.clean_nickname(_name_field.text)
	if nick == _account_name() or not AuthRules.validate_nickname(nick, config.nickname_min, config.nickname_max, config.blocked_words).is_empty():
		return
	if _session == null:
		return
	var character := _session.profile.character_id if _session.profile else ""
	var r: AuthResult = await service.save_profile(PlayerProfile.make(nick, character))
	if r.ok():
		if _session.profile:
			_session.profile.nickname = nick
		else:
			_session.profile = PlayerProfile.make(nick, character)
		store.nickname = nick
		store.save()
	elif is_inside_tree():
		_toast.show_message(tr("UI_ACC_SAVE_FAILED"))


func _on_username_typed(text: String) -> void:
	# Lower-case as they type, so the rule is shown, not just enforced.
	var lower := text.to_lower()
	if lower != text:
		var caret := _user_field.caret_column
		_user_field.text = lower
		_user_field.caret_column = caret
	_user_token += 1
	if lower.is_empty():
		# Required: an empty field is never saved; the account keeps its name.
		_user_timer.stop()
		_set_user_state(UserState.INVALID, "UI_ACC_ERR_USER_REQUIRED")
		return
	if lower == _session.username:
		_user_timer.stop()
		_set_user_state(UserState.SAVED)
		return
	var key := AuthRules.validate_username(lower, config.username_min, config.username_max,
			config.blocked_words, config.username_min_digits)
	if not key.is_empty():
		_user_timer.stop()
		_set_user_state(UserState.INVALID, key)
		return
	_set_user_state(UserState.TYPING)
	_user_timer.start()


## Checks and, when free, claims the typed username in one go.
func _check_username() -> void:
	var wanted := _user_field.text
	_user_token += 1
	var token := _user_token
	_set_user_state(UserState.CHECKING)
	var r: AuthResult = await service.save_username(wanted)
	if token != _user_token or not is_inside_tree():
		return
	if r.ok():
		_session.username = wanted
		_set_user_state(UserState.AVAILABLE)
	elif r.status == AuthResult.Status.USERNAME_TAKEN:
		_set_user_state(UserState.TAKEN)
	else:
		_set_user_state(UserState.OFFLINE)


func _username_rule_values() -> Dictionary:
	return {"min": config.username_min, "max": config.username_max, "digits": config.username_min_digits}


func _set_user_state(state: UserState, error_key: String = "") -> void:
	var rule := tr("UI_ACC_USERNAME_HINT").format(_username_rule_values())
	var border := FIELD_BORDER
	var status := ""
	var status_color := PlayUi.GREEN
	var hint := rule
	var hint_color := PlayUi.MUTED
	var tick := false
	match state:
		UserState.CHECKING:
			status = tr("UI_ACC_CHECKING")
			status_color = PlayUi.MUTED
		UserState.AVAILABLE, UserState.SAVED:
			border = PlayUi.GREEN
			status = tr("UI_ACC_AVAILABLE")
			tick = true
		UserState.INVALID:
			border = PlayUi.RED
			hint = tr(error_key).format(_username_rule_values())
			hint_color = PlayUi.RED
		UserState.TAKEN:
			border = PlayUi.RED
			status = tr("UI_ACC_TAKEN")
			status_color = PlayUi.RED
			hint = tr("UI_ACC_ERR_USER_TAKEN")
			hint_color = PlayUi.RED
		UserState.OFFLINE:
			border = PlayUi.RED
			hint = tr("UI_ACC_SAVE_FAILED")
			hint_color = PlayUi.RED
		UserState.GUEST:
			hint = tr("UI_ACC_USERNAME_GUEST")
	_user_status_icon.visible = tick
	_user_status_text.text = status
	_user_status_text.add_theme_color_override("font_color", status_color)
	_user_hint.text = hint
	_user_hint.add_theme_color_override("font_color", hint_color)
	var bg := PlayUi.WHITE if state != UserState.GUEST else PlayUi.TRACK
	_user_box.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(bg, border, 3, 12), 12, 0))


# --- Dialogs ------------------------------------------------------------------------


func _ask_sign_out() -> void:
	_dialog = PlayConfirm.new(PlayConfirm.Look.NORMAL, PlayIcon.Kind.LOGOUT,
			"UI_DLG_LOGOUT_TITLE", "UI_DLG_LOGOUT_BODY", "UI_DLG_LOGOUT_GO")
	_dialog.confirmed.connect(func() -> void:
		service.sign_out()
		_dialog.close()
		signed_out.emit())
	_open_dialog()


func _ask_delete() -> void:
	var signed := _signed_in()
	_dialog = PlayConfirm.new(PlayConfirm.Look.DANGER, PlayIcon.Kind.TRASH,
			"UI_DLG_DELETE_TITLE" if signed else "UI_DLG_DELETE_GUEST_TITLE", "UI_DLG_DELETE_BODY",
			"UI_ACC_DELETE" if signed else "UI_DLG_DELETE_GUEST_GO")
	var items := PackedStringArray()
	if signed:
		items.append(tr("UI_DLG_ITEM_PROGRESS"))
		if not _session.username.is_empty():
			items.append(tr("UI_DLG_ITEM_USERNAME").format({"username": _session.username}))
		items.append(tr("UI_DLG_ITEM_LINK").format({"provider": _provider_name()}))
	else:
		items.append(tr("UI_DLG_ITEM_NAME").format({"name": store.nickname}))
		items.append(tr("UI_DLG_ITEM_PROGRESS_PHONE"))
	_dialog.add_items(items)
	_dialog.require_word(tr("UI_DLG_DELETE_WORD"))
	var dlg := _dialog
	dlg.confirmed.connect(func() -> void:
		dlg.set_busy(true)
		if _session != null:
			var r: AuthResult = await service.delete_account()
			if not is_instance_valid(dlg):
				return
			if not r.ok():
				dlg.show_error(tr(AuthResult.error_key(r.status)))
				return
		store.forget_profile()
		dlg.close()
		deleted.emit())
	_open_dialog()


func _open_dialog() -> void:
	add_child(_dialog)
	move_child(_toast, -1)


# --- Pieces -------------------------------------------------------------------------


func _update_footer() -> void:
	# No account, no player ID.
	_footer_id.text = tr("UI_ACC_PLAYER_ID").format({"id": store.player_id()}) if _signed_in() else ""


func _provider_name() -> String:
	if _session == null:
		return "Google"
	match _session.provider:
		"apple":
			return "Apple"
		"email":
			return "Email"
	return "Google"


func _timer(action: Callable) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = TYPE_DELAY
	t.timeout.connect(action)
	add_child(t)
	return t


func _column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 22)
	return col


func _section(key: String, color: Color) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.add_child(PlayUi.heading(key, 19, color))
	return box


func _small(text: String, font_size: int, color: Color, weight: int, translate: bool = true) -> Label:
	return PlayUi.label(text, font_size, color, weight, translate)


func _field(text: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = text
	f.custom_minimum_size = Vector2(0, 42)
	f.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	f.add_theme_font_override("font", PlayUi.text_font(700))
	f.add_theme_font_size_override("font_size", 16)
	f.add_theme_color_override("font_color", PlayUi.INK)
	f.add_theme_color_override("caret_color", PlayUi.PURPLE)
	_style_field(f, FIELD_BORDER)
	return f


func _style_field(f: LineEdit, border: Color) -> void:
	f.add_theme_stylebox_override("normal", PlayUi.pad(PlayUi.box(PlayUi.WHITE, border, 3, 12), 12, 0))
	f.add_theme_stylebox_override("focus", PlayUi.pad(PlayUi.box(PlayUi.WHITE, PlayUi.PURPLE if border == FIELD_BORDER else border, 3, 12), 12, 0))


## White, 3 px border in [param color], 42 px high, text in the same colour.
func _outline_button(key: String, color: Color) -> Button:
	var b := Button.new()
	b.text = key
	b.custom_minimum_size = Vector2(0, 42)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", PlayUi.box(PlayUi.WHITE, color, 3, 12))
	b.add_theme_stylebox_override("hover", PlayUi.box(PlayUi.TRACK, color, 3, 12))
	b.add_theme_stylebox_override("pressed", PlayUi.box(PlayUi.TRACK, color, 3, 12))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(12))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", 14)
	PlayUi.set_button_text_color(b, color)
	JJUi.press_feedback(b)
	return b


## "Hubungkan": 36 px high, 3 px dark-purple border.
func _small_button(key: String) -> Button:
	var b := _outline_button(key, PlayUi.PURPLE_DEEP)
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override("font_size", 13)
	for s in ["normal", "hover", "pressed"]:
		var sb := b.get_theme_stylebox(s) as StyleBoxFlat
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
	return b


## The linked-account row: a 2 px lilac line under it.
class _ProviderRow:
	extends HBoxContainer

	func _draw() -> void:
		draw_rect(Rect2(0, size.y - 2, size.x, 2), PlayUi.TRACK)


## The danger zone: pale red with a dashed red-pink outline.
class _DangerZone:
	extends MarginContainer

	func _init() -> void:
		for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
			add_theme_constant_override(side, 14)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(PlayUi.box(AccountScreen.DANGER_BG, Color(0, 0, 0, 0), 0, 14), r)
		PlayUi.draw_dashed_rect(self, r, AccountScreen.DANGER_BORDER, 2.0, 14.0, 6.0, 4.0)
