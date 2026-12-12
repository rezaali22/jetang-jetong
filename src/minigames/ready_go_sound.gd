## Plays the referee's "READY" and "GO!" ([ReadyGoConfig]). The minigame
## shows the words its own way and calls [method play_ready] /
## [method play_go] as each comes up.
##
## Example:
##   _ready_go = ReadyGoSound.new(config.ready_go)
##   add_child(_ready_go)
##   _ready_go.play_ready()   # "READY" is up
##   _ready_go.play_go()      # "GO!" is up
class_name ReadyGoSound
extends Node

var config: ReadyGoConfig

var _ready_player: AudioStreamPlayer
var _go_player: AudioStreamPlayer


## [param p_config] null uses [constant ReadyGoConfig.DEFAULT_PATH].
func _init(p_config: ReadyGoConfig = null) -> void:
	config = p_config if p_config else load(ReadyGoConfig.DEFAULT_PATH)
	_ready_player = _player(config.ready_sound)
	_go_player = _player(config.go_sound)


## "READY" just came up.
func play_ready() -> void:
	_go_player.stop()
	if is_inside_tree():
		_ready_player.play()


## "GO!" just came up.
func play_go() -> void:
	_ready_player.stop()
	if is_inside_tree():
		_go_player.play()


## Holds or lets go of the words with the minigame's pause.
func set_paused(on: bool) -> void:
	_ready_player.stream_paused = on
	_go_player.stream_paused = on


## Cuts both words off (leaving the round).
func stop() -> void:
	_ready_player.stop()
	_go_player.stop()


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = GameSettings.SFX_BUS
	p.volume_db = config.volume_db
	add_child(p)
	return p
