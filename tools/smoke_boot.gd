## Smoke test: boots the main scene, lets it run, then quits the way the app
## does (AppQuit), so exit-time errors are real ones.
##
## Usage: godot --headless --path . -s res://tools/smoke_boot.gd [-- <seconds>]
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := args[0].to_float() if args.size() > 0 else 3.0
	var main: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	root.add_child.call_deferred(main.instantiate())
	await create_timer(seconds).timeout
	print("smoke: ran %.1f s" % seconds)
	AppQuit.quit_gracefully(self)
