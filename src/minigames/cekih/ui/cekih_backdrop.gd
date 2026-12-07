## A full-screen CEKIH backdrop: a photo covering the screen (anchored 40%
## down, as the design's background-position: center 40%), optional dark
## bands at the top and bottom, and thin CRT scanlines over everything.
##
## Example:
##   add_child(CekihBackdrop.new(cfg.play_backdrop, true, 0.0))   # behind play
##   add_child(CekihBackdrop.new(null, false, 0.18))              # scanlines on top
class_name CekihBackdrop
extends Control

## The design's dark bands: (from, to, alpha) as shares of the height.
const BANDS: Array[Vector3] = [Vector3(0.0, 0.18, 0.5), Vector3(0.6, 0.78, 0.45), Vector3(0.78, 1.0, 0.75)]
const BACKING := Color("10142b")

var photo: Texture2D
var bands: bool
var scanline_alpha: float


func _init(p_photo: Texture2D, p_bands: bool, p_scanline_alpha: float) -> void:
	photo = p_photo
	bands = p_bands
	scanline_alpha = p_scanline_alpha
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## [param tex] darkened to [param brightness] and greyed to [param saturation]
## (1 = as is), for the results screen. Made from the image once.
static func dimmed(tex: Texture2D, brightness: float, saturation: float) -> Texture2D:
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.adjust_bcs(brightness, 1.0, saturation)
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	if photo:
		draw_rect(Rect2(Vector2.ZERO, size), BACKING)
		var ts := photo.get_size()
		var k := maxf(size.x / ts.x, size.y / ts.y)
		var dst := ts * k
		draw_texture_rect(photo, Rect2((size - dst) * Vector2(0.5, 0.4), dst), false)
	if bands:
		for b in BANDS:
			draw_rect(Rect2(0, size.y * b.x, size.x, size.y * (b.y - b.x)), Color(CekihLook.INK, b.z))
	if scanline_alpha > 0.0:
		var line := Color(0, 0, 0, scanline_alpha)
		var y := 0.0
		while y < size.y:
			draw_rect(Rect2(0, y, size.x, 2), line)
			y += 4.0
