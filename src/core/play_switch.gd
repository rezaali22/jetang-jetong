## An on/off switch: an orange track with the knob on the right when on,
## grey with the knob on the left when off. A toggle [Button], so it
## works with touch, mouse, keyboard and screen readers.
##
## Example:
##   var vibrate := PlaySwitch.new(true, "UI_SET_VIBRATION")
##   vibrate.toggled.connect(func(on: bool) -> void: print(on))
class_name PlaySwitch
extends Button

const OFF_COLOR := Color("9a90b3")

## Track size; the knob is the track height minus 8.
var track_size := Vector2(54, 30)

var _knob: float = 1.0
var _tween: Tween


func _init(on: bool = false, label_key: String = "") -> void:
	toggle_mode = true
	button_pressed = on
	_knob = 1.0 if on else 0.0
	custom_minimum_size = Vector2(track_size.x + 8, 44)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not label_key.is_empty():
		accessibility_name = TranslationServer.translate(label_key)
	var clear := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(s, clear)
	add_theme_stylebox_override("focus", PlayUi.focus_ring(999))
	toggled.connect(_on_toggled)


## Sets the state without emitting [signal BaseButton.toggled].
func set_on(on: bool) -> void:
	set_pressed_no_signal(on)
	_knob = 1.0 if on else 0.0
	queue_redraw()


func _on_toggled(on: bool) -> void:
	if _tween:
		_tween.kill()
	if JJUi.reduce_motion():
		_knob = 1.0 if on else 0.0
		queue_redraw()
		return
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(func(v: float) -> void:
		_knob = v
		queue_redraw(), _knob, 1.0 if on else 0.0, 0.18)


func _draw() -> void:
	var r := Rect2((size - track_size) * 0.5, track_size)
	var track := PlayUi.box(OFF_COLOR.lerp(PlayUi.ORANGE, _knob), Color(0, 0, 0, 0), 0, 999)
	draw_style_box(track, r)
	var kr := track_size.y * 0.5 - 4.0
	var x := lerpf(r.position.x + 4.0 + kr, r.end.x - 4.0 - kr, _knob)
	draw_circle(Vector2(x, r.get_center().y), kr, PlayUi.WHITE, true, -1.0, true)
