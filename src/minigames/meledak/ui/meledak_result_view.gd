## MELEDAK's winner screen, the prototype's: the arena dimmed, slow
## sunburst rays, confetti, the winner in big Bungee with a gold gradient
## ("P1 MENANG!", or "SERI!" in teal), and a card ranking all eight
## (number, colour, "P1 · Koboi" / "BOT P2 · Mafia", score) over the
## orange "Kembali ke pilih game" button. No play-again: the round ends here.
## Main Sendiri ([method show_solo]) shows P1's score as the title and, on
## the card, the ghosts blown up and the times caught.
##
## The button wakes after [member MeledakConfig.result_tap_lock_seconds],
## so a tap meant for the last explosion doesn't skip the results.
##
## Example:
##   var res := MeledakResultView.new(config)
##   add_child(res)
##   res.show_ranking(state)
##   res.back_pressed.connect(_leave)
class_name MeledakResultView
extends Control

## "Kembali ke pilih game" was pressed.
signal back_pressed

const BOX_W := 600.0
const ROW_H := 36.0
const ROW_GAP := 5.0
const TITLE_SIZE := 84
const CONFETTI := 46
const CONFETTI_COLORS: Array[Color] = [Color("ffc93c"), Color("f06f0e"), Color("ff5c7a"), Color("2ec4b6"), Color("9d4edd"), Color("ffffff")]
const RAYS_SECONDS := 30.0
const SHADE := Color(0.047, 0.016, 0.11, 0.62)
const PANEL := Color("f5f2fb")
const TEXT := Color("1d1035")
const NUMBER := Color("7b2cbf")
const ROW_SHADOW := Color("dcd3ec")
const WIN_ROW := Color("fff1c9")
const GOLD: Array[Color] = [Color("fff6c9"), Color("ffe27a"), Color("ffc93c"), Color("f06f0e")]
const TEAL: Array[Color] = [Color("ffffff"), Color("bff7f1"), Color("2ec4b6")]
const TITLE_SHADER := """shader_type canvas_item;
// White text becomes a top-to-bottom gradient over the title's height.
uniform vec4 c0 : source_color;
uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform vec4 c3 : source_color;
uniform float top = 0.0;
uniform float height = 84.0;
varying vec2 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	vec4 c = COLOR;
	if (c.r > 0.98 && c.g > 0.98 && c.b > 0.98) {
		float k = clamp((local_pos.y - top) / height, 0.0, 1.0);
		vec3 g = k < 0.35 ? mix(c0.rgb, c1.rgb, k / 0.35) : (k < 0.6 ? mix(c1.rgb, c2.rgb, (k - 0.35) / 0.25) : mix(c2.rgb, c3.rgb, (k - 0.6) / 0.4));
		c.rgb = g;
	}
	COLOR = c;
}
"""

var config: MeledakConfig

var _title: _Title
var _box: Control
var _button: Button
var _confetti: Array[Dictionary] = []
var _rays_angle := 0.0
var _lock := 0.0
var _rng := RandomNumberGenerator.new()


func _init(p_config: MeledakConfig) -> void:
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()


## Fills the screen from the finished round in [param state] and plays it in.
func show_ranking(state: MeledakArenaState) -> void:
	var order := state.ranking()
	var tie := state.is_draw()
	var winner: MeledakArenaState.Player = state.player(order[0])
	var rows: Array[Control] = []
	for i in order.size():
		rows.append(_Row.new(i + 1, state.player(order[i]), i == 0 and not tie))
	_fill(tr("MELEDAK_TIE") if tie else tr("MELEDAK_WINS") % _tag(winner), tie,
			tr("MELEDAK_TIE_SUB") if tie else tr("MELEDAK_WIN_SUB"), rows)


## Main Sendiri's end: P1's score big ("SKOR 7"), then how many ghosts it
## blew up and how often it was caught.
func show_solo(p: MeledakArenaState.Player) -> void:
	var rows: Array[Control] = [
		_StatRow.new(tr("MELEDAK_SOLO_GHOSTS"), p.kills, true),
		_StatRow.new(tr("MELEDAK_SOLO_CAUGHT"), p.deaths, false),
	]
	_fill(tr("MELEDAK_SOLO_SCORE") % p.score, false, tr("MELEDAK_SOLO_SUB"), rows)


## The title, then the card with [param sub] and [param rows] over the button.
func _fill(title_text: String, tie: bool, sub: String, rows: Array[Control]) -> void:
	for c in get_children():
		c.queue_free()
	var stage := PlayUi.make_stage(self)

	var box_h := 26.0 + 21.0 + 20.0 + rows.size() * (ROW_H + ROW_GAP) - ROW_GAP + 18.0 + 56.0 + 24.0
	var total := TITLE_SIZE + 18.0 + box_h
	var top := (720.0 - total) * 0.5

	_title = _Title.new(title_text, tie)
	_title.position = Vector2(640, top + TITLE_SIZE * 0.5)
	stage.add_child(_title)

	_box = Control.new()
	_box.position = Vector2(640 - BOX_W * 0.5, top + TITLE_SIZE + 18.0)
	_box.size = Vector2(BOX_W, box_h)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_box)
	var panel := Panel.new()
	panel.size = _box.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(6)
	sb.border_color = MeledakLook.INK
	sb.expand_margin_left = 6
	sb.expand_margin_right = 6
	sb.expand_margin_top = 6
	sb.expand_margin_bottom = 6
	sb.shadow_color = MeledakLook.INK
	sb.shadow_offset = Vector2(0, 12)
	sb.shadow_size = 1
	sb.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", sb)
	_box.add_child(panel)

	var sub_l := _label(sub, MeledakLook.open_sans(700), 15, MeledakLook.MUTED)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_l.position = Vector2(34, 26)
	sub_l.size = Vector2(BOX_W - 68, 21)
	_box.add_child(sub_l)
	var y := 26.0 + 21.0 + 20.0
	for row in rows:
		row.position = Vector2(34, y)
		row.size = Vector2(BOX_W - 68, ROW_H)
		_box.add_child(row)
		y += ROW_H + ROW_GAP
	_button = _make_button()
	_button.position = Vector2((BOX_W - _button.size.x) * 0.5, y - ROW_GAP + 18.0)
	_box.add_child(_button)

	_confetti.clear()
	for i in CONFETTI:
		var dur := 2.2 + _rng.randf() * 2.4
		_confetti.append({"x": _rng.randf() * 1280.0, "dur": dur, "t": _rng.randf() * 3.0, "c": CONFETTI_COLORS[i % CONFETTI_COLORS.size()]})
	_lock = config.result_tap_lock_seconds
	_button.disabled = _lock > 0.0
	_play_in()


func _process(delta: float) -> void:
	_rays_angle = fmod(_rays_angle + TAU * delta / RAYS_SECONDS, TAU)
	for c in _confetti:
		c.t = fmod(c.t + delta, c.dur)
	if _lock > 0.0:
		_lock -= delta
		if _lock <= 0.0 and _button:
			_button.disabled = false
			_button.grab_focus()
	queue_redraw()


func _draw() -> void:
	var r := get_rect()
	draw_rect(Rect2(Vector2.ZERO, r.size), SHADE)
	# Sunburst: 8 degree wedges every 16, faint gold, turning slowly.
	var mid := r.size * 0.5
	var reach := r.size.length()
	var deg := PI / 180.0
	for i in 23:
		var a := _rays_angle + i * 16.0 * deg
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2(cos(a), sin(a)) * reach, mid + Vector2(cos(a + 8.0 * deg), sin(a + 8.0 * deg)) * reach]), Color(MeledakLook.YELLOW, 0.13))
	var scale := r.size.x / 1280.0
	for c in _confetti:
		var k: float = c.t / c.dur
		var at := Vector2(c.x * scale, -20.0 + k * (r.size.y + 60.0))
		draw_set_transform(at, k * TAU * 2.0)
		draw_rect(Rect2(-5, -7, 10, 14), c.c)
	draw_set_transform(Vector2.ZERO)


func _play_in() -> void:
	if JJUi.reduce_motion():
		_title.rotation = deg_to_rad(-3.0)
		return
	_title.scale = Vector2(3, 3)
	_title.rotation = deg_to_rad(-12.0)
	_title.modulate.a = 0.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_title, "scale", Vector2.ONE, 0.6)
	t.tween_property(_title, "rotation", deg_to_rad(-3.0), 0.6)
	t.tween_property(_title, "modulate:a", 1.0, 0.25)
	t.chain().tween_callback(_bob)
	_box.modulate.a = 0.0
	var y0 := _box.position.y
	_box.position.y += 60.0
	var b := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b.tween_property(_box, "position:y", y0, 0.45)
	b.tween_property(_box, "modulate:a", 1.0, 0.2)


func _bob() -> void:
	var t := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_title, "rotation", deg_to_rad(-1.0), 1.2)
	t.parallel().tween_property(_title, "scale", Vector2(1.04, 1.04), 1.2)
	t.tween_property(_title, "rotation", deg_to_rad(-3.0), 1.2)
	t.parallel().tween_property(_title, "scale", Vector2.ONE, 1.2)


func _make_button() -> Button:
	var b := Button.new()
	b.text = tr("MELEDAK_BACK")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_font_override("font", MeledakLook.baloo(800))
	b.add_theme_font_size_override("font_size", 24)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = MeledakLook.ORANGE if state != "disabled" else MeledakLook.ORANGE.darkened(0.15)
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 40
		sb.content_margin_right = 40
		var down := state == "pressed"
		sb.border_width_bottom = 2 if down else 6
		sb.border_color = MeledakLook.INK
		sb.content_margin_top = 4 if down else 0
		if state == "focus":
			sb.draw_center = false
			sb.border_width_bottom = 0
			sb.set_border_width_all(3)
			sb.border_color = MeledakLook.YELLOW
			sb.expand_margin_left = 4
			sb.expand_margin_right = 4
			sb.expand_margin_top = 4
			sb.expand_margin_bottom = 4
		b.add_theme_stylebox_override(state, sb)
	b.custom_minimum_size = Vector2(0, 56)
	b.size = Vector2(b.get_combined_minimum_size().x, 56)
	b.pressed.connect(func() -> void: back_pressed.emit())
	return b


static func _tag(p: MeledakArenaState.Player) -> String:
	return "P%d" % (p.index + 1)


static func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## The big winner line, drawn round its middle so it can spin and swell.
class _Title extends Control:
	var text: String
	var tie: bool

	func _init(p_text: String, p_tie: bool) -> void:
		text = p_text
		tie = p_tie
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = TITLE_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		var cols: Array[Color] = TEAL if tie else GOLD
		m.set_shader_parameter("c0", cols[0])
		m.set_shader_parameter("c1", cols[1] if not tie else cols[0].lerp(cols[1], 0.7))
		m.set_shader_parameter("c2", cols[1] if tie else cols[2])
		m.set_shader_parameter("c3", cols[2] if tie else cols[3])
		# The glyphs' cap height above the baseline drawn at 0.36 of the size.
		m.set_shader_parameter("top", TITLE_SIZE * (0.36 - 0.72))
		m.set_shader_parameter("height", TITLE_SIZE * 0.72)
		material = m

	func _draw() -> void:
		var font := MeledakLook.bungee()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		var base := Vector2(-w * 0.5, TITLE_SIZE * 0.36)
		var ink := MeledakLook.INK
		draw_string(font, base + Vector2(0, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, ink)
		draw_string(font, base + Vector2(0, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, MeledakLook.ORANGE_DARK)
		for o: Vector2 in [Vector2(3, 4), Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3)]:
			draw_string(font, base + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, ink)
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Color.WHITE)


## One ranking line.
class _Row extends Control:
	var place: int
	var player: MeledakArenaState.Player
	var winner: bool

	func _init(p_place: int, p: MeledakArenaState.Player, p_winner: bool) -> void:
		place = p_place
		player = p
		winner = p_winner
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		sb.anti_aliasing = true
		if winner:
			sb.bg_color = WIN_ROW
			sb.set_border_width_all(3)
			sb.border_color = MeledakLook.YELLOW
		else:
			sb.bg_color = Color.WHITE
			sb.shadow_color = ROW_SHADOW
			sb.shadow_offset = Vector2(0, 2)
			sb.shadow_size = 1
		draw_style_box(sb, r)
		var px := MeledakLook.pixel_font()
		var mid := size.y * 0.5
		draw_string(px, Vector2(12, mid + 6), str(place), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, NUMBER)
		var dot := Vector2(12 + 22 + 12 + 8, mid)
		draw_circle(dot, 8.0, MeledakLook.INK)
		draw_circle(dot, 5.0, MeledakLook.PLAYER_COLORS[player.index])
		var you := player.index == MeledakView.LOCAL
		var name := "%s · %s" % ["P1" if you else "BOT P%d" % (player.index + 1), MeledakLook.CHARACTER_NAMES[player.index]]
		draw_string(MeledakLook.open_sans(700), Vector2(dot.x + 8 + 12, mid + 6), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TEXT)
		var score := "%02d" % player.score
		var w := px.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(px, Vector2(size.x - 12 - w, mid + 7), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TEXT)


## One Main Sendiri line: [member label] on the left, [member value] on the
## right (highlighted for the ghosts line).
class _StatRow extends Control:
	var label: String
	var value: int
	var highlight: bool

	func _init(p_label: String, p_value: int, p_highlight: bool) -> void:
		label = p_label
		value = p_value
		highlight = p_highlight
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		sb.anti_aliasing = true
		if highlight:
			sb.bg_color = WIN_ROW
			sb.set_border_width_all(3)
			sb.border_color = MeledakLook.YELLOW
		else:
			sb.bg_color = Color.WHITE
			sb.shadow_color = ROW_SHADOW
			sb.shadow_offset = Vector2(0, 2)
			sb.shadow_size = 1
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var mid := size.y * 0.5
		draw_string(MeledakLook.open_sans(700), Vector2(16, mid + 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TEXT)
		var px := MeledakLook.pixel_font()
		var v := "%02d" % value
		var w := px.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(px, Vector2(size.x - 12 - w, mid + 7), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TEXT)
