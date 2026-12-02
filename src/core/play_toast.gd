## A short message that slides up at the bottom of the screen and leaves
## by itself ("Kode disalin", "Segera hadir"). Add it last so it draws on
## top; it never blocks taps.
##
## Example:
##   var toast := PlayToast.new()
##   add_child(toast)
##   toast.show_message(tr("UI_COPIED"))
class_name PlayToast
extends PanelContainer

## How long a message stays, in seconds.
var hold_seconds: float = 2.0

var _label: Label
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.INK, PlayUi.ORANGE, 2, 14), 22, 10))
	_label = PlayUi.label("", 20, PlayUi.WHITE, 700, false)
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -28
	visible = false
	# 4.7 moved the live-region enum to AccessibilityServer.
	accessibility_live = AccessibilityServer.LIVE_POLITE


## Shows [param text] (already translated) for [member hold_seconds].
func show_message(text: String) -> void:
	_label.text = text
	visible = true
	reset_size()
	modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(self, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(func() -> void: visible = false)


## The message on screen now, or "" (tests, screenshots).
func message() -> String:
	return _label.text if visible else ""
