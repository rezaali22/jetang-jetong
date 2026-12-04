## A confirm dialog over a darkened screen, as in the prototype's "Keluar
## dari akun?" and "Hapus akun permanen?": an icon in a soft circle, a
## title, a line of text, an optional list of what will be lost, an
## optional "type HAPUS" box, then Batal and the action.
##
## The action button stays disabled until the typed word matches (when
## one is asked for). While the action runs, call [method set_busy];
## on failure, [method show_error].
##
## Example:
##   var dlg := PlayConfirm.new(PlayConfirm.Look.DANGER, PlayIcon.Kind.TRASH,
##           "UI_DLG_DELETE_TITLE", "UI_DLG_DELETE_BODY", "UI_DLG_DELETE_GO")
##   dlg.add_items([tr("UI_DLG_DELETE_ITEM_PROGRESS")])
##   dlg.require_word(tr("UI_DLG_DELETE_WORD"))
##   dlg.confirmed.connect(_on_delete)
##   add_child(dlg)
class_name PlayConfirm
extends Control

## The action was pressed (and the word matched).
signal confirmed
## Batal, a tap outside, Back or Escape.
signal cancelled

enum Look {
	## Orange action, ink title ("Keluar").
	NORMAL,
	## Red action, red title, pale red list ("Hapus akun").
	DANGER,
}

const WIDTH := 480.0
const VEIL := Color(0.047, 0.016, 0.11, 0.66)
const DANGER_SOFT := Color("fde2e2")
const DANGER_LIST := Color("fff4f4")
const DANGER_INK := Color("6b2a2a")
const DANGER_OFF_BG := Color("f3d2d2")
const DANGER_OFF_TEXT := Color("a05252")
const NORMAL_SOFT := Color("fde6d5")

var _look: Look
var _box: VBoxContainer
var _body_at: int = 0
var _list: VBoxContainer
var _word: String = ""
var _field: LineEdit
var _error: Label
## Only the action button; Back and taps outside do nothing.
var _alert := false
var _cancel: Button
var _go: Button
var _go_key: String
var _busy: bool = false
var _dialog: PanelContainer


## [param title_key], [param body_key] and [param go_key] are translation
## keys (or already-translated text).
func _init(look: Look, icon: PlayIcon.Kind, title_key: String, body_key: String, go_key: String) -> void:
	_look = look
	_go_key = go_key
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = VEIL
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and not _busy:
			_cancel_now())
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_dialog = PanelContainer.new()
	_dialog.custom_minimum_size = Vector2(WIDTH, 0)
	var look_box := PlayUi.box(PlayUi.CARD, Color(0, 0, 0, 0), 0, 24)
	look_box.shadow_color = Color(0, 0, 0, 0.35)
	look_box.shadow_size = 20
	look_box.shadow_offset = Vector2(0, 16)
	look_box.content_margin_left = 32
	look_box.content_margin_right = 32
	look_box.content_margin_top = 28
	look_box.content_margin_bottom = 28
	_dialog.add_theme_stylebox_override("panel", look_box)
	_dialog.offset_transform_enabled = true
	center.add_child(_dialog)
	KeyboardAvoider.keep_visible(_dialog)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	_dialog.add_child(_box)

	var danger := look == Look.DANGER
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(64, 64)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", PlayUi.box(DANGER_SOFT if danger else NORMAL_SOFT, Color(0, 0, 0, 0), 0, 999))
	PlayUi.add_icon(badge, icon, PlayUi.RED if danger else PlayUi.ORANGE_DARK, 0.25)
	_box.add_child(badge)
	var title := PlayUi.heading(title_key, 28, PlayUi.RED if danger else PlayUi.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	var body := PlayUi.label(body_key, 15, PlayUi.MUTED, 600, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(body)
	_body_at = _box.get_child_count()

	_error = PlayUi.label("", 14, PlayUi.RED, 700, false, true)
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.visible = false
	_box.add_child(_error)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_cancel = _button("UI_DLG_CANCEL", PlayUi.WHITE, PlayUi.PURPLE_DEEP, PlayUi.LINE)
	_cancel.pressed.connect(_cancel_now)
	row.add_child(_cancel)
	_go = _button(go_key, PlayUi.RED if danger else PlayUi.ORANGE_DARK, PlayUi.WHITE, Color(0, 0, 0, 0))
	_go.add_theme_stylebox_override("disabled", PlayUi.box(DANGER_OFF_BG if danger else PlayUi.DISABLED_BG, Color(0, 0, 0, 0), 0, 14))
	_go.add_theme_color_override("font_disabled_color", DANGER_OFF_TEXT if danger else PlayUi.DISABLED_TEXT)
	_go.pressed.connect(_go_now)
	row.add_child(_go)
	_box.add_child(row)


func _ready() -> void:
	JJUi.pop(_dialog, 0.92, 0.2)
	_dialog.resized.connect(func() -> void: _dialog.offset_transform_pivot = _dialog.size * 0.5)
	if _field:
		_field.grab_focus()
	elif get_viewport() and get_viewport().gui_get_focus_owner() != null:
		(_go if _alert else _cancel).grab_focus()


## Adds the "what will be lost" list, one line per item, each with a red ✕.
func add_items(items: PackedStringArray) -> void:
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(DANGER_LIST, Color(0, 0, 0, 0), 0, 12), 16, 12))
	panel.add_child(_list)
	for item in items:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var x := PlayIcon.new(PlayIcon.Kind.CLOSE, PlayUi.RED)
		x.custom_minimum_size = Vector2(16, 16)
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(x)
		line.add_child(PlayUi.label(item, 14, DANGER_INK, 700, false))
		_list.add_child(line)
	_box.add_child(panel)
	_box.move_child(panel, _body_at)
	_body_at += 1


## Makes this an alert: one button (the action), no Batal, and Back or a
## tap outside does not close it. The player has to read it and press it.
func alert_only() -> void:
	_alert = true
	_cancel.visible = false


## Asks the player to type [param word] before the action unlocks.
func require_word(word: String) -> void:
	_word = word.to_upper()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.add_child(PlayUi.label(tr("UI_DLG_TYPE_WORD").format({"word": _word}), 13, PlayUi.MUTED, 700, false))
	_field = LineEdit.new()
	_field.placeholder_text = _word
	_field.custom_minimum_size = Vector2(0, 44)
	_field.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_field.accessibility_name = tr("UI_DLG_TYPE_WORD").format({"word": _word})
	_field.add_theme_font_override("font", PlayUi.text_font(700))
	_field.add_theme_font_size_override("font_size", 16)
	_field.add_theme_color_override("font_color", PlayUi.INK)
	_field.add_theme_color_override("font_placeholder_color", Color("8a7fa6"))
	_field.add_theme_color_override("caret_color", PlayUi.PURPLE)
	_field.add_theme_stylebox_override("normal", PlayUi.pad(PlayUi.box(PlayUi.WHITE, PlayUi.LINE, 2, 12), 12, 4))
	_field.add_theme_stylebox_override("focus", PlayUi.pad(PlayUi.box(PlayUi.WHITE, PlayUi.PURPLE, 2, 12), 12, 4))
	_field.text_changed.connect(func(_t: String) -> void: _sync())
	_field.text_submitted.connect(func(_t: String) -> void:
		if not _go.disabled:
			_go_now())
	col.add_child(_field)
	_box.add_child(col)
	_box.move_child(col, _body_at)
	_body_at += 1
	_sync()


## Locks both buttons and shows "Sebentar..." on the action while it runs.
func set_busy(on: bool) -> void:
	_busy = on
	_cancel.disabled = on
	_go.text = "UI_DLG_WAIT" if on else _go_key
	_sync()


## Shows [param text] (translated) above the buttons and unlocks them.
func show_error(text: String) -> void:
	set_busy(false)
	_error.text = text
	_error.visible = true
	JJUi.shake(_dialog)


## Closes the dialog (after the caller has acted on [signal confirmed]).
func close() -> void:
	queue_free()


## True while the action runs (Back is ignored then).
func busy() -> bool:
	return _busy


func _sync() -> void:
	var word_ok := _word.is_empty() or (_field and _field.text.strip_edges().to_upper() == _word)
	_go.disabled = _busy or not word_ok
	_go.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _go.disabled else Control.CURSOR_FORBIDDEN


func _go_now() -> void:
	if _go.disabled:
		return
	confirmed.emit()


func _cancel_now() -> void:
	if _busy or _alert:
		return
	cancelled.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		_cancel_now()


func _button(key: String, bg: Color, fg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = key
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bw := 2 if border.a > 0 else 0
	b.add_theme_stylebox_override("normal", PlayUi.box(bg, border, bw, 14))
	b.add_theme_stylebox_override("hover", PlayUi.box(bg.lightened(0.08), border, bw, 14))
	b.add_theme_stylebox_override("pressed", PlayUi.box(bg.darkened(0.06), border, bw, 14))
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(14))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", 16)
	PlayUi.set_button_text_color(b, fg)
	JJUi.press_feedback(b)
	return b
