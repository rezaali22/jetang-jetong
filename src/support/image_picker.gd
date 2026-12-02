## Picks one picture for Kirim Masukan's "Lampirkan tangkapan layar" and
## returns it as a JPEG no larger than [param max_side] pixels a side.
## On Android: the phone's photo picker (JJImagePicker plugin, no storage
## permission). Elsewhere: the system's file dialog, where there is one.
##
## Example:
##   if ImagePicker.available():
##       var r: Dictionary = await ImagePicker.new().pick(1280)
##       if r.ok: upload(r.jpeg)          # else r.code: "cancelled" or "failed"
class_name ImagePicker
extends RefCounted

const SINGLETON := "JJImagePicker"
const JPEG_QUALITY := 0.8

signal _done(result: Dictionary)


## True when this build can pick a picture.
static func available() -> bool:
	return Engine.has_singleton(SINGLETON) or DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


## {ok: true, jpeg: PackedByteArray} or {ok: false, code, detail}.
func pick(max_side: int = 1280) -> Dictionary:
	if Engine.has_singleton(SINGLETON):
		return await _pick_android(max_side)
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return await _pick_desktop(max_side)
	return {"ok": false, "code": "failed", "detail": "no picker"}


func _pick_android(max_side: int) -> Dictionary:
	var plugin := Engine.get_singleton(SINGLETON)
	var on_pick := func(b64: String) -> void:
		var bytes := Marshalls.base64_to_raw(b64)
		_done.emit({"ok": not bytes.is_empty(), "jpeg": bytes, "code": "" if not bytes.is_empty() else "failed", "detail": ""})
	var on_cancel := func() -> void: _done.emit({"ok": false, "code": "cancelled", "detail": ""})
	var on_fail := func(detail: String) -> void: _done.emit({"ok": false, "code": "failed", "detail": detail})
	plugin.connect("image_picked", on_pick)
	plugin.connect("image_cancelled", on_cancel)
	plugin.connect("image_failed", on_fail)
	plugin.call("pick", max_side, int(JPEG_QUALITY * 100))
	var result: Dictionary = await _done
	plugin.disconnect("image_picked", on_pick)
	plugin.disconnect("image_cancelled", on_cancel)
	plugin.disconnect("image_failed", on_fail)
	return result


func _pick_desktop(max_side: int) -> Dictionary:
	var on_chosen := func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if not ok or paths.is_empty():
			_done.emit({"ok": false, "code": "cancelled", "detail": ""})
			return
		_done.emit(shrink_file(paths[0], max_side))
	DisplayServer.file_dialog_show("", OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), "", false,
			DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp"]), on_chosen)
	return await _done


## The picture at [param path] as a JPEG, longer side at most
## [param max_side]. {ok, jpeg} or {ok: false, code, detail}.
static func shrink_file(path: String, max_side: int) -> Dictionary:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return {"ok": false, "code": "failed", "detail": "not a picture"}
	return {"ok": true, "jpeg": shrink(image, max_side)}


## [param image] as JPEG bytes, scaled down so its longer side is at most
## [param max_side] (never scaled up).
static func shrink(image: Image, max_side: int) -> PackedByteArray:
	var longest := maxi(image.get_width(), image.get_height())
	if longest > max_side:
		var k := float(max_side) / float(longest)
		image.resize(maxi(1, roundi(image.get_width() * k)), maxi(1, roundi(image.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	if image.get_format() != Image.FORMAT_RGB8:
		image.convert(Image.FORMAT_RGB8)
	return image.save_jpg_to_buffer(JPEG_QUALITY)
