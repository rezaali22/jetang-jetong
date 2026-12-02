## The signed-in player's account: who they are, and the actions the
## stores require (link a guest to Google, sign out, delete the account).
## Stands in as the "home" until there is a game to go to, and says so.
## Deleting asks once more, in the same card, with the cost spelled out.
class_name AccountPanel
extends AuthPanel

signal link_google_pressed(button: Button)
signal sign_out_pressed
signal delete_confirmed(button: Button)

var _main: VBoxContainer
var _confirm: VBoxContainer


func _init(p_config: AuthConfig, session: AuthResult, google_icon: Texture2D) -> void:
	super(p_config)
	var guest := session.is_guest()
	var profile := session.profile

	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 14)
	_main.add_child(JJUi.title(tr("AUTH_ACCOUNT_TITLE")))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 18)
	var tile := ProfilePanel.make_tile(config, profile.character_id if profile else "", 96)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tile.button_pressed = true
	tile.toggle_mode = false
	tile.focus_mode = Control.FOCUS_NONE
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.add_child(tile)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(JJUi.title(profile.nickname if profile else "?", 34))
	var provider_key := "AUTH_PROVIDER_" + session.provider.to_upper()
	var via := tr(provider_key)
	if not session.email.is_empty() and not guest:
		via += "\n" + session.email
	names.add_child(JJUi.label(via, 19, JJUi.TEXT_MUTED))
	who.add_child(names)
	_main.add_child(who)
	_main.add_child(JJUi.note(tr("AUTH_ACCOUNT_PLACEHOLDER"), JJUi.NOTE_BG))
	_main.add_child(make_banner())

	if guest:
		var link := JJUi.button(tr("AUTH_LINK_GOOGLE"), JJUi.Kind.GOOGLE, 68)
		link.icon = google_icon
		link.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		link.pressed.connect(func() -> void: link_google_pressed.emit(link))
		_main.add_child(link)
	else:
		var out := JJUi.button(tr("AUTH_SIGN_OUT"), JJUi.Kind.SECONDARY, 68)
		out.pressed.connect(func() -> void: sign_out_pressed.emit())
		_main.add_child(out)
	var delete := JJUi.button(tr("AUTH_DELETE_GUEST") if guest else tr("AUTH_DELETE"), JJUi.Kind.LINK, 56)
	delete.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	JJUi.tint_link(delete, JJUi.ERROR_TEXT)
	delete.pressed.connect(ask_delete)
	_main.add_child(delete)
	add_child(_main)

	_confirm = VBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 16)
	_confirm.visible = false
	_confirm.add_child(JJUi.title(tr("AUTH_DELETE_CONFIRM_TITLE"), 36))
	_confirm.add_child(JJUi.label(tr("AUTH_DELETE_CONFIRM_BODY"), JJUi.FONT_BODY, JJPalette.INK))
	var yes := JJUi.button(tr("AUTH_DELETE_YES"), JJUi.Kind.DANGER)
	yes.pressed.connect(func() -> void: delete_confirmed.emit(yes))
	_confirm.add_child(yes)
	var no := JJUi.button(tr("AUTH_CANCEL"), JJUi.Kind.SECONDARY)
	no.pressed.connect(cancel_confirm)
	_confirm.add_child(no)
	add_child(_confirm)


## True while the delete question is showing (back closes it first).
func confirming() -> bool:
	return _confirm.visible


func cancel_confirm() -> void:
	_confirm.visible = false
	_main.visible = true


## Swaps the card to the "delete for good?" question.
func ask_delete() -> void:
	_main.visible = false
	_confirm.visible = true
	JJUi.pop(_confirm, 0.92, 0.2)
