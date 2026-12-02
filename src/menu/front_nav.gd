## Scene paths of the front screens and the jumps between them.
##
## Example:
##   FrontNav.go_to(get_tree(), FrontNav.MENU_SCENE)
##   FrontNav.open_auth(get_tree(), AuthFlow.Step.WELCOME, FrontNav.MENU_SCENE)
class_name FrontNav
extends RefCounted

const ONBOARDING_SCENE := "res://src/onboarding/onboarding_screen.tscn"
const MENU_SCENE := "res://src/menu/menu_screen.tscn"
const AUTH_SCENE := "res://src/auth/auth_screen.tscn"
const BOOT_SCENE := "res://src/boot/boot_sequence.tscn"


## Back to the title screen (no studio logo), e.g. after signing out:
## the next tap there asks to sign in again.
static func open_title(tree: SceneTree) -> void:
	var node := (load(BOOT_SCENE) as PackedScene).instantiate() as BootSequence
	node.start_at_title = true
	_swap_to(tree, node)


## Replaces the current scene with the one at [param path] (deferred, so
## it is safe from a signal handler).
static func go_to(tree: SceneTree, path: String) -> void:
	tree.change_scene_to_file.call_deferred(path)


## Opens the account screens at [param step] (sign in, manage account).
## Back from their first screen returns to [param return_scene] instead
## of leaving the app.
static func open_auth(tree: SceneTree, step: AuthFlow.Step, return_scene: String) -> void:
	var scene := load(AUTH_SCENE) as PackedScene
	var node := scene.instantiate() as AuthScreen
	node.start_step = step
	node.return_scene_path = return_scene
	_swap_to(tree, node)


static func _swap_to(tree: SceneTree, node: Node) -> void:
	var old := tree.current_scene
	tree.root.add_child(node)
	tree.current_scene = node
	if old:
		old.queue_free()
