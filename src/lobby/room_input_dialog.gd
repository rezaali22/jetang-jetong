## A small card over the screen with one field: the room code ("Gabung
## pakai kode", from the prototype's join modal: big spaced capitals) or a
## friend's @username ("Undang teman"). The field only takes characters
## that can be valid, and the button lights up once the text could be
## right. The caller does the network call and answers with
## [method set_busy] / [method show_error] / [method close].
##
## Example:
##   var dlg := RoomInputDialog.code_entry(config)
##   dlg.submitted.connect(func(code: String) -> void:
##       dlg.set_busy(true)
##       var r: RoomResult = await service.join_room(code, nick)
##       if r.ok(): dlg.close() else: dlg.show_error(tr(r.message_key())))
##   add_child(dlg)
class_name RoomInputDialog
extends Control

## The player pressed the button (or Enter) with [param text].
signal submitted(text: String)
## The dialog went away without a result (X, Back, tap outside).
signal dismissed

enum Kind { CODE, USERNAME }

const WIDTH := 460.0
const VEIL := Color(0.078, 0.039, 0.169, 0.62)
const USERNAME_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789_"

var kind: Kind
var _alphabet: String
var _min_length: int
var _max_length: int
var _field: LineEdit
var _error: Label
var _go: Button
var _card: PanelContainer
var _busy := false


## The room-code card. The code's letters and length come from [param config].
static func code_entry(config: LobbyConfig) -> RoomInputDialog:
	return RoomInputDialog.new(Kind.CODE, config.code_alphabet, config.code_length, config.code_length)


## The invite card: a @username of [param min_len] to [param max_len]
## characters (auth_config.tres).
static func username_entry(min_len: int, max_len: int) -> RoomInputDialog:
	return RoomInputDialog.new(Kind.USERNAME, USERNAME_CHARS, min_len, max_len)


func _init(p_kind: Kind, alphabet: String, min_length: int, max_length: int) -> void:
	kind = p_kind
	_alphabet = alphabet
	_min_length = min_length
	_max_length = max_length
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = VEIL
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and not _busy:
			_dismiss())
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(WIDTH, 0)
	var look := PlayUi.box(Color("f5f2fb"), Color(0, 0, 0, 0), 0, 24)
	look.shadow_color = Color(0, 0, 0, 0.35)
	look.shadow_size = 20
	look.shadow_offset = Vector2(0, 16)
	PlayUi.pad(look, 36, 30)
	_card.add_theme_stylebox_override("panel", look)
	center.add_child(_card)
	KeyboardAvoider.keep_visible(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_card.add_child(col)

	var code := kind == Kind.CODE
	var title := PlayUi.heading("UI_JOIN_TITLE" if code else "UI_INVITE_TITLE", 34, PlayUi.PURPLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := PlayUi.label("UI_JOIN_SUB" if code else "UI_INVITE_SUB", PlayUi.FONT_SMALL, PlayUi.MUTED, 600, true, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	col.add_child(_gap(12))
	col.add_child(PlayUi.label("UI_JOIN_LABEL" if code else "UI_INVITE_LABEL", 14, PlayUi.MUTED, 700))

	_field = PlayUi.field("" if code else "@username")
	_field.max_length = _max_length
	_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	if code:
		_field.custom_minimum_size = Vector2(0, 76)
		_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var spaced := FontVariation.new()
		spaced.base_font = PlayUi.display_font(800)
		spaced.spacing_glyph = 14
		_field.add_theme_font_override("font", spaced)
		_field.add_theme_font_size_override("font_size", 44)
		_field.placeholder_text = "•".repeat(_max_length)
	_field.text_changed.connect(_on_text)
	_field.text_submitted.connect(func(_t: String) -> void: _submit())
	col.add_child(_field)

	_error = PlayUi.label("", 15, PlayUi.RED, 700, false, true)
	_error.custom_minimum_size = Vector2(0, 26)
	col.add_child(_error)
	_go = PlayUi.button("UI_JOIN_GO" if code else "UI_INVITE_GO", PlayUi.Kind.PRIMARY, 60)
	UiSfxPlayer.mark(_go, UiSfxPlayer.Kind.SELECT)
	_go.pressed.connect(_submit)
	col.add_child(_go)
	var hint := PlayUi.label("UI_JOIN_HINT" if code else "UI_INVITE_HINT", 13, PlayUi.MUTED, 600, true, true)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)

	var x := PlayUi.back_button("UI_DLG_CLOSE", PlayIcon.Kind.CLOSE)
	x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_card.add_child(x)
	# A PanelContainer stretches its children; this one sits in the corner.
	x.size_flags_horizontal = Control.SIZE_SHRINK_END
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.pressed.connect(_dismiss)
	_sync()


func _ready() -> void:
	JJUi.pop(_card, 0.92, 0.2)
	_card.resized.connect(func() -> void: _card.offset_transform_pivot = _card.size * 0.5)
	_field.grab_focus()


## The text as it would be sent (code upper-case, username without "@").
func value() -> String:
	return _field.text


## Sets the field (screenshots, a code from an invite link).
func set_value(text: String) -> void:
	_field.text = clean(text)
	_field.caret_column = _field.text.length()
	_sync()


## Greys the card out while the caller waits for the server.
func set_busy(on: bool) -> void:
	_busy = on
	_field.editable = not on
	_go.text = "UI_WAIT" if on else ("UI_JOIN_GO" if kind == Kind.CODE else "UI_INVITE_GO")
	_sync()


## A red line under the field, and a shake.
func show_error(text: String) -> void:
	set_busy(false)
	_error.text = text
	PlayUi.set_field_error(_field, true)
	JJUi.shake(_field)


func close() -> void:
	queue_free()


## The Back key closes the card (unless it is waiting). Returns true.
func handle_back() -> bool:
	if not _busy:
		_dismiss()
	return true


## [param text] with only the characters this field takes.
func clean(text: String) -> String:
	var t := text.strip_edges()
	if kind == Kind.CODE:
		t = t.to_upper()
	else:
		t = t.to_lower().trim_prefix("@")
	var out := ""
	for ch in t:
		if _alphabet.contains(ch):
			out += ch
	return out.left(_max_length)


func _on_text(text: String) -> void:
	var c := clean(text)
	if c != text:
		var at := _field.caret_column
		_field.text = c
		_field.caret_column = mini(at, c.length())
	_error.text = ""
	PlayUi.set_field_error(_field, false)
	_sync()


func _sync() -> void:
	var n := _field.text.length()
	_go.disabled = _busy or n < _min_length or n > _max_length


func _submit() -> void:
	if _go.disabled:
		return
	submitted.emit(_field.text)


func _dismiss() -> void:
	dismissed.emit()
	queue_free()


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		handle_back()
