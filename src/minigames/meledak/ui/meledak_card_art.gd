## MELEDAK's card on "Pilih minigame", drawn live from the prototype's
## lobby tile: an orange-and-gold sunburst, a purple grid along the
## bottom, the dynamite logo, and the name ([member title], "MELEDAK" until
## set) in Bungee with bouncing letters and a red extrusion. Not picked,
## the dynamite just wobbles and its spark flickers; picked, it blows up
## every 2.6 s (burst, flash, flying bits, smoke) while the title shakes.
##
## Drawn in the prototype's 720 x 260 tile frame, scaled to the card's
## height (the card is wider, so the frame is widened to fit).
##
## Example:
##   var art := MeledakCardArt.new()
##   tile.add_child(art)
##   art.selected = true
class_name MeledakCardArt
extends Control

const FRAME_H := 260.0
const LOOP := 2.6
const WOBBLE := 1.2
const LETTER_BOB := 0.9
const SPARK_FLICKER := 0.16
const TITLE_SIZE := 96
const BG_A := Color("ff7a1a")
const BG_B := Color("ffc23c")
const DARK := Color("0b0620")
const RED := Color("e23b3b")
const RED_DARK := Color("8a1020")
const BORDER := Color("f4f4f4")
const FLASH := Color("fffbd0")
const SMOKE := Color("9c8bc4")
## The title's left edge may not come further in than this (frame px),
## clear of the logo; a longer name is drawn smaller. "MELEDAK" fits.
const TITLE_LEFT := 260.0
## Per letter: turn (degrees) and lift (px), as the prototype's --r and --y;
## a name longer than seven letters goes round them again.
const TURNS: Array[float] = [-6.0, 4.0, -3.0, 6.0, -5.0, 3.0, -7.0]
const LIFTS: Array[float] = [4.0, -6.0, 6.0, -4.0, 5.0, -7.0, 3.0]
const BITS: Array[Vector2] = [Vector2(-120, -110), Vector2(130, -120), Vector2(-150, 20), Vector2(160, 30),
	Vector2(-80, 120), Vector2(90, 120), Vector2(6, -150), Vector2(190, -40)]
const PUFFS: Array[Vector2] = [Vector2(-70, -80), Vector2(70, -76), Vector2(4, -120)]
const LOGO_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="300" height="300" viewBox="0 0 300 300">
<path d="M150 78 C160 44 196 38 218 56" fill="none" stroke="#0b0620" stroke-width="14" stroke-linecap="round"/><path d="M150 78 C160 44 196 38 218 56" fill="none" stroke="#E8C27A" stroke-width="6" stroke-linecap="round"/>
<g stroke="#0b0620" stroke-width="10"><rect x="84" y="98" width="46" height="160" rx="16" fill="#E23B3B"/><rect x="127" y="82" width="46" height="176" rx="16" fill="#E23B3B"/><rect x="170" y="98" width="46" height="160" rx="16" fill="#E23B3B"/></g>
<g fill="#FF8A7A"><rect x="95" y="114" width="9" height="122" rx="4"/><rect x="138" y="98" width="9" height="138" rx="4"/><rect x="181" y="114" width="9" height="122" rx="4"/></g>
<rect x="70" y="166" width="160" height="32" rx="8" fill="#B9B4C8" stroke="#0b0620" stroke-width="10"/>
<rect x="84" y="172" width="132" height="6" rx="3" fill="#FFFFFF" opacity=".6"/></svg>"""
const SPARK_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="300" height="300" viewBox="0 0 300 300">
<path d="M224 26l8 19 19-6-11 16 17 11-20 2 3 20-15-14-15 14 2-20-20-2 17-11-11-16 19 6z" fill="#FFE27A" stroke="#ff6a00" stroke-width="4"/></svg>"""
const BURST_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="300" height="300" viewBox="0 0 300 300">
<path d="M150 4l24 72 66-40-30 70 78 6-66 42 56 56-76-14 6 78-58-52-58 52 6-78-76 14 56-56-66-42 78-6-30-70 66 40z" fill="#FFC93C" stroke="#0b0620" stroke-width="10" stroke-linejoin="round"/>
<path d="M150 62l16 44 42-22-18 42 46 4-40 26 34 34-46-8 4 46-38-32-38 32 4-46-46 8 34-34-40-26 46-4-18-42 42 22z" fill="#FFF6C9"/></svg>"""
## The title's top face: white, then pale gold, then gold (drawn in this
## marker colour and recoloured by the shader).
const MARK := Color(1, 0, 1)
const TITLE_SHADER := """shader_type canvas_item;
uniform float cap = 70.0;
varying vec2 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	vec4 c = COLOR;
	if (c.r > 0.98 && c.g < 0.02 && c.b > 0.98) {
		float k = clamp((local_pos.y + cap) / cap, 0.0, 1.0);
		vec3 g = k < 0.45 ? vec3(1.0) : (k < 0.55 ? mix(vec3(1.0), vec3(1.0, 0.945, 0.69), (k - 0.45) / 0.1) : mix(vec3(1.0, 0.945, 0.69), vec3(1.0, 0.835, 0.29), (k - 0.55) / 0.45));
		c.rgb = g;
	}
	COLOR = c;
}
"""

## Picked: the dynamite blows up on a loop.
var selected := false:
	set(value):
		if value != selected:
			selected = value
			_t = 0.0
## The name drawn on the card, in capitals (the database's name, see
## [method MinigameCatalog.name_of]).
var title := "MELEDAK":
	set(value):
		title = value.to_upper()
		queue_redraw()

## Darkened, as the picker shows cards that are not picked.
var dimmed := false:
	set(value):
		dimmed = value
		modulate = Color(MinigameSelectView.Tile.DIM_BRIGHTNESS, MinigameSelectView.Tile.DIM_BRIGHTNESS, MinigameSelectView.Tile.DIM_BRIGHTNESS) if value else Color.WHITE

static var _logo: Texture2D
static var _spark: Texture2D
static var _burst: Texture2D
static var _shader: Shader

var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if _logo == null:
		_logo = _svg(LOGO_SVG)
		_spark = _svg(SPARK_SVG)
		_burst = _svg(BURST_SVG)
		_shader = Shader.new()
		_shader.code = TITLE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	material = m


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var k := size.y / FRAME_H
	var w := size.x / k
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	_draw_back(w)
	var p := fmod(_t, LOOP) / LOOP if selected else -1.0
	_draw_logo(p)
	_draw_title(w, p)
	if p >= 0.0:
		var a := _keys(p, [[0.0, 0.0], [0.49, 0.0], [0.5, 0.8], [0.6, 0.0], [1.0, 0.0]])
		if a > 0.0:
			draw_rect(Rect2(0, 0, w, FRAME_H), Color(FLASH, a))
	# Scanlines, then the frame: 6 px light border with a dark inner line.
	for y in range(0, int(FRAME_H), 4):
		draw_rect(Rect2(0, y, w, 2), Color(MeledakLook.INK, 0.12))
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(6)
	sb.border_color = BORDER
	sb.set_corner_radius_all(16)
	draw_style_box(sb, Rect2(0, 0, w, FRAME_H))
	sb.set_border_width_all(4)
	sb.border_color = DARK
	sb.set_corner_radius_all(10)
	draw_style_box(sb, Rect2(6, 6, w - 12, FRAME_H - 12))
	draw_set_transform(Vector2.ZERO)


func _draw_back(w: float) -> void:
	draw_rect(Rect2(0, 0, w, FRAME_H), BG_A)
	var mid := Vector2(w * 0.24, FRAME_H * 0.5)
	var reach := w * 1.2
	for i in 20:
		var a := deg_to_rad(i * 18.0 + 9.0) - PI * 0.5
		var b := a + deg_to_rad(9.0)
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2(cos(a), sin(a)) * reach, mid + Vector2(cos(b), sin(b)) * reach]), BG_B)
	var top := FRAME_H - 70.0
	var line := Color(MeledakLook.INK, 0.45 * 0.7)
	for x in range(0, int(w), 48):
		draw_rect(Rect2(x, top, 2, 70), line)
	for y in range(int(top), int(FRAME_H), 18):
		draw_rect(Rect2(0, y, w, 2), line)


## The logo box: 320 px square at (-6, -34), turned -6 degrees; its
## pictures are 300 px drawn to fill it.
func _draw_logo(p: float) -> void:
	var box := Transform2D(deg_to_rad(-6.0), Vector2(-6, -34) + Vector2(160, 160))
	var s := 320.0 / 300.0
	# Burst behind the dynamite.
	if p >= 0.0:
		var bk := _keys(p, [[0.0, 0.0], [0.48, 0.0], [0.52, 1.0], [0.66, 1.0], [0.74, 0.0], [1.0, 0.0]])
		if bk > 0.0:
			var bs := _keys(p, [[0.48, 0.1], [0.52, 1.3], [0.66, 1.05], [0.74, 0.6], [1.0, 0.6]])
			var br := deg_to_rad(_keys(p, [[0.48, 0.0], [0.52, 20.0], [0.66, 35.0], [0.74, 50.0], [1.0, 50.0]]))
			_picture(_burst, box * Transform2D(br, Vector2(bs, bs) * s, 0.0, Vector2.ZERO), Color(1, 1, 1, bk))
	# The dynamite, its spark, and its hard shadow (10, 10).
	var rot := 0.0
	var sc := Vector2.ONE
	if p >= 0.0:
		rot = _keys(p, [[0.0, -8.0], [0.2, 8.0], [0.4, -8.0], [0.44, 0.0], [0.48, 0.0], [0.5, 0.0], [0.72, 0.0], [0.82, -8.0], [1.0, -8.0]])
		var u := _keys(p, [[0.0, 1.0], [0.4, 1.0], [0.44, 1.12], [0.48, 1.0], [0.5, 0.0], [0.72, 0.0], [0.82, 1.12], [0.9, 1.0], [1.0, 1.0]])
		var squash := _keys(p, [[0.44, 1.0], [0.48, 0.8], [0.5, 1.0], [1.0, 1.0]])
		var stretch := _keys(p, [[0.44, 1.12], [0.48, 1.2], [0.5, 1.0], [1.0, 1.0]]) / 1.12 if p >= 0.44 and p <= 0.5 else 1.0
		sc = Vector2(u * stretch, u * squash)
	else:
		rot = 6.0 * (0.5 - 0.5 * cos(_t / WOBBLE * TAU))
	if sc.x > 0.01:
		var dyn := box * Transform2D(deg_to_rad(rot), sc * s, 0.0, Vector2.ZERO)
		_picture(_logo, Transform2D(0.0, Vector2(10, 10)) * dyn, DARK)
		_picture(_logo, dyn, Color.WHITE)
		var flick := 0.55 if fmod(_t, SPARK_FLICKER) >= SPARK_FLICKER * 0.5 else 1.0
		var spark_at := Vector2(224 - 150, 49 - 150)
		var sp := dyn * Transform2D(0.0, spark_at) * Transform2D(deg_to_rad(45.0 if flick < 1.0 else 0.0), Vector2(flick, flick), 0.0, Vector2.ZERO) * Transform2D(0.0, -spark_at)
		_picture(_spark, sp, Color.WHITE)
	if p < 0.0:
		return
	# Flying bits and smoke from the logo's middle (150, 160).
	var centre := box * Vector2(150 - 160, 160 - 160)
	var bit_a := _keys(p, [[0.0, 0.0], [0.49, 0.0], [0.51, 1.0], [0.8, 1.0], [0.86, 0.0], [1.0, 0.0]])
	if bit_a > 0.0:
		var m := clampf((p - 0.49) / (0.8 - 0.49), 0.0, 1.0)
		var bsz := _keys(p, [[0.49, 1.0], [0.8, 0.5], [0.86, 0.3], [1.0, 0.3]])
		for i in BITS.size():
			var at := centre + BITS[i] * m
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(size.y / FRAME_H, size.y / FRAME_H))
			var c := Color("ffe27a") if i % 2 == 0 else Color("ff6a00")
			var half := 10.0 * bsz
			var t := Transform2D(PI * m, at)
			_quad(t, half + 4.0 * bsz, Color(DARK, bit_a))
			_quad(t, half, Color(c, bit_a))
	var sm_a := _keys(p, [[0.0, 0.0], [0.55, 0.0], [0.62, 0.95], [0.92, 0.0], [1.0, 0.0]])
	if sm_a > 0.0:
		var m2 := clampf((p - 0.55) / (0.92 - 0.55), 0.0, 1.0)
		var r := 35.0 * lerpf(0.3, 1.5, m2)
		for v in PUFFS:
			var at := centre + v * m2
			draw_circle(at + Vector2(6, 8), r, Color(DARK, sm_a))
			draw_circle(at, r, Color(SMOKE, sm_a))


func _draw_title(w: float, p: float) -> void:
	var font := MeledakLook.bungee()
	var letters := title.split("")
	var fs := TITLE_SIZE
	var widths := _letter_widths(font, letters, fs)
	var total := _sum(widths)
	var room := w - 14.0 - 26.0 - TITLE_LEFT
	if total > room and total > 0.0:
		fs = maxi(1, floori(fs * room / total))
		widths = _letter_widths(font, letters, fs)
		total = _sum(widths)
	# Right 14 px, middle of the tile, turned 3 degrees and leaned 4.
	var turn := 3.0
	var scale := 1.0
	var shift := Vector2.ZERO
	if p >= 0.0:
		turn = _keys(p, [[0.0, 3.0], [0.48, 3.0], [0.51, 6.0], [0.55, 0.0], [0.6, 4.0], [0.7, 3.0], [1.0, 3.0]])
		scale = _keys(p, [[0.0, 1.0], [0.48, 1.0], [0.51, 1.12], [0.55, 1.05], [0.6, 1.02], [0.7, 1.0], [1.0, 1.0]])
		shift = Vector2(_keys(p, [[0.48, 0.0], [0.51, -8.0], [0.55, 8.0], [0.6, -4.0], [0.7, 0.0], [1.0, 0.0]]),
			_keys(p, [[0.48, 0.0], [0.51, 3.0], [0.55, -3.0], [0.6, 0.0], [1.0, 0.0]]))
	# The extrusion and the lean reach ~26 px past the last letter.
	var origin := Vector2(w - 14.0 - 26.0 - total * 0.5, FRAME_H * 0.5) + shift
	var lean := Transform2D(Vector2(1, 0), Vector2(tan(deg_to_rad(4.0)), 1), Vector2.ZERO)
	var title := Transform2D(deg_to_rad(turn), Vector2(scale, scale), 0.0, origin) * lean
	var bob := 1.0
	if p >= 0.0:
		bob = cos(_t / LETTER_BOB * PI)
	var k := size.y / FRAME_H
	var cap := fs * 0.72
	(material as ShaderMaterial).set_shader_parameter("cap", cap)
	for layer in 3:
		var x := -total * 0.5
		for i in letters.size():
			var sgn := bob if i % 2 == 0 else -bob
			var turn_i := TURNS[i % TURNS.size()]
			var lift_i := LIFTS[i % LIFTS.size()]
			var letter := Transform2D(deg_to_rad(turn_i * sgn), Vector2(x + widths[i] * 0.5, lift_i * sgn + cap * 0.5))
			var t := Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO) * title * letter
			draw_set_transform_matrix(t)
			var base := Vector2(-widths[i] * 0.5 + 1.0, 0.0)
			match layer:
				0:
					for o: Vector2 in [Vector2(20, 20), Vector2(15, 15), Vector2(10, 10), Vector2(5, 5)]:
						var c := DARK if o.x == 20 else (RED_DARK if o.x == 15 else RED)
						draw_string_outline(font, base + o, letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, c)
						draw_string(font, base + o, letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
					draw_string_outline(font, base, letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, DARK)
				1:
					draw_string_outline(font, base, letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color.WHITE)
				2:
					draw_string(font, base, letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, MARK)
			x += widths[i]
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))


static func _letter_widths(font: Font, letters: PackedStringArray, fs: int) -> Array[float]:
	var out: Array[float] = []
	for l in letters:
		out.append(font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 2.0)
	return out


static func _sum(values: Array[float]) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total


## Draws [param tex] (300 px art) centred on [param t]'s origin.
func _picture(tex: Texture2D, t: Transform2D, c: Color) -> void:
	var k := size.y / FRAME_H
	draw_set_transform_matrix(Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO) * t)
	draw_texture_rect(tex, Rect2(-150, -150, 300, 300), false, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))


func _quad(t: Transform2D, half: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([t * Vector2(-half, -half), t * Vector2(half, -half), t * Vector2(half, half), t * Vector2(-half, half)]), c)


## Piecewise-linear keyframes [[at, value], ...] (at in 0..1), sorted.
static func _keys(p: float, keys: Array) -> float:
	if p <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if p <= keys[i][0]:
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var span: float = b[0] - a[0]
			return a[1] if span <= 0.0 else lerpf(a[1], b[1], (p - a[0]) / span)
	return keys[keys.size() - 1][1]


static func _svg(svg: String) -> Texture2D:
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK:
		push_error("MeledakCardArt: SVG art did not load")
		return PlaceholderTexture2D.new()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
