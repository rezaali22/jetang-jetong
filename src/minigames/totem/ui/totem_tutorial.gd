## TOTEM's how-to-play card, shown between the title intro and Get Ready
## for [member TotemConfig.tutorial_seconds]: the prototype's "CARA MAIN"
## screen. "CARA MAIN" slams in over the purple sunburst; the white card
## gives the rule, the dingdong ("press the bottom container's colour") and
## a little totem that takes a right press, then a wrong one ("TETOT!",
## stars, locked), and a bar runs down the time. Like Get Ready, taps do
## nothing; Back leaves.
##
## Example:
##   var card := TotemTutorial.new(config)
##   card.finished.connect(_open_get_ready)
##   card.back.connect(_leave_pre_round)
##   add_child(card)
class_name TotemTutorial
extends Control

## Time is up: on to Get Ready.
signal finished
## The Back key: back to the picker.
signal back

const BG_A := Color("2a1650")
const BG_B := Color("341a63")
const CARD := Rect2(230, 170, 820, 344)
const TITLE_TOP := 56.0
const SLAM_SECONDS := 0.4
const CARD_IN_DELAY := 0.2
const CARD_IN_SECONDS := 0.45
const BAR_BG := Color("e2daf0")
## The demo totem's loop: a right press, then a wrong one.
const LOOP := 2.4

var config: TotemConfig
## Stays until Back, with no time limit (dev screenshots).
var hold := false

var _t := 0.0
var _done := false
var _stage: Control
var _card: _Card


func _init(p_config: TotemConfig) -> void:
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	accessibility_name = tr("TOTEM_HOW")
	_stage = PlayUi.make_stage(self)
	_card = _Card.new(self)
	_card.position = CARD.position
	_card.size = CARD.size
	_stage.add_child(_card)
	var pad := CekihController.new()
	pad.scale = Vector2(0.5, 0.5)
	pad.position = Vector2(CARD.size.x * 0.25 - CekihController.SIZE.x * 0.25, 92)
	_card.add_child(pad)
	if not JJUi.reduce_motion():
		_card.modulate.a = 0.0
		_card.scale = Vector2(0.4, 0.4)
		_card.pivot_offset = CARD.size * 0.5
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(_card, "scale", Vector2.ONE, CARD_IN_SECONDS).set_delay(CARD_IN_DELAY)
		t.tween_property(_card, "modulate:a", 1.0, 0.2).set_delay(CARD_IN_DELAY)


func _ready() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		grab_focus()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	_card.queue_redraw()
	if not hold and not _done and _t >= config.tutorial_seconds:
		_done = true
		finished.emit()


## The Back key: back to the picker. Returns true (the press is used up).
func handle_back() -> bool:
	if not _done:
		_done = true
		back.emit()
	return true


func _gui_input(event: InputEvent) -> void:
	# Swallow taps so they do not reach the picker underneath.
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		accept_event()


func _draw() -> void:
	var r := get_rect()
	draw_rect(Rect2(Vector2.ZERO, r.size), BG_A)
	var mid := _stage.position + Vector2(640, 720 * 0.42)
	var reach := r.size.length()
	for i in 24:
		var a := deg_to_rad(i * 15.0 + 7.5) - PI * 0.5
		var b := a + deg_to_rad(7.5)
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2(cos(a), sin(a)) * reach, mid + Vector2(cos(b), sin(b)) * reach]), BG_B)
	# "CARA MAIN" slams in, in four steps.
	var k := floorf(minf(1.0, _t / SLAM_SECONDS) * 4.0) / 4.0
	if k > 0.0:
		var font := TotemArt.silkscreen()
		var text := tr("TOTEM_HOW")
		var fs := 64
		var s := lerpf(3.0, 1.0, k)
		draw_set_transform(_stage.position + Vector2(640, TITLE_TOP + fs * 0.5), deg_to_rad(-8.0 * (1.0 - k)), Vector2(s, s))
		var base := Vector2(-640, fs * 0.36)
		draw_string(font, base + Vector2(5, 5), text, HORIZONTAL_ALIGNMENT_CENTER, 1280, fs, Color(TotemArt.ORANGE_DARK, k))
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, 1280, fs, Color(TotemArt.GOLD, k))
		draw_set_transform(Vector2.ZERO)


## The white card: rule, the two columns, the time bar.
class _Card extends Control:
	var view: TotemTutorial

	func _init(v: TotemTutorial) -> void:
		view = v
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		TotemArt.round_box(self, Rect2(Vector2(0, 12), size).grow(6), 32, PlayUi.PURPLE_DEEP)
		TotemArt.round_box(self, r.grow(6), 32, PlayUi.PURPLE_DEEP)
		TotemArt.round_box(self, r, 26, PlayUi.CARD)
		var baloo := TotemArt.baloo(800)
		draw_string(baloo, Vector2(0, 58), view.tr("TOTEM_RULE"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, TotemArt.PURPLE)
		var col_w := (size.x - 68.0 - 20.0) * 0.5
		for i in 2:
			var x := 34.0 + i * (col_w + 20.0)
			draw_string(baloo, Vector2(x, 262), view.tr("TOTEM_HOW_PRESS" if i == 0 else "TOTEM_HOW_WRONG"), HORIZONTAL_ALIGNMENT_CENTER, col_w, 25, PlayUi.PURPLE_DEEP)
		_draw_demo(Vector2(34.0 + col_w + 20.0 + col_w * 0.5, 212))
		var k := 1.0 if view.hold else clampf(view._t / view.config.tutorial_seconds, 0.0, 1.0)
		var bar := Rect2(34, size.y - 34, size.x - 68, 10)
		TotemArt.round_box(self, bar, 5, BAR_BG)
		if k > 0.0:
			TotemArt.round_box(self, Rect2(bar.position, Vector2(maxf(10.0, bar.size.x * k), bar.size.y)), 5, TotemArt.ORANGE)

	## A three-high totem whose bottom takes a right press, then a wrong one.
	func _draw_demo(foot: Vector2) -> void:
		var t := view._t
		var ph := fmod(t, LOOP)
		var wrong := ph > 1.2 and ph < 1.7
		var bw := TotemArt.BOX.x
		var bh := TotemArt.BOX.y
		var atlas := view.config.crates
		TotemArt.crate(self, atlas, 2, 3, foot + Vector2(-bw * 0.5, -3 * bh))
		TotemArt.crate(self, atlas, 0, 0, foot + Vector2(-bw * 0.5, -2 * bh))
		var sh := sin(t * 90.0) * 3.0 if wrong else 0.0
		TotemArt.crate(self, atlas, 1, 1, foot + Vector2(-bw * 0.5 + sh, -bh))
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(4)
		sb.border_color = Color("9aa0b8") if wrong else TotemArt.YELLOW
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(foot + Vector2(-bw * 0.5 - 4 + sh, -bh - 4), Vector2(bw + 8, bh + 8)))
		if wrong:
			for k in 3:
				var a := t * 11.0 + k * 2.094
				TotemArt.star(self, foot + Vector2(cos(a) * 30.0, -bh - 14.0 + sin(a) * 7.0), 6.5)
		if wrong:
			TotemArt.outlined(self, TotemArt.bungee(), foot + Vector2(-108 - 60, -60 + 6), "TETOT!", 18, TotemArt.WRONG, 6,
					TotemArt.INK, HORIZONTAL_ALIGNMENT_CENTER, 120)
