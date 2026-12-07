## The bomb timer at the top middle of every minigame (the design's "Bom",
## 156 x 168 px, tipped -4°): seconds left with one decimal inside a ring
## that empties clockwise, a lit fuse on top. Pink and yellow; red from
## [member low_seconds] down.
##
## Example:
##   var bomb := CekihBombTimer.new(30.0, 5.0)
##   bomb.seconds_left = 22.2
class_name CekihBombTimer
extends Control

const SIZE := Vector2(156, 168)
const RING := Color("ff3cc8")
const RING_EMPTY := Color("2b0e63")
const NUMBER := Color("ffe14a")
const NUMBER_LOW := Color("ff5a5a")
const FUSE := Color("c9a46a")
const CENTER := Vector2(78, 90)

var total_seconds: float
var low_seconds: float
var seconds_left: float = 0.0:
	set(value):
		var shown := _shown(value)
		seconds_left = value
		if shown != _last_text:
			_last_text = shown
			queue_redraw()

var _last_text := ""
var _spark_phase := 0.0
var _still: bool


func _init(p_total_seconds: float, p_low_seconds: float) -> void:
	total_seconds = maxf(0.1, p_total_seconds)
	low_seconds = p_low_seconds
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = CENTER
	rotation = deg_to_rad(-4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still = JJUi.reduce_motion()
	seconds_left = total_seconds


## True while the timer shows red.
func is_low() -> bool:
	return seconds_left <= low_seconds


func _process(delta: float) -> void:
	if _still:
		return
	_spark_phase = fmod(_spark_phase + delta * 9.0, TAU)
	queue_redraw()


func _draw() -> void:
	var low := is_low()
	# The fuse, leaning right from the bomb's top.
	draw_set_transform(Vector2(99, 44), deg_to_rad(32))
	draw_style_box(CekihLook.box(FUSE, 7, 3), Rect2(-7, -40, 14, 40))
	draw_set_transform(Vector2.ZERO)
	# The spark, flickering.
	var spark := Vector2(119, 9)
	var flick := 1.0 + 0.12 * sin(_spark_phase) * (0.0 if _still else 1.0)
	for k in 5:
		draw_circle(spark, (13.0 + 4.0 + k * 2.5) * flick, Color(1.0, 0.667, 0.0, 0.75 * (1.0 - k / 5.0) * 0.5), true, -1.0, true)
	draw_circle(spark, 13.0 * flick, Color("ff6a00"), true, -1.0, true)
	draw_circle(spark, 7.2 * flick, CekihLook.YELLOW, true, -1.0, true)
	draw_circle(spark, 3.3 * flick, CekihLook.WHITE, true, -1.0, true)
	# The body: a hard shadow, the outline, the ring (left time from the top,
	# clockwise), then the dark face.
	draw_circle(CENTER + Vector2(0, 8), 78, CekihLook.INK, true, -1.0, true)
	draw_circle(CENTER, 78, CekihLook.INK, true, -1.0, true)
	draw_circle(CENTER, 73, RING_EMPTY, true, -1.0, true)
	var left := clampf(seconds_left / total_seconds, 0.0, 1.0)
	if left > 0.0:
		draw_arc(CENTER, 66.0, -PI * 0.5, -PI * 0.5 + TAU * left, 96, CekihLook.LOW_RED if low else RING, 14.5, true)
	draw_circle(CENTER, 59, CekihLook.INK, true, -1.0, true)
	var face := CekihLook.gradient(PackedColorArray([Color("3a2a6a"), CekihLook.INK]), PackedFloat32Array([0.0, 0.7]),
			true, Vector2(0.35, 0.3), Vector2(1.05, 0.95))
	CekihLook.gradient_ellipse(self, Rect2(CENTER - Vector2(54, 54), Vector2(108, 108)), face)
	# The seconds, one decimal.
	var font := CekihLook.bungee()
	var text := _shown(seconds_left)
	var tw := CekihLook.text_width(font, text, 40)
	CekihLook.outlined_text(self, font, CENTER - Vector2(tw * 0.5, 20), text, 40, NUMBER_LOW if low else NUMBER, 6)


## Seconds left as shown: one decimal, rounded down so it ends on 0.0.
static func _shown(seconds: float) -> String:
	return "%.1f" % (floorf(maxf(seconds, 0.0) * 10.0) / 10.0)
