## Runs the boot screens in order: (disclaimer), studio logo, title.
## The main scene. After the title is tapped it shows a random "Now Loading"
## screen, which opens [member BootConfig.next_scene_path]; while that is
## empty it comes back to the title instead.
##
## Dev shortcut: start at a later screen with
##   godot --path . -- --boot-start=title      (or studio, or loading)
##   godot --path . -- --boot-start=loading --loading-index=2   (one scene)
class_name BootSequence
extends Control

const DEFAULT_CONFIG := "res://assets/data/boot_config.tres"
const DEFAULT_LOADING_CONFIG := "res://assets/data/loading_config.tres"

## Injected config; the default file is loaded when none is set.
@export var config: BootConfig
## Injected loading-screen config; the default file is loaded when none is set.
@export var loading_config: LoadingConfig
## Skip the studio logo and open on the title (set by [method FrontNav.open_title]).
@export var start_at_title: bool = false

var _flow: BootFlow
var _screen: BootScreen
var _settings: GameSettings
var _loading_index: int = -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().auto_accept_quit = false
	# Volumes, language and graphics before the first sound plays.
	_settings = GameSettings.load_and_apply(get_viewport())
	if config == null:
		config = load(DEFAULT_CONFIG)
	if loading_config == null:
		loading_config = load(DEFAULT_LOADING_CONFIG)
	var skip: Array[BootFlow.Step] = []
	if not config.show_disclaimer:
		skip.append(BootFlow.Step.DISCLAIMER)
	_flow = BootFlow.new(skip)
	if start_at_title:
		_flow.start_at(BootFlow.Step.TITLE)
	var straight_to_loading := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--boot-start=loading":
			straight_to_loading = true
		elif arg.begins_with("--boot-start="):
			_flow.start_at(BootFlow.step_from_name(arg.get_slice("=", 1)))
		elif arg.begins_with("--loading-index="):
			_loading_index = int(arg.get_slice("=", 1))
	if straight_to_loading:
		_on_done()
		return
	_show(_flow.current())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		AppQuit.quit_gracefully(get_tree())


func _show(step: BootFlow.Step) -> void:
	if step == BootFlow.Step.DONE:
		_on_done()
		return
	if _screen:
		_screen.queue_free()
	match step:
		BootFlow.Step.DISCLAIMER:
			_screen = DisclaimerScreen.new()
		BootFlow.Step.STUDIO_LOGO:
			_screen = StudioLogoScreen.new()
		BootFlow.Step.TITLE:
			var title := TitleScreen.new()
			title.settings = _settings
			_screen = title
	_screen.config = config
	_screen.finished.connect(_on_screen_finished, CONNECT_ONE_SHOT)
	add_child(_screen)


func _on_screen_finished() -> void:
	var next := _flow.advance()
	if next != BootFlow.Step.DONE:
		# The old screen has faded to black; hold black briefly before the next.
		if _screen:
			_screen.queue_free()
			_screen = null
		await get_tree().create_timer(config.gap_seconds).timeout
	_show(next)


func _on_done() -> void:
	if _screen:
		_screen.queue_free()
		_screen = null
	var loading := LoadingScreen.new()
	loading.config = loading_config
	loading.force_index = _loading_index
	loading.target_scene_path = config.next_scene_path
	loading.finished.connect(_on_loading_finished.bind(loading), CONNECT_ONE_SHOT)
	add_child(loading)


## Only reached while no next scene is configured: go back to the title.
func _on_loading_finished(loading: LoadingScreen) -> void:
	print("BootSequence: no next scene configured yet; back to the title")
	loading.queue_free()
	await get_tree().create_timer(config.gap_seconds).timeout
	_flow.start_at(BootFlow.Step.TITLE)
	_show(_flow.current())
