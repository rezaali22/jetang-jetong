## Plays a folder of PNG frames (frame_0000.png, frame_0001.png, ...) one per
## frame, full screen, so Godot's Movie Maker can write them out as an Ogg
## Theora video the game can play ([VideoStreamTheora]). The frames come from
## capture_get_ready.mjs.
##
## Run it from a throwaway project, so the video quality can be set (Movie
## Maker reads it from project.godot before any script runs) and the game's
## autoloads stay out of it:
##
##   mkdir /tmp/ogv && cat > /tmp/ogv/project.godot <<'EOF'
##   config_version=5
##   [display]
##   window/size/viewport_width=1280
##   window/size/viewport_height=720
##   [editor]
##   movie_writer/video_quality=0.5
##   movie_writer/ogv/keyframe_interval=120
##   EOF
##   godot --path /tmp/ogv --windowed --resolution 1280x720 --fixed-fps 30 \
##     --write-movie "$PWD/assets/video/get_ready_1.ogv" \
##     --script "$PWD/tools/asset-pipeline/frames_to_ogv.gd" -- --frames=/path/to/frames
##
## Quality 0.5 keeps the letters sharp at ~1.7-2.9 MB per 3.6 s; 0.3 halves
## that but blurs. Use the same --fixed-fps the frames were captured at.
## Not --headless: Movie Maker records what is drawn.
extends SceneTree

var _files: PackedStringArray = []
var _dir := ""
var _index := 0
var _started := false
var _rect: TextureRect


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			_dir = arg.get_slice("=", 1)
	if _dir.is_empty():
		push_error("frames_to_ogv: pass -- --frames=<folder>")
		quit(1)
		return
	for f in DirAccess.get_files_at(_dir):
		if f.begins_with("frame_") and f.ends_with(".png"):
			_files.append(f)
	_files.sort()
	if _files.is_empty():
		push_error("frames_to_ogv: no frame_*.png in " + _dir)
		quit(1)
		return
	_rect = TextureRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	# The root is still setting up here; add once it is done.
	root.add_child.call_deferred(_rect)
	_show(0)


func _process(_delta: float) -> bool:
	# The first frame drawn (and recorded) is frame 0, shown in _initialize.
	if not _started:
		_started = true
		return false
	_index += 1
	if _index >= _files.size():
		print("frames_to_ogv: %d frames" % _files.size())
		return true
	_show(_index)
	return false


func _show(i: int) -> void:
	var img := Image.load_from_file(_dir.path_join(_files[i]))
	_rect.texture = ImageTexture.create_from_image(img)
