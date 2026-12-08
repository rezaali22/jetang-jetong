## "GET READY!" just before a round, from the clickable prototype's three
## Get Ready screens (a spaceship window, a neon club stage, comic speed
## lines with the cast's silhouettes). Each screen is a pre-rendered video
## ([member MinigameIntroConfig.get_ready_videos], made by
## tools/asset-pipeline/capture_get_ready.mjs) played with the Get Ready
## jingle; after [member MinigameIntroConfig.get_ready_seconds] it emits
## [signal finished] and the round starts. Taps do nothing (it always
## plays to the end, so nobody skips into a round by accident); Back leaves.
##
## Example:
##   var ready := GetReadyView.new(cfg, cfg.pick_get_ready(rng))
##   ready.finished.connect(start_round)
##   ready.back.connect(close_ready)
##   add_child(ready)
class_name GetReadyView
extends Control

## Time is up: start the round.
signal finished
## The Back key: back to the picker.
signal back

## Around the 16:9 video on wider or taller screens.
const EDGE := Color("120826")

var config: MinigameIntroConfig
## Stays until Back, with no time limit (dev screenshots).
var hold := false:
	set(value):
		hold = value
		if hold and _timer:
			_timer.stop()

var _video: VideoStreamPlayer
var _sound: AudioStreamPlayer
var _timer: Timer
var _done := false


## [param stream] is the video to play (null shows only the edge colour).
func _init(p_config: MinigameIntroConfig, stream: VideoStream) -> void:
	config = p_config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	accessibility_name = tr("UI_GET_READY")
	var fill := ColorRect.new()
	fill.color = EDGE
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	var stage := PlayUi.make_stage(self)
	_video = VideoStreamPlayer.new()
	_video.stream = stream
	_video.size = Vector2(1280, 720)
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The video's own (silent) track stays off; the jingle plays on the SFX bus.
	_video.volume_db = -80.0
	stage.add_child(_video)
	_sound = AudioStreamPlayer.new()
	_sound.bus = GameSettings.SFX_BUS
	add_child(_sound)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_finish)
	add_child(_timer)


func _ready() -> void:
	if _video.stream:
		_video.play()
	if config.get_ready_sound:
		_sound.stream = config.get_ready_sound
		_sound.volume_db = config.get_ready_volume_db
		_sound.play()
	if not hold:
		_timer.start(config.get_ready_seconds)
	if get_viewport().gui_get_focus_owner() != null:
		grab_focus()


## The Back key: back to the picker. Returns true (the press is used up).
func handle_back() -> bool:
	if not _done:
		_done = true
		_timer.stop()
		_sound.stop()
		_video.stop()
		back.emit()
	return true


func _gui_input(event: InputEvent) -> void:
	# Swallow taps so they do not reach the picker underneath.
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		accept_event()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
