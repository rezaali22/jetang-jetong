## The "RUN OUT!" banner every minigame shows when its round is over: a
## dark veil over the game, "RUN OUT!" slammed in big, and the run-out
## sound. After [member RunOutConfig.hold_seconds] it hides and says
## [signal done]; the minigame then shows its results (the sound plays on
## to its end under them).
##
## Time moves only through [method advance], so the banner holds still
## while its minigame is paused and keeps step with demo runs.
## Add it over the play screen and under the results.
##
## Example:
##   _run_out = RunOutBanner.new(config.run_out)
##   _run_out.done.connect(_show_results)
##   add_child(_run_out)
##   _run_out.show_banner()      # the round is over
##   _run_out.advance(delta)     # every frame of the minigame
class_name RunOutBanner
extends Control

## The banner was up for [member RunOutConfig.hold_seconds]: time for the results.
signal done

const TEXT_KEY := "UI_RUN_OUT"
const FONT_SIZE := 150
const STROKE := 22
const SHADOW_OFFSET := Vector2(10, 10)
const TILT_DEGREES := -4.0
## The text slams in from this scale.
const SLAM_FROM := 2.2
const SLAM_SECONDS := 0.35
const VEIL_IN_SECONDS := 0.2

var config: RunOutConfig

var _veil: ColorRect
var _label: Label
var _sound: AudioStreamPlayer
## Seconds until [signal done]; -1 while not counting.
var _left := -1.0


## [param p_config] null uses [constant RunOutConfig.DEFAULT_PATH].
func _init(p_config: RunOutConfig = null) -> void:
	config = p_config if p_config else load(RunOutConfig.DEFAULT_PATH)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_veil = ColorRect.new()
	_veil.color = Color(CekihLook.INK, config.veil_alpha)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)

	var stage := PlayUi.make_stage(self)
	_label = CekihLook.label(TEXT_KEY, CekihLook.bungee(), FONT_SIZE, CekihLook.YELLOW, STROKE)
	CekihLook.shadow(_label, CekihLook.PINK, SHADOW_OFFSET, STROKE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.position = Vector2(0, 200)
	_label.size = Vector2(1280, 320)
	_label.pivot_offset = _label.size * 0.5
	_label.rotation_degrees = TILT_DEGREES
	_label.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
	stage.add_child(_label)

	_sound = AudioStreamPlayer.new()
	_sound.stream = config.sound
	_sound.bus = GameSettings.SFX_BUS
	_sound.volume_db = config.volume_db
	add_child(_sound)


## Brings the banner up and plays the sound; [signal done] follows after
## [member RunOutConfig.hold_seconds] of [method advance].
func show_banner() -> void:
	visible = true
	_left = config.hold_seconds
	if not is_inside_tree():
		return
	if _sound.stream:
		_sound.stop()
		_sound.play()
	JJUi.pop(_label, SLAM_FROM, SLAM_SECONDS)
	if not JJUi.reduce_motion():
		_veil.modulate.a = 0.0
		create_tween().tween_property(_veil, "modulate:a", 1.0, VEIL_IN_SECONDS)


## Moves the banner's clock on by [param delta] seconds.
func advance(delta: float) -> void:
	if _left < 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		_left = -1.0
		visible = false
		done.emit()


## True from [method show_banner] until [signal done] or [method stop].
func is_counting() -> bool:
	return _left >= 0.0


## Hides the banner and cuts the sound (a new round, or leaving).
func stop() -> void:
	visible = false
	_left = -1.0
	_sound.stop()


## Holds or lets go of the sound with its minigame's pause.
func set_paused(on: bool) -> void:
	_sound.stream_paused = on
