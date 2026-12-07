## Bakes the "Pilih minigame" art cards (Cekih) into PNGs, once, offline.
## The game draws one texture per card instead of building the card live
## (outlined labels, a custom shader, a large picture), which made the picker
## stall when it opened.
##
## For every id in the catalog's art_ids:
##   in:  res://tools/asset-pipeline/minigame_cards/<id>.png   the card picture
##   out: the catalog's art_paths entry (e.g. assets/images/minigames/cekih_card.png)
##        and the same name ending in _dim.png (the card when not picked)
## at SCALE times the picker card's design size, so it stays sharp on phones.
## The title is the minigame's name (MG_<ID>, Indonesian) in capitals.
##
## Needs a renderer, so not --headless. Usage (from the project root):
##   godot --path . --windowed -s res://tools/asset-pipeline/minigame_cards/bake_minigame_cards.gd
extends SceneTree

const ArtCard := preload("res://tools/asset-pipeline/minigame_cards/minigame_art_card.gd")
const SRC_DIR := "res://tools/asset-pipeline/minigame_cards/"
const DIM_SUFFIX := "_dim.png"
const LOCALE := "id"
## Output pixels per design px.
const SCALE := 2.0
## The CSS drop-shadow(0 0 8px rgba(0,229,255,.55)): sigma is half the radius.
const GLOW_SIGMA := 4.0
const GLOW := Color(0.0, 229.0 / 255.0, 1.0)
const GLOW_ALPHA := 0.55
## The CSS drop-shadow(5px 5px 0 #0b0620).
const SHADOW_OFFSET := Vector2(5, 5)
const SHADOW := Color("#0b0620")
## Frames to let the viewport draw before reading it back.
const SETTLE_FRAMES := 3

var _jobs: Array = []
var _view: SubViewport
var _card: Control
var _frame := 0


func _initialize() -> void:
	TranslationServer.set_locale(LOCALE)
	var catalog: MinigameCatalog = load(MinigameCatalog.DEFAULT_PATH)
	var design := Vector2(
		(MinigameSelectView.COLS_SIZE.x - MinigameSelectView.COLUMN_GAP * (MinigameSelectView.COLUMNS - 1))
			/ MinigameSelectView.COLUMNS - MinigameSelectView.CARD_INSET * 2.0,
		MinigameSelectView.STEP)
	_view = SubViewport.new()
	_view.size = Vector2i((design * SCALE).round())
	_view.transparent_bg = false
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_card = ArtCard.new()
	_card.size = Vector2(_view.size)
	_view.add_child(_card)
	for i in mini(catalog.art_ids.size(), catalog.art_paths.size()):
		var id := catalog.art_ids[i]
		var picture := Image.load_from_file(ProjectSettings.globalize_path(SRC_DIR + id + ".png"))
		if picture == null or picture.is_empty():
			push_error("bake: no picture for %s in %s" % [id, SRC_DIR])
			continue
		picture.convert(Image.FORMAT_RGBA8)
		var out := catalog.art_paths[i]
		_jobs.append([id, picture, out, false])
		_jobs.append([id, picture, out.get_basename() + DIM_SUFFIX, true])
	_start_job()


func _process(_delta: float) -> bool:
	if _jobs.is_empty():
		return true
	_frame += 1
	if _frame < SETTLE_FRAMES:
		return false
	var job: Array = _jobs.pop_front()
	var path := ProjectSettings.globalize_path(job[2])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var img := _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	print("bake: %s -> %s (%dx%d)" % [job[0], job[2], img.get_width(), img.get_height()])
	if _jobs.is_empty():
		return true
	_start_job()
	return false


func _start_job() -> void:
	if _jobs.is_empty():
		return
	var job: Array = _jobs[0]
	var picture: Image = job[1]
	var fx := ImageTexture.create_from_image(_bake_fx(picture))
	var title := TranslationServer.translate(MinigameCatalog.name_key(job[0])).to_upper()
	_card.set_art(ImageTexture.create_from_image(picture), fx, title)
	_card.dimmed = job[3]
	_frame = 0


## The picture's dark hard shadow under a cyan glow of picture + shadow (the
## prototype's two CSS drop-shadows), without the picture itself, at
## ArtCard.FX_SCALE px per design px with ArtCard.FX_PAD px of room round it.
func _bake_fx(picture: Image) -> Image:
	var k := ArtCard.FX_SCALE
	var pad := int(ArtCard.FX_PAD)
	var ih := int(round(ArtCard.PIC_H * k))
	var iw := int(round(picture.get_width() * ih / float(picture.get_height())))
	var img := picture.duplicate() as Image
	img.resize(iw, ih, Image.INTERPOLATE_LANCZOS)
	var w := iw + pad * 2
	var h := ih + pad * 2
	var off := Vector2i((SHADOW_OFFSET * k).round())
	var a_img := PackedFloat32Array()
	a_img.resize(w * h)
	var a_sh := PackedFloat32Array()
	a_sh.resize(w * h)
	for y in ih:
		for x in iw:
			var al := img.get_pixel(x, y).a
			a_img[(y + pad) * w + x + pad] = al
			a_sh[(y + pad + off.y) * w + x + pad + off.x] = al
	var glow := PackedFloat32Array()
	glow.resize(w * h)
	for i in w * h:
		glow[i] = a_img[i] + a_sh[i] * (1.0 - a_img[i])
	# Three box blurs each way approximate a Gaussian of GLOW_SIGMA.
	var sigma := GLOW_SIGMA * k
	var r := int(round((sqrt(4.0 * sigma * sigma + 1.0) - 1.0) * 0.5))
	for p in 3:
		glow = _box_blur(glow, w, h, r, true)
		glow = _box_blur(glow, w, h, r, false)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var i := y * w + x
			var ga := glow[i] * GLOW_ALPHA
			var sa := a_sh[i]
			var a := sa + ga * (1.0 - sa)
			if a <= 0.0:
				continue
			var c := (SHADOW * sa + GLOW * ga * (1.0 - sa)) / a
			out.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return out


## One running-sum box blur of radius [param r] along rows or columns.
static func _box_blur(a: PackedFloat32Array, w: int, h: int, r: int, rows: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * h)
	var n := w if rows else h
	var lines := h if rows else w
	var div := 1.0 / (2 * r + 1)
	for l in lines:
		var acc := 0.0
		for i in range(-r, r + 1):
			var j := clampi(i, 0, n - 1)
			acc += a[(l * w + j) if rows else (j * w + l)]
		for i in n:
			out[(l * w + i) if rows else (i * w + l)] = acc * div
			var add := mini(i + r + 1, n - 1)
			var sub := maxi(i - r, 0)
			acc += a[(l * w + add) if rows else (add * w + l)] - a[(l * w + sub) if rows else (sub * w + l)]
	return out
