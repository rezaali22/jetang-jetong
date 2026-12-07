## Draws a minigame art card (Cekih) from the prototype's stage tile, for
## bake_minigame_cards.gd to render into PNGs once, offline: drawn live it
## costs the picker a stall when it opens (four outlined labels, a custom
## shader, a large picture). The look:
##   - purple sun rays around 18% across, half way down
##   - the card picture tilted -6°, over a dark hard shadow and a cyan glow
##     (the fx texture the baker makes from the picture's alpha)
##   - dark scanlines over everything
##   - the title in Bungee, tilted and slanted: a thick dark outline, a pink
##     copy of the letters dropped down-right over it, a white outline, then
##     a yellow-to-red fill
## Sized in design px of a 116 px tall card and scaled to the card's height.
##
## Example:
##   var art: Control = preload("res://tools/asset-pipeline/minigame_cards/minigame_art_card.gd").new()
##   art.size = Vector2(720, 232)
##   art.set_art(picture, fx, "CEKIH")
##   art.dimmed = true
extends Control

const SHADER_PATH := "res://tools/asset-pipeline/minigame_cards/canvas_ui_minigame_art_card.gdshader"
const BUNGEE_PATH := "res://assets/fonts/Bungee-Regular.ttf"

## Card height the numbers below are in.
const DESIGN_H := 116.0

const BG := Color("#16083a")
const RAY := Color("#2b0e63")
## Ray centre as a fraction of the card.
const RAY_CENTER := Vector2(0.18, 0.5)
## Each ray and each gap, in degrees.
const RAY_DEG := 9.0

## Picture box before the tilt: left/top and height (width keeps the ratio).
const PIC_POS := Vector2(-6, -34)
const PIC_H := 180.0
const PIC_TILT := -6.0
## Room round the picture in the fx texture, in fx pixels, and the fx
## texture's pixels per design px.
const FX_PAD := 40.0
const FX_SCALE := 2.0

## Scanlines: a 4 px period, the bottom 2 px of each dark.
const SCAN_PERIOD := 4.0
const SCAN_DARK := 2.0
const SCAN_ALPHA := 0.2

## The title sits centred between these insets from the left and right.
const TITLE_LEFT := 126.0
const TITLE_RIGHT := 22.0
const TITLE_SIZE := 58
const TITLE_SPACING := 1
const TITLE_TILT := -3.0
## CSS skewX(-6deg): Godot's skew turns the y axis the other way round.
const TITLE_SKEW := 6.0
const INK := Color("#0b0620")
## Outline widths as Godot's outline_size, matched by eye to the CSS
## -webkit-text-stroke 13px (dark) and 6px (white) with paint-order stroke
## fill, i.e. 6.5 and 3 px showing outside the letters.
const INK_OUTLINE := 26
const PINK := Color("#ff3cc8")
## The CSS text-shadow 4px 5px: Chrome paints it for the letters' fill,
## after their stroke, so it shows over the dark outline.
const PINK_DROP := Vector2(4, 5)
const WHITE_OUTLINE := 12

## Darkened and greyed through the shader, for cards that are not picked.
var dimmed: bool = false:
	set(value):
		if value == dimmed:
			return
		dimmed = value
		_apply_dim()

## Rays and scanlines by card size: [ray pts, ray idx, ray colours,
## scan pts, scan idx, scan colours].
static var _mesh_cache := {}
static var _shader: Shader
static var _font: FontVariation

var _art: Texture2D
var _fx: Texture2D
var _title := Node2D.new()
var _ink := Label.new()
var _pink := Label.new()
var _white := Label.new()
var _fill := Label.new()
var _fill_mat := ShaderMaterial.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _shader == null:
		_shader = load(SHADER_PATH)
		_font = FontVariation.new()
		_font.base_font = load(BUNGEE_PATH)
		_font.spacing_glyph = TITLE_SPACING
	material = ShaderMaterial.new()
	material.shader = _shader
	_fill_mat.shader = _shader
	_fill_mat.set_shader_parameter("gradient_amount", 1.0)

	_title.use_parent_material = true
	add_child(_title)
	for l: Label in [_ink, _pink, _white, _fill]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.add_theme_font_override("font", _font)
		l.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		l.use_parent_material = l != _fill
		_title.add_child(l)
	_fill.material = _fill_mat
	_ink.add_theme_color_override("font_color", INK)
	_ink.add_theme_color_override("font_outline_color", INK)
	_pink.add_theme_color_override("font_color", PINK)
	_white.add_theme_color_override("font_color", Color.WHITE)
	_white.add_theme_color_override("font_outline_color", Color.WHITE)
	_fill.add_theme_color_override("font_color", Color.WHITE)
	_apply_dim()


## Shows [param art] over its shadow + glow [param fx] (may be null), with
## [param title] (already upper case) over both.
func set_art(art: Texture2D, fx: Texture2D, title: String) -> void:
	_art = art
	_fx = fx
	queue_redraw()
	for l: Label in [_ink, _pink, _white, _fill]:
		l.text = title
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()
		queue_redraw()


func _apply_dim() -> void:
	var amount := 1.0 if dimmed else 0.0
	(material as ShaderMaterial).set_shader_parameter("dim_amount", amount)
	_fill_mat.set_shader_parameter("dim_amount", amount)


func _layout() -> void:
	if size.y <= 0.0:
		return
	var k := size.y / DESIGN_H
	var font_size := int(round(TITLE_SIZE * k))
	var line_h := _font.get_height(font_size)
	var w := _font.get_string_size(_fill.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 4.0 * INK_OUTLINE * k
	for l: Label in [_ink, _pink, _white, _fill]:
		l.add_theme_font_size_override("font_size", font_size)
		l.position = Vector2(-w * 0.5, -line_h * 0.5)
		l.size = Vector2(w, line_h)
	_ink.add_theme_constant_override("outline_size", int(round(INK_OUTLINE * k)))
	_pink.position += PINK_DROP * k
	_white.add_theme_constant_override("outline_size", int(round(WHITE_OUTLINE * k)))
	# The gradient runs over the text's line box, in the fill label's own y.
	_fill_mat.set_shader_parameter("grad_top", 0.0)
	_fill_mat.set_shader_parameter("grad_bottom", line_h)
	var left := TITLE_LEFT * k
	_title.position = Vector2((left + size.x - TITLE_RIGHT * k) * 0.5, size.y * 0.5)
	_title.rotation = deg_to_rad(TITLE_TILT)
	_title.skew = deg_to_rad(TITLE_SKEW)


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var mesh: Array = _mesh_cache.get(size, [])
	if mesh.is_empty():
		mesh = _meshes(size)
		_mesh_cache[size] = mesh
	var ci := get_canvas_item()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	RenderingServer.canvas_item_add_triangle_array(ci, mesh[1], mesh[0], mesh[2])
	if _art:
		var k := size.y / DESIGN_H
		var pic := Vector2(PIC_H * _art.get_width() / float(_art.get_height()), PIC_H) * k
		var centre := PIC_POS * k + pic * 0.5
		draw_set_transform(centre, deg_to_rad(PIC_TILT))
		if _fx:
			var fx_size := Vector2(_fx.get_size()) * (pic.y / (_fx.get_height() - FX_PAD * 2.0))
			draw_texture_rect(_fx, Rect2(-fx_size * 0.5, fx_size), false)
		draw_texture_rect(_art, Rect2(-pic * 0.5, pic), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	RenderingServer.canvas_item_add_triangle_array(ci, mesh[4], mesh[3], mesh[5])


## The ray wedges and scanline strips for a card of [param card]: points,
## indices and colours of each. Wedges reach past the card; clip_contents
## trims them.
static func _meshes(card: Vector2) -> Array:
	var k := card.y / DESIGN_H
	var c := card * RAY_CENTER
	var reach := card.length() * 2.0
	var ray_pts := PackedVector2Array()
	var ray_idx := PackedInt32Array()
	# CSS conic angles run clockwise from straight up; the lighter colour
	# fills the second RAY_DEG of every pair.
	var a := RAY_DEG
	while a < 360.0:
		var base := ray_pts.size()
		ray_pts.append(c)
		for deg in [a, a + RAY_DEG]:
			var t := deg_to_rad(deg)
			ray_pts.append(c + Vector2(sin(t), -cos(t)) * reach)
		ray_idx.append_array([base, base + 1, base + 2])
		a += RAY_DEG * 2.0
	var ray_cols := PackedColorArray()
	ray_cols.resize(ray_pts.size())
	ray_cols.fill(RAY)

	var scan_pts := PackedVector2Array()
	var scan_idx := PackedInt32Array()
	# Measured from the bottom edge, like CSS repeating-linear-gradient(0deg).
	var y := card.y
	while y > 0.0:
		var top := maxf(y - SCAN_DARK * k, 0.0)
		var base := scan_pts.size()
		scan_pts.append_array([Vector2(0, top), Vector2(card.x, top), Vector2(card.x, y), Vector2(0, y)])
		scan_idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		y -= SCAN_PERIOD * k
	var scan_cols := PackedColorArray()
	scan_cols.resize(scan_pts.size())
	scan_cols.fill(Color(0, 0, 0, SCAN_ALPHA))
	return [ray_pts, ray_idx, ray_cols, scan_pts, scan_idx, scan_cols]
