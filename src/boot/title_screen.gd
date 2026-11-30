## Third screen: the Jetang Jetong logo over temple silhouettes, with a
## blinking "Klik untuk memulai". A tap finishes it.
class_name TitleScreen
extends BootScreen

const LOGO_PATH := "res://assets/images/logo/jetang_jetong_logo_clear.png"
const PROMPT_FONT_SIZE := 44
const PROMPT_OUTLINE := 12
## How long the music takes to fade out after the tap.
const MUSIC_OUT_SECONDS := 0.5

var _leaving: bool = false
var _prompt: Label
var _logo: TextureRect
var _blink: Tween


func _build() -> void:
	var sky := ColorRect.new()
	sky.color = JJPalette.NAVY
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sky)

	add_child(TempleSkyline.new())

	var logo := TextureRect.new()
	logo.texture = load(LOGO_PATH)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.anchor_left = 0.18
	logo.anchor_right = 0.82
	logo.anchor_top = 0.04
	logo.anchor_bottom = 0.76
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.resized.connect(func() -> void: logo.pivot_offset = logo.size * 0.5)
	add_child(logo)
	_logo = logo

	_prompt = make_label(config.title_prompt, PROMPT_FONT_SIZE, JJPalette.WHITE, PROMPT_OUTLINE)
	_prompt.anchor_left = 0.0
	_prompt.anchor_right = 1.0
	_prompt.anchor_top = 0.76
	_prompt.anchor_bottom = 0.88
	add_child(_prompt)

	# Fade the scene in, settle the logo from slightly larger, then let the
	# prompt appear and start blinking.
	_play_audio(config.title_music, config.title_music_volume_db, true)

	modulate.a = 0.0
	_prompt.modulate.a = 0.0
	logo.pivot_offset = logo.size * 0.5
	logo.scale = Vector2(1.06, 1.06)
	var intro := _eased_tween()
	intro.tween_property(self, "modulate:a", 1.0, config.fade_seconds)
	intro.parallel().tween_property(logo, "scale", Vector2.ONE, config.fade_seconds * 1.4)
	intro.tween_property(_prompt, "modulate:a", 1.0, config.fade_seconds * 0.6)
	intro.tween_callback(_start_blink)


func _start_blink() -> void:
	var half := config.title_prompt_blink_seconds * 0.5
	_blink = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blink.tween_property(_prompt, "modulate:a", 0.25, half)
	_blink.tween_property(_prompt, "modulate:a", 1.0, half)


func _gui_input(event: InputEvent) -> void:
	if _is_tap(event) and _past_skip_guard() and not _leaving:
		_leaving = true
		accept_event()
		if _blink:
			_blink.kill()
		_prompt.modulate.a = 1.0
		# The "kaget" sound plays, the logo jolts, the prompt pops and the
		# music fades; hand over once the sound has finished.
		var sfx_seconds := _play_sfx(config.title_start_sound, config.title_start_sound_volume_db)
		var jolt := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		jolt.tween_property(_logo, "scale", Vector2(1.14, 1.14), 0.07)
		jolt.tween_property(_logo, "scale", Vector2.ONE, 0.35)
		var shake := create_tween()
		for angle in [-0.05, 0.05, -0.03, 0.0]:
			shake.tween_property(_logo, "rotation", angle, 0.05)
		var pop := create_tween()
		pop.tween_property(_prompt, "scale", Vector2(1.08, 1.08), 0.08)
		pop.tween_property(_prompt, "scale", Vector2.ONE, 0.08)
		pop.tween_interval(maxf(MUSIC_OUT_SECONDS, sfx_seconds) - 0.16)
		if _audio:
			var out := create_tween()
			out.tween_property(_audio, "volume_db", SILENT_DB, MUSIC_OUT_SECONDS)
		pop.tween_callback(_finish)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _prompt:
		_prompt.pivot_offset = _prompt.size * 0.5
