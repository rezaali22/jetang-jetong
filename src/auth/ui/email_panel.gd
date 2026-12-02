## The e-mail form, with "Sign up" and "Sign in" as two tabs of one card so
## a player who picked the wrong one switches without retyping.
##
## Checks run when a field is left and on submit, never on every key; an
## error clears as soon as the field is edited. A known domain typo offers a
## one-tap fix ("Did you mean name@gmail.com?").
class_name EmailPanel
extends AuthPanel

enum Mode { SIGN_UP, SIGN_IN }

signal back_pressed
signal submitted(mode: Mode, email: String, password: String, button: Button)
signal forgot_pressed(email: String, button: Button)
signal field_focus(which: String)

var mode: Mode = Mode.SIGN_UP

var _tabs: Array[Button] = []
var _email: LineEdit
var _email_error: Label
var _email_fix: Button
var _fix_value: String = ""
var _password: LineEdit
var _password_error: Label
var _eye: Button
var _eye_icon: JJIcon
var _strength_row: HBoxContainer
var _strength_bars: Array[Panel] = []
var _strength_word: Label
var _forgot: Button
var _submit: Button


func _init(p_config: AuthConfig, start_mode: Mode = Mode.SIGN_UP) -> void:
	super(p_config)
	mode = start_mode
	add_theme_constant_override("separation", 16)

	# Back + tabs.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var back := JJUi.button("", JJUi.Kind.SECONDARY, 64)
	back.custom_minimum_size = Vector2(64, 64)
	back.accessibility_name = tr("AUTH_BACK")
	back.tooltip_text = tr("AUTH_BACK")
	var back_icon := JJIcon.new(JJIcon.Kind.BACK)
	back_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_icon.offset_left = 14
	back_icon.offset_right = -14
	back_icon.offset_top = 14
	back_icon.offset_bottom = -14
	back.add_child(back_icon)
	back.pressed.connect(func() -> void: back_pressed.emit())
	head.add_child(back)
	var track := PanelContainer.new()
	var ts := JJUi.box(JJUi.CHIP_BG, Color(JJPalette.INK, 0.2), 2, 20)
	ts.set_content_margin_all(5)
	track.add_theme_stylebox_override("panel", ts)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for m in [Mode.SIGN_UP, Mode.SIGN_IN]:
		var tab := JJUi.chip(tr("AUTH_TAB_SIGNUP") if m == Mode.SIGN_UP else tr("AUTH_TAB_SIGNIN"), 52)
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_stylebox_override("normal", JJUi.box(Color(1, 1, 1, 0), Color(1, 1, 1, 0), 0))
		tab.button_pressed = m == mode
		tab.pressed.connect(_set_mode.bind(m))
		tab_row.add_child(tab)
		_tabs.append(tab)
	track.add_child(tab_row)
	head.add_child(track)
	add_child(head)

	# E-mail.
	var email_box := _group()
	email_box.add_child(JJUi.label(tr("AUTH_EMAIL_LABEL"), 20, JJPalette.INK, true))
	_email = JJUi.field(tr("AUTH_EMAIL_PLACEHOLDER"), LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_email.accessibility_name = tr("AUTH_EMAIL_LABEL")
	_email.text_changed.connect(func(_t: String) -> void:
		_clear_email_error()
		_refresh_submit())
	_email.focus_exited.connect(_check_email.bind(false))
	_email.focus_entered.connect(func() -> void: field_focus.emit("email"))
	_email.text_submitted.connect(func(_t: String) -> void:
		_password.grab_focus()
		_password.edit())
	email_box.add_child(_email)
	_email_error = JJUi.label("", 19, JJUi.ERROR_TEXT, true)
	_email_error.visible = false
	email_box.add_child(_email_error)
	_email_fix = JJUi.button("", JJUi.Kind.LINK, 46)
	_email_fix.add_theme_font_size_override("font_size", 19)
	_email_fix.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_email_fix.autowrap_mode = TextServer.AUTOWRAP_OFF
	_email_fix.visible = false
	_email_fix.pressed.connect(func() -> void:
		_email.text = _fix_value
		_clear_email_error()
		_refresh_submit())
	email_box.add_child(_email_fix)
	add_child(email_box)

	# Password, with show/hide inside the field.
	var pw_box := _group()
	pw_box.add_child(JJUi.label(tr("AUTH_PASSWORD_LABEL"), 20, JJPalette.INK, true))
	_password = JJUi.field(tr("AUTH_PASSWORD_PLACEHOLDER").format({"min": config.password_min}), LineEdit.KEYBOARD_TYPE_PASSWORD)
	_password.secret = true
	_password.accessibility_name = tr("AUTH_PASSWORD_LABEL")
	for s in ["normal", "focus", "read_only"]:
		(_password.get_theme_stylebox(s) as StyleBoxFlat).content_margin_right = 74
	_password.text_changed.connect(func(_t: String) -> void:
		_set_password_error("")
		_refresh_strength()
		_refresh_submit())
	_password.focus_entered.connect(func() -> void: field_focus.emit("password"))
	_password.focus_exited.connect(func() -> void: field_focus.emit(""))
	_password.text_submitted.connect(func(_t: String) -> void: _try_submit())
	_eye = JJUi.button("", JJUi.Kind.LINK, 52)
	_eye.add_theme_stylebox_override("normal", JJUi.box(Color(1, 1, 1, 0), Color(1, 1, 1, 0), 0, 12))
	_eye.add_theme_stylebox_override("hover", JJUi.box(JJUi.CHIP_BG, Color(1, 1, 1, 0), 0, 12))
	_eye.add_theme_stylebox_override("pressed", JJUi.box(JJUi.CHIP_BG, Color(1, 1, 1, 0), 0, 12))
	_eye.anchor_left = 1.0
	_eye.anchor_right = 1.0
	_eye.anchor_bottom = 1.0
	_eye.offset_left = -66
	_eye.offset_right = -7
	_eye.offset_top = 7
	_eye.offset_bottom = -7
	_eye_icon = JJIcon.new(JJIcon.Kind.EYE)
	_eye_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_eye_icon.offset_left = 12
	_eye_icon.offset_right = -12
	_eye_icon.offset_top = 8
	_eye_icon.offset_bottom = -8
	_eye.add_child(_eye_icon)
	_eye.pressed.connect(_toggle_secret)
	_password.add_child(_eye)
	pw_box.add_child(_password)
	_password_error = JJUi.label("", 19, JJUi.ERROR_TEXT, true)
	_password_error.visible = false
	pw_box.add_child(_password_error)

	_strength_row = HBoxContainer.new()
	_strength_row.add_theme_constant_override("separation", 8)
	for i in 3:
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(54, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_strength_bars.append(bar)
		_strength_row.add_child(bar)
	_strength_word = JJUi.label("", 18, JJUi.TEXT_MUTED, true)
	_strength_word.autowrap_mode = TextServer.AUTOWRAP_OFF
	_strength_row.add_child(_strength_word)
	pw_box.add_child(_strength_row)

	_forgot = JJUi.button(tr("AUTH_FORGOT"), JJUi.Kind.LINK, 46)
	_forgot.add_theme_font_size_override("font_size", 19)
	_forgot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_forgot.autowrap_mode = TextServer.AUTOWRAP_OFF
	_forgot.pressed.connect(func() -> void:
		if _check_email(true):
			forgot_pressed.emit(AuthRules.clean_email(_email.text), _forgot))
	pw_box.add_child(_forgot)
	add_child(pw_box)

	add_child(make_banner())
	_submit = JJUi.button("", JJUi.Kind.PRIMARY)
	_submit.pressed.connect(_try_submit)
	add_child(_submit)
	_update_eye()
	_set_mode(mode)


## Switches tab and keeps what was typed.
func set_mode(m: Mode) -> void:
	_tabs[0].button_pressed = m == Mode.SIGN_UP
	_tabs[1].button_pressed = m == Mode.SIGN_IN
	_set_mode(m)


func _set_mode(m: Mode) -> void:
	mode = m
	hide_banner()
	_set_password_error("")
	_submit.text = tr("AUTH_SIGNUP_SUBMIT") if m == Mode.SIGN_UP else tr("AUTH_SIGNIN_SUBMIT")
	# The length rule only matters when making a password.
	_password.placeholder_text = tr("AUTH_PASSWORD_PLACEHOLDER").format({"min": config.password_min}) if m == Mode.SIGN_UP else tr("AUTH_PASSWORD_PLACEHOLDER_SIGNIN")
	_strength_row.visible = m == Mode.SIGN_UP
	_forgot.visible = m == Mode.SIGN_IN
	_refresh_strength()
	_refresh_submit()


func email() -> String:
	return AuthRules.clean_email(_email.text)


## Puts [param address] in the field (kept when switching from sign-up).
func set_email(address: String) -> void:
	_email.text = address
	_refresh_submit()


## Types into both fields (dev demos and tests).
func fill(address: String, password: String) -> void:
	_email.text = address
	_password.text = password
	_refresh_strength()
	_refresh_submit()


## Presses the submit button, checks included.
func submit() -> void:
	_try_submit()


## Marks the e-mail field wrong with the message for [param key].
func show_email_error(key: String) -> void:
	_email_error.text = tr(key)
	_email_error.visible = true
	JJUi.set_field_error(_email, true)
	JJUi.shake(_email)


func _try_submit() -> void:
	if _submit.disabled:
		return
	var ok := _check_email(true)
	var pw_key := AuthRules.validate_password(_password.text, config.password_min) if mode == Mode.SIGN_UP else ""
	if mode == Mode.SIGN_IN and _password.text.is_empty():
		pw_key = "AUTH_ERR_PASSWORD_EMPTY"
	_set_password_error(pw_key)
	if not pw_key.is_empty():
		JJUi.shake(_password)
		if ok:
			_password.grab_focus()
		ok = false
	if ok:
		submitted.emit(mode, email(), _password.text, _submit)


## Checks the e-mail; [param strict] also flags an empty field. Returns
## whether it is fine.
func _check_email(strict: bool) -> bool:
	if _email.text.strip_edges().is_empty() and not strict:
		return true
	var key := AuthRules.validate_email(_email.text)
	if not key.is_empty():
		show_email_error(key)
		return false
	_fix_value = AuthRules.suggest_email(_email.text, config.email_domain_fixes)
	if not _fix_value.is_empty():
		_email_fix.text = tr("AUTH_EMAIL_SUGGEST").format({"email": _fix_value})
		_email_fix.visible = true
	return true


func _clear_email_error() -> void:
	_email_error.visible = false
	_email_fix.visible = false
	JJUi.set_field_error(_email, false)


func _set_password_error(key: String) -> void:
	_password_error.visible = not key.is_empty()
	_password_error.text = tr(key).format({"min": config.password_min}) if not key.is_empty() else ""
	JJUi.set_field_error(_password, not key.is_empty())
	for s in ["normal", "focus", "read_only"]:
		(_password.get_theme_stylebox(s) as StyleBoxFlat).content_margin_right = 74


func _refresh_submit() -> void:
	_submit.disabled = _email.text.strip_edges().is_empty() or _password.text.is_empty()


func _refresh_strength() -> void:
	var score := AuthRules.password_strength(_password.text, config.password_min)
	var colors := [JJPalette.RED, JJPalette.YELLOW, JJPalette.TEAL]
	for i in 3:
		var on := score > i
		var c: Color = colors[score - 1] if score > 0 else JJUi.CHIP_BG
		_strength_bars[i].add_theme_stylebox_override("panel", JJUi.box(c if on else JJUi.CHIP_BG, Color(JJPalette.INK, 0.5 if on else 0.15), 2, 5))
	_strength_word.text = "" if _password.text.is_empty() else tr("AUTH_STRENGTH_%d" % score)


func _toggle_secret() -> void:
	_password.secret = not _password.secret
	_update_eye()


func _update_eye() -> void:
	_eye_icon.kind = JJIcon.Kind.EYE if _password.secret else JJIcon.Kind.EYE_OFF
	var label := tr("AUTH_SHOW_PASSWORD") if _password.secret else tr("AUTH_HIDE_PASSWORD")
	_eye.accessibility_name = label
	_eye.tooltip_text = label


static func _group() -> VBoxContainer:
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 6)
	return g
