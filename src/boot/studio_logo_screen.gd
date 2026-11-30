## Second screen: the studio name, faded in and out on black.
## The name is a placeholder text logo until the studio has artwork.
class_name StudioLogoScreen
extends BootScreen

const FONT_SIZE := 72


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = JJPalette.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var name_label := make_label(config.studio_name, FONT_SIZE, JJPalette.WHITE)
	name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(name_label)

	_play_audio(config.studio_sound, config.studio_sound_volume_db)
	_play_timed(config.studio_hold_seconds)


func _gui_input(event: InputEvent) -> void:
	if config.allow_skip and _is_tap(event) and _past_skip_guard():
		accept_event()
		_skip()
