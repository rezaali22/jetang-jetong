## Keeps the text field being typed in above the phone's on-screen keyboard.
## While a [LineEdit] or [TextEdit] has focus and the keyboard is up, the
## whole screen glides up just far enough (the viewport's canvas
## transform), and glides back down when the keyboard closes. Every form in
## the game gets this without code of its own.
##
## What stays in view, first that fits above the keyboard:
##   1. the nearest container marked with [method keep_visible] (a dialog
##      card: field, error line and button together);
##   2. the field plus room for the button under it;
##   3. the field alone (for a [TextEdit], the line with the caret).
##
## Runs as the KeyboardPan autoload (project.godot). Fields inside a
## [CanvasLayer] are left alone (the canvas transform does not move them).
## Dev: --fake-keyboard=<px> pretends a keyboard that tall is up whenever a
## field has focus, to see the effect on desktop; --focus-field-after=<s>
## focuses the first visible field after that many seconds.
##
## Example (a dialog that should rise as a whole when it fits):
##   KeyboardAvoider.keep_visible(card)
class_name KeyboardAvoider
extends Node

const KEEP_META := &"keyboard_keep_visible"
const FAKE_ARG := "--fake-keyboard="
const FOCUS_ARG := "--focus-field-after="
## Gap kept between what stays in view and the keyboard (stage pixels).
const MARGIN := 16.0
## Room under a field for its button when the whole card does not fit.
const BELOW := 84.0
## How quickly the screen follows the keyboard (per second; higher is snappier).
const FOLLOW := 14.0

## How far the screen is moved up right now (stage pixels).
var shift: float = 0.0
var _fake_px: float = 0.0
var _moved := false
## Last keyboard height logged (window pixels), so the log line shows only
## when it changes.
var _logged_px := -1
## Dev only: a grey block where the pretend keyboard is.
var _fake_block: ColorRect


## Marks [param c] (a dialog card, a form) to be kept in view as a whole
## while one of its fields is typed in, when it fits above the keyboard.
static func keep_visible(c: Control) -> void:
	c.set_meta(KEEP_META, true)


## How far to move the screen up so one of [param rects] (best first) sits
## above [param keyboard_top]. [param top] is the screen's top edge. When
## none fits, the last one's top goes to the top of the screen.
static func shift_for(rects: Array[Rect2], keyboard_top: float, top: float) -> float:
	if rects.is_empty():
		return 0.0
	var room := keyboard_top - top - 2.0 * MARGIN
	for r in rects:
		if r.size.y <= room:
			return maxf(0.0, r.end.y + MARGIN - keyboard_top)
	return maxf(0.0, rects[-1].position.y - top - MARGIN)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(FAKE_ARG):
			_fake_px = float(arg.trim_prefix(FAKE_ARG))
			var layer := CanvasLayer.new()
			layer.layer = 127
			add_child(layer)
			_fake_block = ColorRect.new()
			_fake_block.color = Color(0.16, 0.16, 0.18, 0.96)
			_fake_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_fake_block.visible = false
			layer.add_child(_fake_block)
		elif arg.begins_with(FOCUS_ARG):
			get_tree().create_timer(float(arg.trim_prefix(FOCUS_ARG))).timeout.connect(_focus_first_field)


func _process(delta: float) -> void:
	var target := _target_shift()
	if _fake_block:
		var focus := get_viewport().gui_get_focus_owner()
		var h := _keyboard_height()
		var screen := get_viewport().get_visible_rect()
		_fake_block.visible = focus is LineEdit or focus is TextEdit
		_fake_block.position = Vector2(screen.position.x, screen.end.y - h)
		_fake_block.size = Vector2(screen.size.x, h)
	if absf(target - shift) < 0.5:
		shift = target
	else:
		shift = lerpf(shift, target, 1.0 - exp(-FOLLOW * delta))
	# Leave the canvas transform alone unless this node moved it.
	if shift == 0.0 and not _moved:
		return
	var vp := get_viewport()
	var t := vp.canvas_transform
	t.origin.y = -shift
	vp.canvas_transform = t
	_moved = shift != 0.0


func _target_shift() -> float:
	var vp := get_viewport()
	var focus := vp.gui_get_focus_owner()
	if not (focus is LineEdit or focus is TextEdit) or not focus.is_visible_in_tree():
		return 0.0
	var layer := focus.get_canvas_layer_node()
	if layer != null and not layer.follow_viewport_enabled:
		return 0.0
	var height := _keyboard_height()
	if height <= 0.0:
		return 0.0
	var screen := vp.get_visible_rect()
	return shift_for(_rects_for(focus), screen.end.y - height, screen.position.y)


## The keyboard's height in stage pixels (0 when it is down).
func _keyboard_height() -> float:
	var px := _fake_px if _fake_px > 0.0 else float(DisplayServer.virtual_keyboard_get_height())
	if int(px) != _logged_px:
		# One line per change; logcat shows it when a field still hides.
		_logged_px = int(px)
		print("KeyboardPan: keyboard %d px, window %s" % [_logged_px, str(get_tree().root.size)])
	if px <= 0.0:
		return 0.0
	var window_height := float(get_tree().root.size.y)
	if window_height <= 0.0:
		return 0.0
	return px * get_viewport().get_visible_rect().size.y / window_height


func _focus_first_field() -> void:
	var queue: Array[Node] = [get_tree().root]
	while not queue.is_empty():
		var n: Node = queue.pop_front()
		if (n is LineEdit or n is TextEdit) and (n as Control).is_visible_in_tree():
			(n as Control).grab_focus()
			return
		queue.append_array(n.get_children())


func _rects_for(focus: Control) -> Array[Rect2]:
	var field := focus.get_global_rect()
	if focus is TextEdit:
		# A tall message box: keep the caret's line in view, not the whole box.
		var edit := focus as TextEdit
		var line := float(edit.get_line_height())
		var caret_y := field.position.y + edit.get_caret_draw_pos().y
		var top := clampf(caret_y - line * 1.6, field.position.y, field.end.y)
		field = Rect2(field.position.x, top, field.size.x, minf(line * 2.4, field.end.y - top))
	var rects: Array[Rect2] = []
	var n := focus.get_parent()
	while n:
		if n is Control and n.has_meta(KEEP_META):
			rects.append((n as Control).get_global_rect())
			break
		n = n.get_parent()
	rects.append(Rect2(field.position, field.size + Vector2(0, BELOW)))
	rects.append(field)
	return rects
