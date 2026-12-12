## TOTEM's card on "Pilih minigame", drawn live from the prototype's tile:
## deep blue with a faint cyan grid, a tilted stack of three containers
## (MERSEK, KMTK, EVERGRIN) in a cyan glow, and the name ([member title],
## "TOTEM" until set) in Bungee, tipped -4 degrees: an ink layer with a
## cyan drop, a white edge, and a sunset gradient face.
##
## Drawn in the prototype's 360 x 116 tile frame, scaled to the card's
## height (a wider card widens the frame).
##
## Example:
##   var art := TotemCardArt.new()
##   tile.add_child(art)
##   art.selected = true
class_name TotemCardArt
extends Control

const FRAME_H := 116.0
const BG := Color("0a1a3c")
const GRID_V := Color(0.0, 0.898, 1.0, 0.32 * 0.6)
const GRID_H := Color(0.0, 0.898, 1.0, 0.22 * 0.6)
const STACK_AT := Vector2(86, 60)
const STACK_TURN := -0.13
const STACK_SCALE := 0.92
## Bottom to top: (colour, wear) as the prototype's tile.
const STACK: Array[Vector2i] = [Vector2i(1, 1), Vector2i(0, 0), Vector2i(2, 2)]
const TITLE_SIZE := 56
const TITLE_RIGHT := 16.0
## The title's left edge may not come further in than this (frame px),
## clear of the stack; a longer name is drawn smaller.
const TITLE_LEFT := 168.0
## The face is drawn in this marker colour and recoloured by the shader.
const MARK := Color(1, 0, 1)
const TITLE_SHADER := """shader_type canvas_item;
uniform float top = -40.0;
uniform float bottom = 0.0;
varying vec2 local_pos;
void vertex() { local_pos = VERTEX; }
vec3 band(float k) {
	vec3 a = vec3(1.0, 0.984, 0.816);
	vec3 b = vec3(1.0, 0.882, 0.29);
	vec3 c = vec3(1.0, 0.69, 0.0);
	vec3 d = vec3(1.0, 0.416, 0.0);
	vec3 e = vec3(0.91, 0.125, 0.102);
	if (k < 0.38) return mix(a, b, k / 0.38);
	if (k < 0.5) return mix(b, c, (k - 0.38) / 0.12);
	if (k < 0.51) return mix(c, d, (k - 0.5) / 0.01);
	return mix(d, e, (k - 0.51) / 0.49);
}
void fragment() {
	vec4 c = COLOR;
	if (c.r > 0.98 && c.g < 0.02 && c.b > 0.98) {
		c.rgb = band(clamp((local_pos.y - top) / (bottom - top), 0.0, 1.0));
	}
	COLOR = c;
}
"""

## Picked (the tile draws its own ring); kept for the same API as
## [MeledakCardArt].
var selected := false
## The name on the card, in capitals (the database's name, see
## [method MinigameCatalog.name_of]).
var title := "TOTEM":
	set(value):
		title = value.to_upper()
		queue_redraw()
## Darkened, as the picker shows cards that are not picked.
var dimmed := false:
	set(value):
		dimmed = value
		var d := MinigameSelectView.Tile.DIM_BRIGHTNESS
		modulate = Color(d, d, d) if value else Color.WHITE

static var _shader: Shader
static var _crates: Texture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if _shader == null:
		_shader = Shader.new()
		_shader.code = TITLE_SHADER
		var cfg: TotemConfig = load(TotemConfig.DEFAULT_PATH)
		_crates = cfg.crates if cfg else null
	var m := ShaderMaterial.new()
	m.shader = _shader
	material = m
	resized.connect(queue_redraw)


func _draw() -> void:
	var k := size.y / FRAME_H
	var w := size.x / k
	var base := Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(base)
	draw_rect(Rect2(0, 0, w, FRAME_H), BG)
	var x := 0.0
	while x < w:
		draw_rect(Rect2(x, 0, 2, FRAME_H), GRID_V)
		x += 40.0
	var y := 0.0
	while y < FRAME_H:
		draw_rect(Rect2(0, y, w, 2), GRID_H)
		y += 16.0
	# The stack's cyan glow and dark backing, then the boxes.
	var stack := base * Transform2D(STACK_TURN, Vector2(STACK_SCALE, STACK_SCALE), 0.0, STACK_AT)
	var box := TotemArt.BOX
	var back := Rect2(-box.x * 0.5, -box.y * 1.5, box.x, box.y * 3.0)
	draw_set_transform_matrix(stack * Transform2D(0.0, Vector2(6, 6)))
	for i in 7:
		var g := 14.0 * (1.0 - i / 7.0)
		TotemArt.round_box(self, back.grow(g), g, Color(0.0, 0.898, 1.0, 0.6 / 7.0))
	draw_rect(back, Color(TotemArt.INK, 0.9))
	draw_set_transform_matrix(stack)
	for i in STACK.size():
		var c := STACK[i]
		TotemArt.crate(self, _crates, c.x, c.y, Vector2(-box.x * 0.5, -box.y * 1.5 + i * box.y))
	_draw_title(base, w)
	draw_set_transform(Vector2.ZERO)


func _draw_title(base: Transform2D, w: float) -> void:
	var f := TotemArt.bungee()
	var fs := TITLE_SIZE
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var room := w - TITLE_RIGHT - TITLE_LEFT
	if tw > room and tw > 0.0:
		fs = maxi(1, floori(fs * room / tw))
		tw = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cap := fs * 0.72
	var centre := Vector2(w - TITLE_RIGHT - tw * 0.5, FRAME_H * 0.5)
	draw_set_transform_matrix(base * Transform2D(deg_to_rad(-4.0), centre))
	var at := Vector2(-tw * 0.5, cap * 0.5)
	# The shader sees the text in this transform's space (as [MeledakCardArt]).
	(material as ShaderMaterial).set_shader_parameter("top", at.y - cap)
	(material as ShaderMaterial).set_shader_parameter("bottom", at.y)
	# Ink with a cyan drop, a white edge, then the gradient face.
	draw_string_outline(f, at + Vector2(4, 5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, TotemArt.CYAN)
	draw_string(f, at + Vector2(4, 5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TotemArt.CYAN)
	draw_string_outline(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, TotemArt.INK)
	draw_string_outline(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color.WHITE)
	draw_string(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, MARK)
