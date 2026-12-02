## The eight jagoan on the left of the account screens. They react to what
## the player does instead of moving all the time: one speaks in a bubble,
## they duck while a password is typed ("nobody is peeking"), flinch at an
## error and cheer at the end. In spotlight mode the chosen character stands
## alone, big, above a name plate.
##
## Example:
##   var crowd := JagoanCrowd.new(config)
##   add_child(crowd)
##   crowd.say(tr("AUTH_BUBBLE_WELCOME"))
class_name JagoanCrowd
extends Control

## [id, x as a fraction of the width]. The back row stands higher and
## smaller; bapak_kekar stands behind kakek_silat so only his head shows
## (his sticker is missing the waist).
const BACK_ROW := [["cowok_jambul", 0.16], ["pria_iket", 0.38], ["bapak_kekar", 0.62], ["cewek_hoodie", 0.85]]
const FRONT_ROW := [["anak_cewek", 0.11], ["anak_peci", 0.33], ["kakek_silat", 0.61], ["bocah_jahil", 0.86]]
const BACK_BASELINE := 0.80
const FRONT_BASELINE := 0.985
const BACK_SCALE := 0.56
const FRONT_SCALE := 0.74
## The back row sits a little in shadow, for depth.
const BACK_TINT := Color(0.8, 0.78, 0.92)
## The host speaks until a character is picked.
const HOST_ID := "pria_iket"
## The stickers are small (114 to 226 px wide); past this upscale they blur,
## so small characters (the kids) simply stand smaller.
const MAX_UPSCALE := 2.4
const BUBBLE_MAX_WIDTH := 360.0
const BUBBLE_FONT := 24

var config: AuthConfig

var _stickers: Dictionary = {}
var _rows: Dictionary = {}
var _speaker: String = HOST_ID
var _bubble: Control
var _bubble_panel: PanelContainer
var _bubble_label: Label
var _tail: Control
var _spot: TextureRect
var _spot_id: String = ""
var _plate: PanelContainer
var _plate_label: Label
var _spotlight: bool = false
var _ducked: bool = false


func _init(p_config: AuthConfig) -> void:
	config = p_config
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	for row in [BACK_ROW, FRONT_ROW]:
		for slot in row:
			var id: String = slot[0]
			var tex := config.texture_for(id)
			if tex == null:
				continue
			var s := TextureRect.new()
			s.texture = tex
			s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.offset_transform_enabled = true
			s.offset_transform_pivot_ratio = Vector2(0.5, 1.0)
			if row == BACK_ROW:
				s.self_modulate = BACK_TINT
			add_child(s)
			_stickers[id] = s
			_rows[id] = row == BACK_ROW

	_spot = TextureRect.new()
	_spot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spot.offset_transform_enabled = true
	_spot.offset_transform_pivot_ratio = Vector2(0.5, 1.0)
	_spot.visible = false
	add_child(_spot)

	_plate = PanelContainer.new()
	var ps := JJUi.box(JJPalette.YELLOW, JJPalette.INK, 6, 16, Vector2(0, 8))
	ps.content_margin_left = 28
	ps.content_margin_right = 28
	ps.content_margin_top = 6
	ps.content_margin_bottom = 8
	_plate.add_theme_stylebox_override("panel", ps)
	_plate.offset_transform_enabled = true
	_plate.offset_transform_rotation = deg_to_rad(-3.0)
	_plate.visible = false
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_label = JJUi.title("", 38)
	_plate_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate.add_child(_plate_label)
	_plate.resized.connect(_layout_spotlight)
	add_child(_plate)

	# A plain wrapper holds the panel and its tail, so the pop animates both
	# and no container stretches the tail.
	_bubble = Control.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.offset_transform_enabled = true
	_bubble.offset_transform_pivot_ratio = Vector2.ZERO
	_bubble.visible = false
	_bubble_panel = PanelContainer.new()
	var bs := JJUi.box(JJPalette.WHITE, JJPalette.INK, 4, 22, Vector2(0, 6))
	bs.content_margin_left = 20
	bs.content_margin_right = 20
	bs.content_margin_top = 12
	bs.content_margin_bottom = 14
	_bubble_panel.add_theme_stylebox_override("panel", bs)
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_label = JJUi.label("", BUBBLE_FONT, JJPalette.INK, true)
	_bubble_panel.add_child(_bubble_label)
	_bubble.add_child(_bubble_panel)
	_tail = _BubbleTail.new()
	_bubble.add_child(_tail)
	add_child(_bubble)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout()


## Scale for this rect: the art is sized for a 720 px tall screen.
func _unit() -> float:
	return size.y / 720.0


func _layout() -> void:
	var u := _unit()
	for row in [BACK_ROW, FRONT_ROW]:
		var back: bool = row == BACK_ROW
		for slot in row:
			var s: TextureRect = _stickers.get(slot[0])
			if s == null:
				continue
			var k := (BACK_SCALE if back else FRONT_SCALE) * u
			var sz := s.texture.get_size() * k
			var base := size.y * (BACK_BASELINE if back else FRONT_BASELINE)
			s.size = sz
			s.position = Vector2(size.x * float(slot[1]) - sz.x * 0.5, base - sz.y)
	_layout_spotlight()
	_place_bubble()


func _layout_spotlight() -> void:
	if _spot == null or _spot.texture == null:
		return
	var tex_size := _spot.texture.get_size()
	var h := minf(size.y * 0.74, tex_size.y * MAX_UPSCALE)
	var w := h * tex_size.x / tex_size.y
	var bottom := size.y * 0.86
	_spot.size = Vector2(w, h)
	_spot.position = Vector2(size.x * 0.5 - w * 0.5, bottom - h)
	# The plate is at least as wide as the sticker, so it hides the crop line.
	_plate.custom_minimum_size.x = w * 1.08
	var plate_size := _plate.get_combined_minimum_size()
	_plate.size = plate_size
	_plate.position = Vector2(size.x * 0.5 - plate_size.x * 0.5, bottom - plate_size.y * 0.35)
	_place_bubble()


## Shows [param text] in the speech bubble over the current speaker.
func say(text: String) -> void:
	if _bubble_label == null:
		return
	var font := _bubble_label.get_theme_font("font")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT).x
	if width > BUBBLE_MAX_WIDTH:
		_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubble_label.custom_minimum_size.x = BUBBLE_MAX_WIDTH
	else:
		_bubble_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_bubble_label.custom_minimum_size.x = 0
	var was_same := _bubble.visible and _bubble_label.text == text
	_bubble_label.text = text
	_bubble.visible = true
	_place_bubble()
	if not was_same:
		JJUi.pop(_bubble, 0.7, 0.25)


## Changes the bubble's text without the pop (live name typing).
func say_quietly(text: String) -> void:
	if _bubble_label.text == text:
		return
	_bubble_label.text = text
	_place_bubble()


func hide_bubble() -> void:
	if _bubble:
		_bubble.visible = false


## The current speaker jumps once.
func hop() -> void:
	var c := _speaker_node()
	if c:
		_jump(c, 0.0, 26.0)


## Everyone jumps in a wave from left to right.
func cheer() -> void:
	if _spotlight:
		_jump(_spot, 0.0, 40.0)
		return
	var i := 0
	for row in [FRONT_ROW, BACK_ROW]:
		for slot in row:
			var s: Control = _stickers.get(slot[0])
			if s:
				_jump(s, 0.06 * i, 30.0)
				i += 1


## Everyone but the speaker shakes once (an error).
func flinch() -> void:
	if _spotlight:
		JJUi.shake(_spot)
		return
	for id in _stickers:
		JJUi.shake(_stickers[id])


## While a password is typed the others duck out of sight.
func duck(on: bool) -> void:
	if on == _ducked or _spotlight:
		return
	_ducked = on
	var u := _unit()
	for id in _stickers:
		if id == _speaker:
			continue
		var s: TextureRect = _stickers[id]
		var y := 90.0 * u if on else 0.0
		if JJUi.reduce_motion():
			s.offset_transform_position.y = y
			continue
		var t := s.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN if on else Tween.EASE_OUT)
		t.tween_property(s, "offset_transform_position:y", y, 0.28)


## Characters pop up one by one from behind the ground (first show only).
func enter() -> void:
	if JJUi.reduce_motion():
		return
	var i := 0
	for row in [BACK_ROW, FRONT_ROW]:
		for slot in row:
			var s: TextureRect = _stickers.get(slot[0])
			if s == null:
				continue
			s.offset_transform_position.y = size.y * 0.5
			var t := s.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_interval(0.05 * i)
			t.tween_property(s, "offset_transform_position:y", 0.0, 0.45)
			i += 1


## Shows [param id] alone and big, with [param name] on the plate.
func spotlight(id: String, nameplate: String) -> void:
	var tex := config.texture_for(id)
	if tex == null:
		return
	if not _spotlight:
		_spotlight = true
		_ducked = false
		for sid in _stickers:
			_stickers[sid].visible = false
		_spot.visible = true
		_plate.visible = true
	_speaker = id
	if id != _spot_id:
		_spot_id = id
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		var full := tex.get_size()
		atlas.region = Rect2(0, 0, full.x, full.y * config.crop_for(id))
		_spot.texture = atlas
		_layout_spotlight()
		JJUi.pop(_spot, 0.8, 0.3)
	set_nameplate(nameplate)


func set_nameplate(text: String) -> void:
	_plate_label.text = text
	_plate.reset_size()
	_layout_spotlight()


## Back to the crowd of eight with the host speaking.
func crowd() -> void:
	if not _spotlight:
		return
	_spotlight = false
	_spot_id = ""
	_speaker = HOST_ID
	_spot.visible = false
	_plate.visible = false
	for sid in _stickers:
		_stickers[sid].visible = true
		_stickers[sid].offset_transform_position = Vector2.ZERO
	_place_bubble()


func _speaker_node() -> Control:
	return _spot if _spotlight else _stickers.get(_speaker)


func _place_bubble() -> void:
	if _bubble == null or not _bubble.visible:
		return
	var who := _speaker_node()
	if who == null:
		return
	var head := Vector2(who.position.x + who.size.x * 0.5, who.position.y)
	var bsize := _bubble_panel.get_combined_minimum_size()
	var tail := Vector2(36, 30)
	_bubble_panel.position = Vector2.ZERO
	_bubble_panel.size = bsize
	_bubble.size = bsize + Vector2(0, tail.y)
	# Bubble to the upper right of the head, tail pointing down at it.
	var x := clampf(head.x - bsize.x * 0.25, 12.0, maxf(12.0, size.x - bsize.x - 12.0))
	var y := maxf(12.0, head.y - bsize.y - tail.y - 4.0)
	_bubble.position = Vector2(x, y)
	_tail.size = tail
	_tail.position = Vector2(clampf(head.x - x - tail.x * 0.3, 18.0, bsize.x - tail.x - 18.0), bsize.y - 4.0)
	_tail.queue_redraw()
	# Pop from the tail's tip, so it grows out of the speaker.
	_bubble.offset_transform_pivot = _tail.position + Vector2(tail.x * 0.2, tail.y)


func _jump(c: Control, delay: float, height: float) -> void:
	if JJUi.reduce_motion():
		return
	var t := c.create_tween()
	t.tween_interval(delay)
	t.tween_property(c, "offset_transform_position:y", -height * _unit(), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "offset_transform_position:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## The little triangle under the speech bubble.
class _BubbleTail:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x * 0.2, size.y)])
		draw_colored_polygon(pts, JJPalette.WHITE)
		draw_line(Vector2(size.x, 0) + Vector2(-2, 2), Vector2(size.x * 0.2, size.y), JJPalette.INK, 4.0, true)
		draw_line(Vector2(2, 2), Vector2(size.x * 0.2, size.y), JJPalette.INK, 4.0, true)
