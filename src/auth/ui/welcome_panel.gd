## Step 2: how to come in. One Google button for both signing up and
## signing in (the service knows if the account is new), Apple on iOS,
## e-mail, or play as a guest.
##
## The age band from step 1 shapes it: a child sees only guest play; a teen
## must tick "my parent or guardian allows it" before the account buttons
## work (tapping them unticked points at the tick box instead).
class_name WelcomePanel
extends AuthPanel

## "google", "apple", "email" or "guest".
signal method_chosen(method: String, button: Button)

var _band: AuthRules.AgeBand
var _consent_row: Button
var _consent_icon: JJIcon
var _consent_hint: Label
var _account_buttons: Array[Button] = []


func _init(p_config: AuthConfig, band: AuthRules.AgeBand, apple: bool, google_icon: Texture2D) -> void:
	super(p_config)
	_band = band
	add_theme_constant_override("separation", 12)
	add_child(JJUi.title(tr("AUTH_WELCOME_TITLE")))
	if band == AuthRules.AgeBand.CHILD:
		add_child(JJUi.note(tr("AUTH_CHILD_NOTE"), JJUi.NOTE_BG))
		var play := JJUi.button(tr("AUTH_CHILD_PLAY"), JJUi.Kind.PRIMARY)
		play.pressed.connect(func() -> void: method_chosen.emit("guest", play))
		add_child(play)
		add_child(make_banner())
		_add_consent()
		return

	# A teen on iOS has the longest card; the subtitle gives way.
	if not (band == AuthRules.AgeBand.TEEN and apple):
		add_child(JJUi.label(tr("AUTH_WELCOME_SUB"), JJUi.FONT_BODY, JJUi.TEXT_MUTED))
	if band == AuthRules.AgeBand.TEEN:
		_add_parent_tick()

	var google := JJUi.button(tr("AUTH_GOOGLE"), JJUi.Kind.GOOGLE, 68)
	google.icon = google_icon
	google.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	google.pressed.connect(_on_account_button.bind("google", google))
	google.set_meta("method", "google")
	add_child(google)
	_account_buttons.append(google)

	if apple:
		# TODO(release): Apple's official logo artwork goes in this button
		# (Apple design resources); until then it is text only.
		var apple_button := JJUi.button(tr("AUTH_APPLE"), JJUi.Kind.APPLE, 68)
		apple_button.pressed.connect(_on_account_button.bind("apple", apple_button))
		apple_button.set_meta("method", "apple")
		add_child(apple_button)
		_account_buttons.append(apple_button)

	var email := JJUi.button(tr("AUTH_EMAIL"), JJUi.Kind.SECONDARY, 68)
	var mail := JJIcon.new(JJIcon.Kind.MAIL)
	mail.anchor_top = 0.5
	mail.anchor_bottom = 0.5
	mail.offset_left = 24
	mail.offset_right = 58
	mail.offset_top = -17
	mail.offset_bottom = 17
	email.add_child(mail)
	email.pressed.connect(_on_account_button.bind("email", email))
	email.set_meta("method", "email")
	add_child(email)
	_account_buttons.append(email)

	add_child(make_banner())
	add_child(_divider(tr("AUTH_OR")))

	var guest := JJUi.button(tr("AUTH_GUEST"), JJUi.Kind.LINK, 60)
	guest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	guest.pressed.connect(func() -> void: method_chosen.emit("guest", guest))
	add_child(guest)
	_add_consent()
	_refresh_gate()


## Presses the button for [param method] as a tap would (dev demos, tests).
func press(method: String) -> void:
	for b in _account_buttons:
		if b.get_meta("method", "") == method:
			b.pressed.emit()
			return


func _on_account_button(method: String, button: Button) -> void:
	if _band == AuthRules.AgeBand.TEEN and not _consent_row.button_pressed:
		_consent_hint.visible = true
		JJUi.shake(_consent_row)
		return
	method_chosen.emit(method, button)


func _add_parent_tick() -> void:
	_consent_row = Button.new()
	_consent_row.toggle_mode = true
	_consent_row.text = tr("AUTH_TEEN_CONSENT")
	_consent_row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_consent_row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_consent_row.custom_minimum_size = Vector2(0, 64)
	_consent_row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_consent_row.add_theme_font_size_override("font_size", 20)
	var plain := JJUi.box(JJUi.NOTE_BG, Color(JJPalette.INK, 0.25), 2, 14)
	var hover := JJUi.box(Color("fff0bd"), Color(JJPalette.INK, 0.4), 2, 14)
	for s in [plain, hover]:
		s.content_margin_left = 62
		s.content_margin_right = 14
		s.content_margin_top = 6
		s.content_margin_bottom = 6
	_consent_row.add_theme_stylebox_override("normal", plain)
	_consent_row.add_theme_stylebox_override("hover", hover)
	_consent_row.add_theme_stylebox_override("pressed", plain)
	_consent_row.add_theme_stylebox_override("hover_pressed", hover)
	_consent_row.add_theme_stylebox_override("focus", JJUi.focus_ring(14))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_consent_row.add_theme_color_override(c, JJPalette.INK)
	_consent_row.offset_transform_enabled = true
	_consent_icon = JJIcon.new(JJIcon.Kind.BOX)
	_consent_icon.anchor_top = 0.5
	_consent_icon.anchor_bottom = 0.5
	_consent_icon.offset_left = 14
	_consent_icon.offset_right = 50
	_consent_icon.offset_top = -18
	_consent_icon.offset_bottom = 18
	_consent_row.add_child(_consent_icon)
	_consent_row.toggled.connect(func(on: bool) -> void:
		_consent_icon.kind = JJIcon.Kind.BOX_CHECKED if on else JJIcon.Kind.BOX
		JJUi.pop(_consent_icon, 0.6, 0.2)
		if on:
			_consent_hint.visible = false
		_refresh_gate())
	add_child(_consent_row)
	_consent_hint = JJUi.label(tr("AUTH_TEEN_NEED"), 19, JJUi.ERROR_TEXT, true)
	_consent_hint.visible = false
	add_child(_consent_hint)


## Account buttons look faded until a teen ticks the box (they still take
## the tap, to point at the box).
func _refresh_gate() -> void:
	var open := _band != AuthRules.AgeBand.TEEN or _consent_row.button_pressed
	for b in _account_buttons:
		b.modulate.a = 1.0 if open else 0.45


func _add_consent() -> void:
	var line := JJUi.label(tr("AUTH_CONSENT"), 17, JJUi.TEXT_MUTED)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(line)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for pair in [["AUTH_TERMS", config.terms_url], ["AUTH_PRIVACY", config.privacy_url]]:
		var link := JJUi.button(tr(pair[0]), JJUi.Kind.LINK, 46)
		link.add_theme_font_size_override("font_size", 18)
		link.autowrap_mode = TextServer.AUTOWRAP_OFF
		var url: String = pair[1]
		link.pressed.connect(func() -> void: open_link(url))
		row.add_child(link)
	add_child(row)


static func _divider(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for i in 2:
		var line := ColorRect.new()
		line.color = Color(JJPalette.INK, 0.2)
		line.custom_minimum_size = Vector2(0, 3)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(line)
		if i == 0:
			var word := JJUi.label(text, 18, JJUi.TEXT_MUTED, true)
			word.autowrap_mode = TextServer.AUTOWRAP_OFF
			row.add_child(word)
	return row
