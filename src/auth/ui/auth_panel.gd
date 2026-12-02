## Base for the content of the account card (one per step). Gives every
## step the same busy state (the tapped button spins, the rest wait) and the
## same banner for errors and notices.
class_name AuthPanel
extends VBoxContainer

enum Banner { ERROR, NOTE, SUCCESS }

## Asks the screen to show a short message (e.g. a link that has no page yet).
signal toast_requested(text: String)

var config: AuthConfig

var _banner: PanelContainer
var _banner_label: Label
var _banner_action: Button
var _banner_callback: Callable
var _busy_button: Button
var _busy_text: String = ""
var _busy_icon: Texture2D
var _busy_spinner: JJIcon
var _was_disabled: Dictionary = {}


func _init(p_config: AuthConfig) -> void:
	config = p_config
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## The banner sits wherever a subclass adds it ([method make_banner]).
func make_banner() -> PanelContainer:
	_banner = PanelContainer.new()
	_banner.visible = false
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_banner_label = JJUi.label("", 20)
	_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(_banner_label)
	_banner_action = JJUi.button("", JJUi.Kind.SECONDARY, 52)
	_banner_action.add_theme_font_size_override("font_size", 19)
	_banner_action.autowrap_mode = TextServer.AUTOWRAP_OFF
	_banner_action.visible = false
	_banner_action.pressed.connect(func() -> void:
		if _banner_callback.is_valid():
			_banner_callback.call())
	box.add_child(_banner_action)
	_banner.add_child(box)
	return _banner


## Shows [param text] in the banner. With [param action_text] a button
## runs [param action].
func show_banner(text: String, kind: Banner = Banner.ERROR, action_text: String = "",
		action: Callable = Callable()) -> void:
	if _banner == null:
		toast_requested.emit(text)
		return
	var bg := JJUi.ERROR_BG
	var fg := JJUi.ERROR_TEXT
	match kind:
		Banner.NOTE:
			bg = JJUi.NOTE_BG
			fg = JJPalette.INK
		Banner.SUCCESS:
			bg = Color("dff5f1")
			fg = JJUi.SUCCESS_TEXT
	var s := JJUi.box(bg, Color(fg, 0.5), 2, 14)
	s.content_margin_left = 16
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	_banner.add_theme_stylebox_override("panel", s)
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", fg)
	_banner_action.visible = not action_text.is_empty()
	_banner_action.text = action_text
	_banner_callback = action
	var was_visible := _banner.visible
	_banner.visible = true
	if not was_visible:
		JJUi.pop(_banner, 0.9, 0.2)
	else:
		JJUi.shake(_banner)


func hide_banner() -> void:
	if _banner:
		_banner.visible = false


## While busy, [param button] shows a spinner and "One moment..." and every
## other button waits. Fields become read-only.
func set_busy(on: bool, button: Button = null) -> void:
	if on:
		_was_disabled.clear()
		for b in find_children("*", "BaseButton", true, false):
			_was_disabled[b] = b.disabled
			if b != button:
				b.disabled = true
		for f in find_children("*", "LineEdit", true, false):
			f.editable = false
		if button:
			_busy_button = button
			_busy_text = button.text
			# The spinner takes the icon's place (the Google G would hide it).
			_busy_icon = button.icon
			button.icon = null
			button.text = tr("AUTH_BUSY")
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.focus_mode = Control.FOCUS_NONE
			_busy_spinner = JJIcon.new(JJIcon.Kind.SPINNER, button.get_theme_color("font_color"))
			_busy_spinner.anchor_top = 0.5
			_busy_spinner.anchor_bottom = 0.5
			_busy_spinner.offset_left = 20
			_busy_spinner.offset_right = 54
			_busy_spinner.offset_top = -17
			_busy_spinner.offset_bottom = 17
			button.add_child(_busy_spinner)
	else:
		for b in _was_disabled:
			if is_instance_valid(b):
				b.disabled = _was_disabled[b]
		_was_disabled.clear()
		for f in find_children("*", "LineEdit", true, false):
			f.editable = true
		if is_instance_valid(_busy_button):
			_busy_button.text = _busy_text
			_busy_button.icon = _busy_icon
			_busy_button.mouse_filter = Control.MOUSE_FILTER_STOP
			_busy_button.focus_mode = Control.FOCUS_ALL
		if is_instance_valid(_busy_spinner):
			_busy_spinner.queue_free()
		_busy_button = null


## Puts keyboard focus on the first control that takes it (keyboard and
## gamepad players start in the card, not nowhere).
func focus_first() -> void:
	for c in find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.is_visible_in_tree():
			ctl.grab_focus()
			return


## Opens [param url], or says the page is not ready yet when it is empty.
func open_link(url: String) -> void:
	if url.is_empty():
		toast_requested.emit(tr("AUTH_LINK_SOON"))
	else:
		OS.shell_open(url)
