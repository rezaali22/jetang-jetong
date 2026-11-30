## Quits the app without leaking audio: every playing AudioStreamPlayer is
## stopped and the audio server gets two frames and 0.1 s to release the
## playbacks.
## Quitting while a sound plays otherwise leaves "resources still in use at
## exit" errors.
##
## Example:
##   func _notification(what: int) -> void:
##       if what == NOTIFICATION_WM_CLOSE_REQUEST:
##           AppQuit.quit_gracefully(get_tree())
class_name AppQuit
extends RefCounted


static func quit_gracefully(tree: SceneTree, exit_code: int = 0) -> void:
	for node in tree.root.find_children("*", "AudioStreamPlayer", true, false):
		(node as AudioStreamPlayer).stop()
	await tree.process_frame
	await tree.process_frame
	# Headless frames can be far shorter than one audio mix; give the mixer
	# a moment of real time too.
	await tree.create_timer(0.1, true, false, true).timeout
	tree.quit(exit_code)
