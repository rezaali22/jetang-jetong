## MELEDAK's how-to-play card, shown between the title intro and Get
## Ready for [member MeledakConfig.tutorial_seconds] so there is time to
## read it: the prototype's instruction card (the rule, the joystick "Gerak"
## and the red button "Pasang dinamit" with their keys, and the respawn /
## own-dynamite note) on its purple sunburst, with a bar running down the
## time. Like Get Ready, taps do nothing; Back leaves. Main Sendiri has its
## own rule and note (blow up ghosts, don't let one touch you).
##
## Example:
##   var card := MeledakTutorial.new(config, true)
##   card.finished.connect(_open_get_ready)
##   card.back.connect(_leave_pre_round)
##   add_child(card)
class_name MeledakTutorial
extends Control

## Time is up: on to Get Ready.
signal finished
## The Back key: back to the picker.
signal back

const BG_A := Color("2a1650")
const BG_B := Color("341a63")
const CARD := Rect2(250, 200, 780, 330)
const TITLE_TOP := 74.0
const TIP := Color("ede6fa")
const RULE := Color("7b2cbf")
const SLAM_SECONDS := 0.4
const CARD_IN_DELAY := 0.35
const CARD_IN_SECONDS := 0.45

var config: MeledakConfig
## Main Sendiri's wording (ghosts) rather than Lawan Bot's.
var solo := false
## Stays until Back, with no time limit (dev screenshots).
var hold := false

var _t := 0.0
var _done := false
var _stage: Control
var _card: Control
var _pad: Texture2D
var _button: Texture2D


## [param p_solo]: Main Sendiri (ghosts) rather than Lawan Bot.
func _init(p_config: MeledakConfig, p_solo: bool = false) -> void:
	config = p_config
	solo = p_solo
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	accessibility_name = tr("MELEDAK_HOW")
	_pad = MeledakTouch.pad_texture()
	_button = MeledakTouch.button_texture()
	_stage = PlayUi.make_stage(self)
	_card = _Card.new(self)
	_card.position = CARD.position
	_card.size = CARD.size
	_stage.add_child(_card)
	if not JJUi.reduce_motion():
		_card.modulate.a = 0.0
		_card.position.y += 60.0
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(_card, "position:y", CARD.position.y, CARD_IN_SECONDS).set_delay(CARD_IN_DELAY)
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
	# The prototype's sunburst: 7.5 degree wedges round a point 42% down.
	var mid := Vector2(r.size.x * 0.5, r.size.y * 0.42)
	var reach := r.size.length()
	for i in 24:
		var a := deg_to_rad(i * 15.0 + 7.5) - PI * 0.5
		var b := a + deg_to_rad(7.5)
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2(cos(a), sin(a)) * reach, mid + Vector2(cos(b), sin(b)) * reach]), BG_B)
	# "CARA MAIN" slams in like the prototype's "GET READY!".
	var font := MeledakLook.pixel_font()
	var text := tr("MELEDAK_HOW")
	var fs := 56
	var k := floorf(minf(1.0, _t / SLAM_SECONDS) * 4.0) / 4.0
	if k <= 0.0:
		return
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var origin := _stage.position + Vector2(640, TITLE_TOP + fs * 0.5)
	var s := lerpf(3.0, 1.0, k)
	draw_set_transform(origin, 0.0, Vector2(s, s))
	var base := Vector2(-w * 0.5, fs * 0.5)
	draw_string(font, base + Vector2(9, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MeledakLook.INK, k))
	draw_string(font, base + Vector2(5, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MeledakLook.ORANGE_DARK, k))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MeledakLook.YELLOW, k))
	draw_set_transform(Vector2.ZERO)


## The white card with the two controls and the time bar.
class _Card extends Control:
	var owner_view: MeledakTutorial

	func _init(v: MeledakTutorial) -> void:
		owner_view = v
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = MeledakLook.PANEL
		sb.set_corner_radius_all(26)
		sb.set_border_width_all(6)
		sb.border_color = MeledakLook.INK
		sb.expand_margin_left = 6
		sb.expand_margin_right = 6
		sb.expand_margin_top = 6
		sb.expand_margin_bottom = 6
		sb.anti_aliasing = true
		var ledge := sb.duplicate() as StyleBoxFlat
		ledge.bg_color = MeledakLook.INK
		draw_style_box(ledge, Rect2(Vector2(0, 10), size))
		draw_style_box(sb, r)
		var baloo := MeledakLook.baloo(800)
		var sans := MeledakLook.open_sans(700)
		_centered(baloo, owner_view.tr("MELEDAK_RULE_SOLO" if owner_view.solo else "MELEDAK_RULE"), 30, RULE, Rect2(0, 26, size.x, 34))
		for i in 2:
			var col := Rect2(40.0 + i * (size.x - 80.0 - 330.0), 92, 330, 210)
			var tex := owner_view._pad if i == 0 else owner_view._button
			var h := 140.0
			draw_texture_rect(tex, Rect2(col.position.x + (col.size.x - h) * 0.5, col.position.y, h, h), false)
			_centered(baloo, owner_view.tr("MELEDAK_MOVE" if i == 0 else "MELEDAK_DROP"), 26, MeledakLook.INK, Rect2(col.position.x, col.position.y + h + 8, col.size.x, 30))
			_centered(sans, owner_view.tr("MELEDAK_MOVE_KEYS" if i == 0 else "MELEDAK_DROP_KEYS"), 14, MeledakLook.MUTED, Rect2(col.position.x, col.position.y + h + 40, col.size.x, 18))
		# The tip under the card, and the time left as a bar along its foot.
		_centered(sans, owner_view.tr("MELEDAK_TIP_SOLO" if owner_view.solo else "MELEDAK_TIP"), 17, TIP, Rect2(-100, size.y + 32, size.x + 200, 22))
		var k := 1.0 - clampf(owner_view._t / owner_view.config.tutorial_seconds, 0.0, 1.0)
		var bar := Rect2(26, size.y - 16, size.x - 52, 6)
		draw_rect(bar, Color(MeledakLook.INK, 0.12))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), MeledakLook.ORANGE)

	func _centered(font: Font, text: String, fs: int, color: Color, box: Rect2) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var asc := font.get_ascent(fs)
		draw_string(font, Vector2(box.position.x + (box.size.x - w) * 0.5, box.position.y + (box.size.y + asc * 0.75) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
