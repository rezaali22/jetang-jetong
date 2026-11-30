## Makes the flat background of a logo PNG transparent, once, offline.
##
## The logo files from the designer have an opaque navy (#2A1E5C) background.
## The title screen draws temple silhouettes behind the logo, so the logo needs
## a transparent background. Keying it here keeps that work off the phone.
##
## Usage (from the project root):
##   godot --headless --path . -s res://tools/asset-pipeline/key_logo_background.gd -- <in.png> <out.png> [tolerance]
extends SceneTree

const DEFAULT_TOLERANCE := 0.06


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <in.png> <out.png> [tolerance]")
		quit(1)
		return
	var tolerance := float(args[2]) if args.size() > 2 else DEFAULT_TOLERANCE
	var image := Image.load_from_file(ProjectSettings.globalize_path(args[0]))
	if image == null:
		push_error("cannot load %s" % args[0])
		quit(1)
		return
	image.convert(Image.FORMAT_RGBA8)
	var key := image.get_pixel(0, 0)
	var keyed := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			var d: float = abs(c.r - key.r) + abs(c.g - key.g) + abs(c.b - key.b)
			if d <= tolerance:
				image.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
				keyed += 1
	var err := image.save_png(ProjectSettings.globalize_path(args[1]))
	print("keyed %d px of %d, key=%s, saved %s (err %d)" % [keyed, image.get_width() * image.get_height(), key.to_html(), args[1], err])
	quit(err)
