## Base for one full-screen step of the boot sequence.
## Emits [signal finished] exactly once when the step is over.
class_name BootScreen
extends Control

signal finished

## Set by [BootSequence] before the screen enters the tree.
var config: BootConfig

## Silence floor for audio fades, in dB.
const SILENT_DB := -60.0

var _done: bool = false
var _tween: Tween
var _shown_at_msec: int = 0
var _audio: AudioStreamPlayer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_shown_at_msec = Time.get_ticks_msec()
	_build()
	_ignore_mouse_below(self)


## Stops sound when the screen leaves, so no playback outlives it (a sound
## still playing at quit leaks its stream).
func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null


## Plays a one-shot sound effect on its own player, next to any music.
## Returns how long it lasts in seconds (0 when [param stream] is null).
func _play_sfx(stream: AudioStream, volume_db: float) -> float:
	if stream == null:
		return 0.0
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.bus = GameSettings.SFX_BUS
	sfx.volume_db = volume_db
	add_child(sfx)
	sfx.play()
	return stream.get_length()


## Lets taps fall through every child to this screen's [method _gui_input].
## A ColorRect background would otherwise swallow them.
func _ignore_mouse_below(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_below(child)


## Builds the screen's nodes. Subclasses override.
func _build() -> void:
	pass


## Fades in, holds for [param hold_seconds], fades out, then finishes.
func _play_timed(hold_seconds: float) -> void:
	modulate.a = 0.0
	_tween = _eased_tween()
	_tween.tween_property(self, "modulate:a", 1.0, config.fade_seconds)
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(self, "modulate:a", 0.0, config.fade_seconds)
	_fade_audio_out(_tween, config.fade_seconds)
	_tween.tween_callback(_finish)


## Starts [param stream] on this screen; [param loop] makes a WAV, MP3 or
## Ogg repeat even when its import did not ask for it.
## Does nothing when [param stream] is null.
func _play_audio(stream: AudioStream, volume_db: float, loop: bool = false) -> void:
	if stream == null:
		return
	if loop and stream is AudioStreamWAV and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		var looped := stream.duplicate() as AudioStreamWAV
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_begin = 0
		looped.loop_end = roundi(looped.get_length() * looped.mix_rate)
		stream = looped
	elif loop and (stream is AudioStreamMP3 or stream is AudioStreamOggVorbis) and not stream.loop:
		var looped_compressed: AudioStream = stream.duplicate()
		looped_compressed.loop = true
		stream = looped_compressed
	_audio = AudioStreamPlayer.new()
	_audio.stream = stream
	_audio.bus = GameSettings.MUSIC_BUS
	_audio.volume_db = volume_db
	add_child(_audio)
	_audio.play()


## Adds an audio fade-out running alongside the last step of [param tween].
func _fade_audio_out(tween: Tween, seconds: float) -> void:
	if _audio:
		tween.parallel().tween_property(_audio, "volume_db", SILENT_DB, seconds)


## A tween with sine ease-in-out, used for every fade so transitions feel soft.
func _eased_tween() -> Tween:
	return create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Cuts the hold short: fades out from where it is, then finishes.
func _skip() -> void:
	if _done:
		return
	if _tween:
		_tween.kill()
	_tween = _eased_tween()
	_tween.tween_property(self, "modulate:a", 0.0, config.fade_seconds * 0.5)
	_fade_audio_out(_tween, config.fade_seconds * 0.5)
	_tween.tween_callback(_finish)


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


## True for a finger tap or a mouse click (touch is emulated as mouse too,
## so only the press of either counts).
func _is_tap(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return false


func _past_skip_guard() -> bool:
	return Time.get_ticks_msec() - _shown_at_msec >= int(config.skip_guard_seconds * 1000.0)


## A label with the game's bold outlined look.
static func make_label(text: String, font_size: int, color: Color, outline: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var settings := LabelSettings.new()
	settings.font_size = font_size
	settings.font_color = color
	if outline > 0:
		settings.outline_size = outline
		settings.outline_color = JJPalette.INK
	label.label_settings = settings
	return label
