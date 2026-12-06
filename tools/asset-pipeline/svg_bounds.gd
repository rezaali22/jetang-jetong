## Prints the drawn bounds of SVG files, for extract_loading_scenes.py.
##
##   godot --headless --script svg_bounds.gd -- SCALE FILE.svg [FILE.svg ...]
##
## Renders each file with Godot's own SVG rasteriser at SCALE and prints one
## line: BOUNDS [[x, y, w, h], ...] in rendered pixels (w = 0 when empty).
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scale := float(args[0])
	var rects := []
	for path in args.slice(1):
		var img := Image.new()
		var err := img.load_svg_from_string(FileAccess.get_file_as_string(path), scale)
		if err != OK:
			push_error("svg_bounds: cannot render %s" % path)
			rects.append([0, 0, 0, 0])
			continue
		var r := img.get_used_rect()
		rects.append([r.position.x, r.position.y, r.size.x, r.size.y])
	print("BOUNDS ", JSON.stringify(rects))
	quit()
