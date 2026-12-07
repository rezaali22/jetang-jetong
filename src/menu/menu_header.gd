## The top row of the full-screen menu pages ("PILIH MINIGAME", "LAWAN
## BOT"): a purple back button, the page title in big orange letters with a
## white outline, and a purple pill on the right saying which mode this is.
##
## Example:
##   var header := MenuHeader.new("UI_PICK_TITLE", tr("UI_MENU_SOLO"))
##   header.back_pressed.connect(_close)
##   page.add_child(header)
class_name MenuHeader
extends HBoxContainer

signal back_pressed

const TITLE_SIZE := 52

var _chip_label: Label
var _chip: PanelContainer


## [param title_key] is a translation key; [param chip_text] is shown as
## given ("" hides the pill); [param title_size] is the title's text size.
## [param back_side] is the back button's side; [param title_outline] and
## [param title_drop] are the title's white outline and shadow drop in px.
func _init(title_key: String, chip_text: String = "", title_size: int = TITLE_SIZE,
		back_side: int = PlayUi.TAP, title_outline: int = 12, title_drop: int = 6) -> void:
	add_theme_constant_override("separation", 16)
	var back := PlayUi.icon_button(PlayIcon.Kind.BACK, "UI_BACK", back_side)
	back.pressed.connect(func() -> void: back_pressed.emit())
	UiSfxPlayer.mark(back, UiSfxPlayer.Kind.CLICK)
	add_child(back)
	var title := PlayUi.heading(title_key, title_size, PlayUi.ORANGE)
	title.uppercase = true
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_theme_color_override("font_outline_color", PlayUi.WHITE)
	title.add_theme_constant_override("outline_size", title_outline)
	title.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", title_drop)
	title.add_theme_constant_override("shadow_outline_size", title_outline)
	add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spacer)
	_chip = PanelContainer.new()
	_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chip.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.PURPLE, PlayUi.PURPLE_DEEP, 3, 999), 16, 4))
	_chip_label = PlayUi.heading(chip_text, 18, PlayUi.WHITE)
	_chip_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_chip.add_child(_chip_label)
	add_child(_chip)
	set_chip(chip_text)


## Changes the pill's text ("" hides it).
func set_chip(text: String) -> void:
	_chip_label.text = text
	_chip.visible = not text.is_empty()
