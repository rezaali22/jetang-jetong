## MELEDAK's colours, fonts and the small pictures its 3D arena wears,
## made in code from the approved prototype's canvas drawing (bricks,
## pillar tops, crates, cement floor, item icons, glow, rings). Pictures are
## made once and cached. Colours are the prototype's.
##
## Example:
##   var mat := MeledakLook.flat_material(MeledakLook.brick_texture())
##   var font := MeledakLook.pixel_font()
class_name MeledakLook
extends RefCounted

const FONT_BUNGEE := "res://assets/fonts/Bungee-Regular.ttf"
const FONT_PIXEL := "res://assets/fonts/PressStart2P-Regular.ttf"
const FONT_BALOO := "res://assets/fonts/Baloo2-Variable.ttf"
const FONT_OPEN_SANS := "res://assets/fonts/OpenSans-Variable.ttf"

## Outline, shadows and the HUD's ink.
const INK := Color("3c1361")
const INK_DARK := Color("0b0620")
const BG := Color("2a1650")
const BG_DEEP := Color("1e0e3d")
const YELLOW := Color("ffc93c")
const YELLOW_LIGHT := Color("ffe27a")
const CREAM := Color("fff6c9")
const ORANGE := Color("f06f0e")
const ORANGE_DARK := Color("c2510a")
const RED := Color("e23b3b")
const RED_DARK := Color("8a1020")
const TEAL := Color("2ec4b6")
const PINK := Color("ff3ec8")
const WHITE := Color.WHITE
const PANEL := Color("f5f2fb")
const MUTED := Color("6b5a8a")

## P1..P8.
const PLAYER_COLORS: Array[Color] = [Color("e23b3b"), Color("3d7bff"), Color("2ec46b"), Color("ffb020"),
	Color("9d4edd"), Color("22c3d6"), Color("ff5c9a"), Color("f06f0e")]
## The character per player index (names, the same in both languages).
const CHARACTER_NAMES: Array[String] = ["Koboi", "Mafia", "Futuris", "Bang Distorsi", "Kepang",
	"Pak Kumis", "Kutu Buku", "Kuncir"]
## Main Sendiri's ghosts (pastel sheets, one tint per ghost, cycling).
const GHOST_COLORS: Array[Color] = [Color("cdb8ff"), Color("9ff0d4"), Color("ffc4a8"), Color("a9d8ff")]
## The ghosts' name in the kill feed's colour.
const GHOST_FEED := Color("cdb8ff")
const GHOST_CHEEK := Color("ff9ec4")

const BRICK := Color("a3482a")
const BRICK_ALT := Color("8e3b22")
const BRICK_MORTAR := Color("5e2a1e")
const WALL_TOP := Color("c2643e")
const WALL_TOP_ALT := Color("b4532a")
const WALL_TOP_MORTAR := Color("7a3520")
const STONE := Color("5e5874")
const STONE_LIGHT := Color("7a7392")
const STONE_DARK := Color("4a4560")
const STONE_FLECK := Color("6a6483")
const MOSS := Color("7fa65e")
const CRATE_FRAME := Color("8a5a2b")
const CRATE_FRAME_DARK := Color("7a4c22")
const CRATE_BOARD := Color("f2d08a")
const CRATE_BOARD_FRONT := Color("dda954")
const FLOOR_A := Color("c8cfd6")
const FLOOR_B := Color("c2c9d1")
const FLOOR_GROUT := Color("aab3bd")
## The fire, outside in: outline, red, orange, yellow, white core.
const FIRE: Array[Color] = [Color("3c1361"), Color("e23b3b"), Color("f06f0e"), Color("ffc93c"), Color("fff6c9")]
const FIRE_SCALE: Array[float] = [1.22, 1.0, 0.8, 0.6, 0.36]
const SMOKE := Color("8a7ba8")
const DUST := Color("d9c9a8")

## Texture pixels per tile.
const PX := 64

static var _cache := {}
static var _fonts := {}


## A font by path, loaded once.
static func font(path: String) -> Font:
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


static func bungee() -> Font:
	return font(FONT_BUNGEE)


static func pixel_font() -> Font:
	return font(FONT_PIXEL)


## Baloo 2 at [param weight] (the prototype's buttons and card titles).
static func baloo(weight: int = 800) -> Font:
	return _weighted(FONT_BALOO, weight)


## Open Sans at [param weight] (the prototype's small print).
static func open_sans(weight: int = 700) -> Font:
	return _weighted(FONT_OPEN_SANS, weight)


static func _weighted(path: String, weight: int) -> Font:
	var k := "%s@%d" % [path, weight]
	if not _fonts.has(k):
		var f := FontVariation.new()
		f.base_font = load(path)
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[k] = f
	return _fonts[k]


## An unlit material showing [param tex] (times the vertex colour, which
## carries the face shading), with no shadows to cast.
static func flat_material(tex: Texture2D, color: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


## A plain unlit colour (alpha blends when below 1).
static func color_material(c: Color, vertex_colors: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.vertex_color_use_as_albedo = vertex_colors
	if c.a < 1.0 or vertex_colors:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## The inverted-hull outline: back faces pushed out by [param width], in [constant INK].
static func outline_material(width: float = 0.025) -> StandardMaterial3D:
	var k := "outline%.3f" % width
	if not _cache.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = INK
		m.cull_mode = BaseMaterial3D.CULL_FRONT
		m.grow = true
		m.grow_amount = width
		_cache[k] = m
	return _cache[k]


## A flat picture lying on the floor (or facing the camera when billboarded).
static func decal_material(tex: Texture2D, c: Color = Color.WHITE, billboard: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


# --- Pictures ------------------------------------------------------------------------


## Brick sides of walls and pillars (one tile wide, [param h] tiles tall).
static func brick_texture(h: float = 0.9) -> Texture2D:
	return _cached("brick%.2f" % h, func() -> Image:
		var img := Image.create(PX, int(PX * h), false, Image.FORMAT_RGBA8)
		_bricks(img, Rect2i(0, 0, PX, int(PX * h)), BRICK, BRICK_ALT, BRICK_MORTAR, 9, 18)
		_blend(img, Rect2i(0, 3, PX, 4), Color(INK, 0.45))
		_blend(img, Rect2i(PX - 7, 0, 7, img.get_height()), Color(0, 0, 0, 0.12))
		_border(img, 2, 3, 3, 3)
		return img)


## The outer wall's top: lighter bricks.
static func wall_top_texture() -> Texture2D:
	return _cached("walltop", func() -> Image:
		var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
		_bricks(img, Rect2i(0, 0, PX, PX), WALL_TOP, WALL_TOP_ALT, WALL_TOP_MORTAR, 11, 22)
		_blend(img, Rect2i(0, 0, PX, 4), Color(1, 1, 1, 0.1))
		_border(img, 3, 3, 3, 2)
		return img)


## A pillar's stone top; [param variant] 0 plain, 1 cracked, 2 chipped, 3 mossy.
static func pillar_top_texture(variant: int) -> Texture2D:
	return _cached("ptop%d" % variant, func() -> Image:
		var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
		img.fill(STONE)
		_fill(img, Rect2i(3, 3, PX - 6, 5), STONE_LIGHT)
		_fill(img, Rect2i(3, PX - 9, PX - 6, 5), STONE_DARK)
		for i in 12:
			_fill(img, Rect2i(8 + (i * 17 + variant * 5) % 46, 10 + (i * 11 + variant * 3) % 40, 3, 3), STONE_FLECK)
		match variant:
			1:
				_line(img, Vector2(14, 10), Vector2(26, 26), Color("3f3a52"), 2)
				_line(img, Vector2(26, 26), Vector2(22, 42), Color("3f3a52"), 2)
			2:
				_fill(img, Rect2i(44, 6, 12, 7), Color("4a2016"))
			3:
				_fill(img, Rect2i(6, PX - 16, 10, 6), MOSS)
				_fill(img, Rect2i(12, PX - 13, 8, 5), MOSS)
		_border(img, 3, 3, 3, 2)
		return img)


## A crate's top: frame, cream boards, a diagonal brace, nails.
static func crate_top_texture() -> Texture2D:
	return _cached("ctop", func() -> Image:
		var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
		img.fill(CRATE_FRAME)
		_fill(img, Rect2i(7, 6, PX - 14, PX - 12), CRATE_BOARD)
		for y in range(14, PX - 6, 9):
			_fill(img, Rect2i(7, y, PX - 14, 1), Color("d9ae62"))
		_line(img, Vector2(9, PX - 8), Vector2(PX - 9, 8), Color("b07a3a"), 5)
		_fill(img, Rect2i(3, 2, PX - 6, 3), Color("fff1c9"))
		_nails(img, PX)
		_border(img, 3, 3, 3, 2)
		return img)


## A crate's front: boards and the orange-and-purple hazard sticker.
static func crate_front_texture() -> Texture2D:
	return _cached("cfront", func() -> Image:
		var h := int(PX * 0.7)
		var img := Image.create(PX, h, false, Image.FORMAT_RGBA8)
		img.fill(CRATE_FRAME_DARK)
		_fill(img, Rect2i(7, 4, PX - 14, h - 8), CRATE_BOARD_FRONT)
		for y in range(12, h - 4, 9):
			_fill(img, Rect2i(7, y, PX - 14, 1), Color("b98637"))
		var sticker := Rect2i(PX / 2 - 16, 13, 32, 13)
		_fill(img, sticker, ORANGE)
		for x in range(sticker.position.x - 14, sticker.end.x, 8):
			for k in 4:
				_line(img, Vector2(x + k, sticker.end.y), Vector2(x + k + 6, sticker.position.y), INK, 1, sticker)
		_rect_line(img, sticker, INK)
		_blend(img, Rect2i(0, 2, PX, 3), Color(INK, 0.35))
		_blend(img, Rect2i(PX - 7, 0, 7, h), Color(0, 0, 0, 0.12))
		_nails(img, h)
		_border(img, 3, 3, 2, 3)
		return img)


## The cement floor of the play area, [param cols] x [param rows] tiles
## (the walls' tiles included, left plain), with grout, speckles, cracks
## and the chalk box in the middle. [param solid] says which tiles are
## walls or pillars: their purple contact shadow falls right and down.
static func floor_texture(cols: int, rows: int, solid: Callable, rng_seed: int) -> Texture2D:
	var t := 40
	var img := Image.create(cols * t, rows * t, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for r in range(1, rows - 1):
		for c in range(1, cols - 1):
			_fill(img, Rect2i(c * t, r * t, t, t), FLOOR_A if (c + r) % 2 else FLOOR_B)
	for r in range(1, rows):
		_fill(img, Rect2i(t, r * t, (cols - 2) * t, 1), FLOOR_GROUT)
	for c in range(1, cols):
		_fill(img, Rect2i(c * t, t, 1, (rows - 2) * t), FLOOR_GROUT)
	for i in 900:
		var p := Vector2i(rng.randi_range(t, (cols - 1) * t - 2), rng.randi_range(t, (rows - 1) * t - 2))
		_fill(img, Rect2i(p, Vector2i(2, 2)), Color("b6bfc8") if rng.randf() < 0.5 else Color("d5dbe0"))
	for i in 7:
		var p := Vector2(rng.randf_range(2 * t, (cols - 3) * t), rng.randf_range(2 * t, (rows - 3) * t))
		for k in 4:
			var q := p + Vector2(rng.randf_range(-6, 18), rng.randf_range(-4, 12))
			_line(img, p, q, Color("a3acb6"), 1)
			p = q
	# The chalk box round the middle.
	var mid := Vector2i(cols / 2, rows / 2)
	var box := Rect2i((mid.x - 1) * t + 5, (mid.y - 1) * t + 5, 3 * t - 10, 3 * t - 10)
	_dashed_rect(img, box, Color(1, 1, 1, 0.55))
	for r in rows:
		for c in cols:
			if not solid.call(Vector2i(c, r)):
				continue
			if c + 1 < cols and not solid.call(Vector2i(c + 1, r)):
				_blend(img, Rect2i((c + 1) * t, r * t, 7, t), Color(INK, 0.17))
			if r + 1 < rows and not solid.call(Vector2i(c, r + 1)):
				_blend(img, Rect2i(c * t, (r + 1) * t, t, 5), Color(INK, 0.14))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A white ring (tinted by the material) for the player marks on the floor.
static func ring_texture() -> Texture2D:
	return _cached("ring", func() -> Image:
		return _radial(128, func(d: float) -> Color:
			var a := 0.22 if d < 0.8 else (1.0 if d < 0.98 else 0.0)
			return Color(1, 1, 1, a)))


## A soft round shadow.
static func blob_texture() -> Texture2D:
	return _cached("blob", func() -> Image:
		return _radial(64, func(d: float) -> Color:
			return Color(1, 1, 1, clampf((1.0 - d) * 2.2, 0.0, 1.0))))


## A soft glow, bright in the middle.
static func glow_texture() -> Texture2D:
	return _cached("glow", func() -> Image:
		return _radial(64, func(d: float) -> Color:
			return Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 1.6))))


## A burn mark: a blot with eight rays (the prototype's 22 px blot, rays
## 18 to 28 px out); tinted and faded by the material.
static func scorch_texture() -> Texture2D:
	return _cached("scorch", func() -> Image:
		var img := _radial(96, func(d: float) -> Color:
			return Color(1, 1, 1, 1.0 if d < 0.78 else 0.0))
		for i in 8:
			var a := i / 8.0 * TAU
			_line(img, Vector2(48, 48) + Vector2(cos(a), sin(a)) * 31, Vector2(48, 48) + Vector2(cos(a), sin(a)) * 46, Color.WHITE, 4)
		return img)


## A hard-edged round disc (fire, smoke), white for tinting.
static func disc_texture() -> Texture2D:
	return _cached("disc", func() -> Image:
		return _radial(64, func(d: float) -> Color:
			return Color(1, 1, 1, clampf((1.0 - d) * 24.0, 0.0, 1.0))))


## A five-pointed star (dizzy stars, sparks).
static func star_texture() -> Texture2D:
	return _cached("star", func() -> Image:
		var pts := PackedVector2Array()
		for i in 10:
			var a := i / 10.0 * TAU - PI / 2.0
			pts.append(Vector2(32, 32) + Vector2(cos(a), sin(a)) * (30.0 if i % 2 == 0 else 13.0))
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		_polygon(img, pts, Color.WHITE)
		return img)


## The item capsule: cream disc, purple ring, coloured middle, white icon.
static func item_texture(kind: MeledakArenaState.Item) -> Texture2D:
	return _cached("item%d" % kind, func() -> Image:
		var n := 128
		var inner: Color = [ORANGE, RED, TEAL][kind]
		var img := _radial(n, func(d: float) -> Color:
			if d < 0.66:
				return inner
			if d < 0.8:
				return Color("fff4e0")
			if d < 0.98:
				return INK
			return Color(0, 0, 0, 0))
		var k := n / 64.0
		var icon := PackedVector2Array()
		match kind:
			MeledakArenaState.Item.FIRE:
				for p in [Vector2(32, 15), Vector2(44, 30), Vector2(43, 40), Vector2(32, 48), Vector2(21, 41), Vector2(20, 31), Vector2(28, 27)]:
					icon.append(p * k)
				_polygon(img, icon, Color.WHITE)
			MeledakArenaState.Item.BOMB:
				_fill(img, Rect2i(Vector2i(Vector2(22, 24) * k), Vector2i(Vector2(6, 20) * k)), Color.WHITE)
				_fill(img, Rect2i(Vector2i(Vector2(29, 20) * k), Vector2i(Vector2(6, 24) * k)), Color.WHITE)
				_fill(img, Rect2i(Vector2i(Vector2(36, 24) * k), Vector2i(Vector2(6, 20) * k)), Color.WHITE)
				_fill(img, Rect2i(Vector2i(Vector2(38, 14) * k), Vector2i(Vector2(6, 6) * k)), YELLOW_LIGHT)
			MeledakArenaState.Item.SHOE:
				for p in [Vector2(19, 20), Vector2(31, 20), Vector2(31, 33), Vector2(45, 37), Vector2(45, 44), Vector2(19, 44)]:
					icon.append(p * k)
				_polygon(img, icon, Color.WHITE)
		_fill(img, Rect2i(Vector2i(Vector2(14, 14) * k), Vector2i(Vector2(8, 4) * k)), Color(1, 1, 1, 0.7))
		return img)


# --- Raster helpers ----------------------------------------------------------------


static func _cached(k: String, make: Callable) -> Texture2D:
	if not _cache.has(k):
		var img: Image = make.call()
		img.generate_mipmaps()
		_cache[k] = ImageTexture.create_from_image(img)
	return _cache[k]


static func _fill(img: Image, r: Rect2i, c: Color) -> void:
	var clip := r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if clip.has_area():
		img.fill_rect(clip, c)


static func _blend(img: Image, r: Rect2i, c: Color) -> void:
	var clip := r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	for y in range(clip.position.y, clip.end.y):
		for x in range(clip.position.x, clip.end.x):
			img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


static func _bricks(img: Image, area: Rect2i, base: Color, alt: Color, mortar: Color, bh: int, bw: int) -> void:
	_fill(img, area, mortar)
	var j := 0
	var y := area.position.y
	while y < area.end.y:
		var off := (j % 2) * bw / 2
		var x := area.position.x - off
		while x < area.end.x:
			var x1 := maxi(area.position.x, x + 1)
			var x2 := mini(area.end.x, x + bw - 1)
			if x2 > x1:
				var h := mini(bh - 2, area.end.y - y - 1)
				_fill(img, Rect2i(x1, y + 1, x2 - x1, h), alt if (x * 3 + j * 7) % 5 == 0 else base)
				_fill(img, Rect2i(x1, y + 1, x2 - x1, 1), base.lightened(0.14))
			x += bw
		y += bh
		j += 1


## The purple sprite outline: [param l]eft, [param r]ight, [param t]op and
## [param b]ottom edge thickness in pixels.
static func _border(img: Image, l: int, r: int, t: int, b: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_fill(img, Rect2i(0, 0, l, h), INK)
	_fill(img, Rect2i(w - r, 0, r, h), INK)
	_fill(img, Rect2i(0, 0, w, t), INK)
	_fill(img, Rect2i(0, h - b, w, b), INK)


static func _nails(img: Image, h: int) -> void:
	for p in [Vector2i(4, 3), Vector2i(PX - 7, 3), Vector2i(4, h - 6), Vector2i(PX - 7, h - 6)]:
		_fill(img, Rect2i(p, Vector2i(3, 3)), Color("4a2e14"))


static func _line(img: Image, a: Vector2, b: Vector2, c: Color, w: int, clip: Rect2i = Rect2i()) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var r := Rect2i(Vector2i(p) - Vector2i(w / 2, w / 2), Vector2i(w, w))
		if clip.has_area():
			r = r.intersection(clip)
		_fill(img, r, c)


static func _rect_line(img: Image, r: Rect2i, c: Color) -> void:
	_fill(img, Rect2i(r.position, Vector2i(r.size.x, 1)), c)
	_fill(img, Rect2i(r.position + Vector2i(0, r.size.y - 1), Vector2i(r.size.x, 1)), c)
	_fill(img, Rect2i(r.position, Vector2i(1, r.size.y)), c)
	_fill(img, Rect2i(r.position + Vector2i(r.size.x - 1, 0), Vector2i(1, r.size.y)), c)


static func _dashed_rect(img: Image, r: Rect2i, c: Color) -> void:
	for x in range(r.position.x, r.end.x, 11):
		_blend(img, Rect2i(x, r.position.y, 6, 2), c)
		_blend(img, Rect2i(x, r.end.y - 2, 6, 2), c)
	for y in range(r.position.y, r.end.y, 11):
		_blend(img, Rect2i(r.position.x, y, 2, 6), c)
		_blend(img, Rect2i(r.end.x - 2, y, 2, 6), c)


## A square image filled by distance from the middle (0 centre, 1 edge).
static func _radial(n: int, shade: Callable) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var h := n * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - h, y + 0.5 - h).length() / h
			img.set_pixel(x, y, shade.call(d))
	return img


static func _polygon(img: Image, pts: PackedVector2Array, c: Color) -> void:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				img.set_pixel(x, y, c)
