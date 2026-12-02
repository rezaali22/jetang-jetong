## Builds the app icons from the Jetang Jetong wordmark, once, offline.
##
## Outputs (all under res://assets/images/logo/):
##   app_icon.png                 1024 px, purple sunburst + wordmark (desktop
##                                icon, Android legacy launcher icon)
##   app_icon_foreground.png      432 px, wordmark on transparent, kept inside
##                                Android's adaptive-icon safe circle
##   app_icon_background.png      432 px, purple sunburst only
##
## Usage (from the project root):
##   godot --headless --path . -s res://tools/asset-pipeline/make_app_icon.gd
extends SceneTree

const WORDMARK := "res://assets/images/logo/jetang_jetong_wordmark.svg"
const OUT_DIR := "res://assets/images/logo/"
const BASE := "#2A1650"
const RAY := "#3A1F6E"
const RAYS := 12
## Wordmark width as a share of the full icon.
const FULL_WIDTH := 0.84
## Adaptive icons: launchers mask to a circle 66/108 of the canvas; the
## wordmark's corners must stay inside it, with a small margin.
const SAFE_DIAMETER := 432.0 * 66.0 / 108.0 * 0.94


func _init() -> void:
	var svg := FileAccess.get_file_as_string(WORDMARK)
	if svg.is_empty():
		push_error("cannot read %s" % WORDMARK)
		quit(1)
		return
	var probe := _raster(svg, 1.0)
	var box := probe.get_used_rect()
	var aspect := float(box.size.y) / float(box.size.x)

	var full := _sunburst(1024)
	_stamp(full, svg, box, 1024.0 * FULL_WIDTH)
	_save(full, "app_icon.png")

	var fg := Image.create_empty(432, 432, false, Image.FORMAT_RGBA8)
	_stamp(fg, svg, box, SAFE_DIAMETER / sqrt(1.0 + aspect * aspect))
	_save(fg, "app_icon_foreground.png")

	_save(_sunburst(432), "app_icon_background.png")
	quit(0)


func _raster(svg: String, scale: float) -> Image:
	var image := Image.new()
	image.load_svg_from_string(svg, scale)
	image.convert(Image.FORMAT_RGBA8)
	return image


## Draws the wordmark [param width] px wide, centred on [param target].
func _stamp(target: Image, svg: String, box_at_1x: Rect2i, width: float) -> void:
	var scale := width / float(box_at_1x.size.x)
	var mark := _raster(svg, scale)
	var used := mark.get_used_rect()
	var at := (Vector2i(target.get_width(), target.get_height()) - used.size) / 2
	target.blend_rect(mark, used, at)


func _sunburst(size: int) -> Image:
	var c := size / 2.0
	var r := size * 1.5
	var wedges := ""
	for i in RAYS:
		var a0 := TAU * float(i) / RAYS
		var a1 := a0 + TAU / RAYS / 2.0
		wedges += "<polygon points=\"%f,%f %f,%f %f,%f\"/>" % [
			c, c, c + cos(a0) * r, c + sin(a0) * r, c + cos(a1) * r, c + sin(a1) * r]
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\">" % [size, size] \
			+ "<rect width=\"%d\" height=\"%d\" fill=\"%s\"/><g fill=\"%s\">%s</g></svg>" % [size, size, BASE, RAY, wedges]
	return _raster(svg, 1.0)


func _save(image: Image, file: String) -> void:
	var err := image.save_png(ProjectSettings.globalize_path(OUT_DIR + file))
	print("%s err %d" % [file, err])
