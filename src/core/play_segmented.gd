## A row of options where exactly one is chosen (rounds 3/5/7/9, language,
## graphics quality). The chosen one is orange; the rest sit on a lilac
## track. An option can be disabled with a small note under it
## ("segera hadir").
##
## Example:
##   var rounds := PlaySegmented.new(["3", "5", "7", "9"], 1)
##   rounds.changed.connect(func(i: int) -> void: print(i))
class_name PlaySegmented
extends PanelContainer

## Emitted when the player picks another option (not on [method select]).
signal changed(index: int)

var _buttons: Array[Button] = []
var _selected: int = -1


## Option height, text size and corner radius; the settings panel uses the
## prototype's smaller 34 / 13 / 9.
var option_height: int = 46
var font_size: int = PlayUi.FONT_SMALL
var option_radius: int = 11


## [param options] are texts or translation keys. [param translate] false
## shows them as typed (numbers, language names). [param compact] uses the
## prototype's settings-panel size (34 px high, 13 px text).
func _init(options: PackedStringArray, selected: int = 0, translate: bool = true, compact: bool = false) -> void:
	if compact:
		option_height = 34
		font_size = 13
		option_radius = 9
	add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.TRACK, Color(0, 0, 0, 0), 0, 14), 4, 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, option_height)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if not translate:
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_style(b)
		b.pressed.connect(_on_pressed.bind(i))
		row.add_child(b)
		_buttons.append(b)
	select(selected)


## Chooses option [param index] without emitting [signal changed].
func select(index: int) -> void:
	_selected = clampi(index, 0, _buttons.size() - 1)
	_buttons[_selected].set_pressed_no_signal(true)
	for i in _buttons.size():
		if i != _selected:
			_buttons[i].set_pressed_no_signal(false)


func selected() -> int:
	return _selected


## Greys out option [param index]; [param note] is a key shown under it.
func disable_option(index: int, note: String = "") -> void:
	var b := _buttons[index]
	b.disabled = true
	b.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	if not note.is_empty():
		b.text = "%s\n%s" % [tr(b.text), tr(note)]
		b.add_theme_font_size_override("font_size", 14)


## The button for option [param index] (for focus and screenshots).
func button(index: int) -> Button:
	return _buttons[index]


func _on_pressed(index: int) -> void:
	if index == _selected:
		return
	_selected = index
	changed.emit(index)


func _style(b: Button) -> void:
	var off := PlayUi.pad(PlayUi.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, option_radius), 8, 2)
	var hover := PlayUi.pad(PlayUi.box(Color(PlayUi.WHITE, 0.7), Color(0, 0, 0, 0), 0, option_radius), 8, 2)
	var on := PlayUi.pad(PlayUi.box(PlayUi.ORANGE_DARK, Color(0, 0, 0, 0), 0, option_radius), 8, 2)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(option_radius))
	b.add_theme_font_override("font", PlayUi.text_font(700))
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(c, PlayUi.MUTED)
	b.add_theme_color_override("font_pressed_color", PlayUi.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", PlayUi.WHITE)
	b.add_theme_color_override("font_disabled_color", PlayUi.DISABLED_TEXT)
	JJUi.press_feedback(b)
