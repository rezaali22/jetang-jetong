## The "Masuk dulu, yuk!" card over the darkened title, from the design
## canvas (boards Login, Login gagal, Butuh internet). Sign-in is required
## before the first game (decided 2026-12-02); there is no guest choice.
##
## Three views:
##   SIGN_IN  person badge, "Lanjutkan dengan Google", privacy line
##   FAILED   the same, with a red note and "Coba lagi dengan Google"
##            (the account chooser was closed, or the call failed)
##   OFFLINE  wifi-off badge, "Butuh internet dulu", "Coba lagi"
##
## While Google runs, the button reads "Sebentar..." (on desktop, "Lanjutkan
## di browser...", and a tap outside gives up waiting). When idle, a tap
## outside, Back and Escape close the card.
##
## Example:
##   var dlg := LoginDialog.new(service, auth_config)
##   dlg.signed_in.connect(func(r: AuthResult) -> void: _start_game())
##   dlg.dismissed.connect(func() -> void: _login = null)
##   add_child(dlg)
class_name LoginDialog
extends Control

## Google answered OK; the session is already saved. The card has closed.
signal signed_in(result: AuthResult)
## Closed without signing in (tap outside, Back, Escape).
signal dismissed
## A short message for the screen's toast (e.g. the privacy page is not up yet).
signal notice(text: String)

enum View { SIGN_IN, FAILED, OFFLINE }

const GOOGLE_ICON := "res://assets/images/auth/google_g.svg"
const WIDTH := 520.0
const VEIL := Color(0.047, 0.016, 0.11, 0.62)
const BADGE_ORANGE := Color("fde8d8")
const GOOGLE_LINE := Color("d6cfe4")
const GOOGLE_TEXT := Color("1f1f1f")
const NOTE_BG := Color("fff1f1")
const NOTE_TEXT := Color("8a2323")
const FOOT_TEXT := Color("6b5a8a")
const RETRY_SHADOW := Color("8e3a07")

var service: AuthService
var config: AuthConfig

var _view: View = View.SIGN_IN
var _busy: bool = false
var _card: PanelContainer
var _box: VBoxContainer
var _action: Button
var _action_key: String = ""
var _privacy_page: SupportPage


func _init(p_service: AuthService, p_config: AuthConfig, view: View = View.SIGN_IN) -> void:
	service = p_service
	config = p_config
	_view = view
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var veil := ColorRect.new()
	veil.color = VEIL
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_dismiss())
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(WIDTH, 0)
	var look := PlayUi.box(PlayUi.CARD, Color(0, 0, 0, 0), 0, 26)
	look.shadow_color = Color(0, 0, 0, 0.35)
	look.shadow_size = 20
	look.shadow_offset = Vector2(0, 16)
	look.content_margin_left = 36
	look.content_margin_right = 36
	look.content_margin_top = 32
	look.content_margin_bottom = 32
	_card.add_theme_stylebox_override("panel", look)
	_card.offset_transform_enabled = true
	center.add_child(_card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	_card.add_child(_box)

	# Mock sign-in is flagged in the corner, clear of the card and the title.
	if service and service.is_mock():
		var tag := PlayUi.label("AUTH_TEST_MODE", 13, PlayUi.ON_DARK_MUTED, 600)
		tag.set_anchors_preset(Control.PRESET_TOP_LEFT)
		tag.offset_left = 28
		tag.offset_top = 24
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tag)


func _ready() -> void:
	_build()
	JJUi.pop(_card, 0.92, 0.2)
	_card.resized.connect(func() -> void: _card.offset_transform_pivot = _card.size * 0.5)


## The view on show (SIGN_IN, FAILED or OFFLINE).
func view() -> View:
	return _view


## True while Google is being asked.
func busy() -> bool:
	return _busy


## Switches to [param v] and rebuilds the card.
func show_view(v: View) -> void:
	_view = v
	if is_inside_tree():
		_build()


## Asks Google, as the card's button does. Public so dev shortcuts and
## tests can drive it.
func start_sign_in() -> void:
	if _busy:
		return
	_set_busy(true)
	var result: AuthResult = await service.sign_in_google()
	if not is_inside_tree():
		return
	_set_busy(false)
	if result.ok():
		signed_in.emit(result)
		queue_free()
		return
	show_view(View.OFFLINE if result.status == AuthResult.Status.OFFLINE else View.FAILED)
	JJUi.shake(_card)


func _build() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var offline := _view == View.OFFLINE

	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(72, 72)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", PlayUi.box(PlayUi.TRACK if offline else BADGE_ORANGE, Color(0, 0, 0, 0), 0, 999))
	if offline:
		PlayUi.add_icon(badge, PlayIcon.Kind.WIFI_OFF, PlayUi.PURPLE_DEEP, 0.25)
	else:
		PlayUi.add_icon(badge, PlayIcon.Kind.USER, PlayUi.ORANGE_DARK, 0.236)
	_box.add_child(badge)

	var title := PlayUi.heading("LOGIN_OFFLINE_TITLE" if offline else "LOGIN_TITLE", 32 if offline else 34, PlayUi.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	var body := PlayUi.label("LOGIN_OFFLINE_BODY" if offline else "LOGIN_BODY", 16, PlayUi.MUTED, 600, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(body)

	if _view == View.FAILED:
		_box.add_child(_failed_note())

	if offline:
		_action = _retry_button()
	else:
		_action = google_button("LOGIN_GOOGLE_RETRY" if _view == View.FAILED else "AUTH_GOOGLE")
	_action_key = _action.text
	_action.pressed.connect(start_sign_in)
	_box.add_child(_action)

	if not offline:
		_box.add_child(_footer())

	if get_viewport() and get_viewport().gui_get_focus_owner() != null:
		_action.grab_focus.call_deferred()


func _failed_note() -> PanelContainer:
	var note := PanelContainer.new()
	note.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(NOTE_BG, Color(0, 0, 0, 0), 0, 12), 14, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	note.add_child(row)
	var icon := PlayIcon.new(PlayIcon.Kind.ALERT, PlayUi.RED)
	icon.custom_minimum_size = Vector2(20, 20)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := PlayUi.label("LOGIN_FAILED", 14, NOTE_TEXT, 700, true, true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	# Read out at once (4.7 moved the live-region enum to AccessibilityServer).
	note.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
	return note


## The white Google button: the four-colour G, then the text. Also used by
## Settings and Kelola Akun when nobody is signed in.
static func google_button(key: String) -> Button:
	var b := Button.new()
	b.text = key
	b.icon = load(GOOGLE_ICON)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_constant_override("h_separation", 12)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(0, 56)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var shadow := Vector2(0, 3)
	b.add_theme_stylebox_override("normal", _google_box(PlayUi.WHITE, shadow))
	b.add_theme_stylebox_override("hover", _google_box(Color("faf8fe"), shadow))
	b.add_theme_stylebox_override("pressed", _google_box(PlayUi.TRACK, Vector2(0, 1)))
	b.add_theme_stylebox_override("hover_pressed", _google_box(PlayUi.TRACK, Vector2(0, 1)))
	b.add_theme_stylebox_override("disabled", _google_box(PlayUi.TRACK, shadow))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(18))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", 18)
	PlayUi.set_button_text_color(b, GOOGLE_TEXT)
	b.add_theme_color_override("font_disabled_color", PlayUi.MUTED)
	JJUi.press_feedback(b)
	return b


static func _google_box(bg: Color, shadow: Vector2) -> StyleBoxFlat:
	var s := PlayUi.box(bg, GOOGLE_LINE, 2, 16, shadow, GOOGLE_LINE)
	return PlayUi.pad(s, 20, 6) as StyleBoxFlat


## The orange "Coba lagi" of the offline view.
func _retry_button() -> Button:
	var b := Button.new()
	b.text = "LOGIN_RETRY"
	b.custom_minimum_size = Vector2(0, 56)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := PlayUi.box(PlayUi.ORANGE_DARK, Color(0, 0, 0, 0), 0, 16, Vector2(0, 3), RETRY_SHADOW)
	var hover := PlayUi.box(Color("d65a0c"), Color(0, 0, 0, 0), 0, 16, Vector2(0, 3), RETRY_SHADOW)
	var pressed := PlayUi.box(Color("d65a0c"), Color(0, 0, 0, 0), 0, 16, Vector2(0, 1), RETRY_SHADOW)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", PlayUi.box(PlayUi.DISABLED_BG, Color(0, 0, 0, 0), 0, 16))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(18))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", 18)
	PlayUi.set_button_text_color(b, PlayUi.WHITE)
	b.add_theme_color_override("font_disabled_color", PlayUi.DISABLED_TEXT)
	JJUi.press_feedback(b)
	return b


## "Kami tidak akan memposting apa pun atas namamu. Kebijakan Privasi"
func _footer() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 0)
	var line := PlayUi.label("LOGIN_NO_POST", 13, FOOT_TEXT, 600)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flow.add_child(line)
	var privacy := PlayUi.link("AUTH_PRIVACY", PlayUi.PURPLE_DEEP, 13)
	# Inline with the sentence, as on the design (LinkButton draws its text
	# at the top, so a taller box would lift it off the line).
	privacy.custom_minimum_size = Vector2.ZERO
	privacy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The policy text comes from the database (table app_pages), the same
	# page Settings opens.
	privacy.pressed.connect(func() -> void:
		if config == null:
			notice.emit(tr("UI_SET_PAGE_NOT_READY"))
			return
		if is_instance_valid(_privacy_page):
			return
		var lang := TranslationServer.get_locale().left(2)
		_privacy_page = SupportPage.new("privacy", SupportPage.Kind.DOCUMENT, SupportContent.from_config(get_tree(), config),
				lang if lang in GameSettings.LANGUAGES else GameSettings.LANGUAGES[0])
		add_child(_privacy_page))
	flow.add_child(privacy)
	return flow


func _set_busy(on: bool) -> void:
	_busy = on
	if _action:
		_action.disabled = on
		var wait_key := "LOGIN_IN_BROWSER" if service and service.uses_browser() else "UI_DLG_WAIT"
		_action.text = wait_key if on else _action_key
		_action.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if on else Control.CURSOR_POINTING_HAND


## Idle: closes the card. Waiting on the browser: gives up waiting (the card
## then shows "Login dibatalkan atau gagal"). Waiting on the phone's own
## Google sheet: ignored, that sheet has its own way out.
func _dismiss() -> void:
	# Back with the privacy policy open closes the policy, not the dialog.
	if is_instance_valid(_privacy_page):
		_privacy_page.close()
		return
	if _busy:
		if service and service.uses_browser():
			service.cancel_sign_in()
		return
	dismissed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		_dismiss()
