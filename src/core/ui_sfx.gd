## Button sounds for the whole game, run as the [code]UiSfx[/code]
## autoload. Every [BaseButton] that enters the tree gets a sound, so
## screens need no sound code. It plays as the finger lands
## ([signal BaseButton.button_down], with the press-in animation), not when
## it lifts; inside a [ScrollContainer] it waits for
## [signal BaseButton.pressed], so dragging the list does not click.
##   - a big choice plays the "select" sound (mark it with [method mark]);
##   - an unmarked button inside a click zone (Settings: see
##     [method click_zone]) plays the short "pok" click;
##   - any other unmarked button, or one marked [constant Kind.NONE], stays
##     silent (the lobby and the menus make no click).
## Disabled buttons emit nothing, so they make no sound. Sounds go to the
## SFX bus, so the Settings slider and the title's mute apply.
##
## Example:
##   var go := PlayUi.button("UI_CONTINUE")
##   UiSfxPlayer.mark(go, UiSfxPlayer.Kind.SELECT)
##   UiSfxPlayer.click_zone(settings_panel)   # its plain buttons click
class_name UiSfxPlayer
extends Node

## TURN_RIGHT and TURN_LEFT are never marked on a button: the menu cards
## play them through [method play_in].
enum Kind { CLICK, SELECT, NONE, TURN_RIGHT, TURN_LEFT }

const DEFAULT_CONFIG := "res://assets/data/ui_sound_config.tres"
const META := &"ui_sfx"
## Nodes whose unmarked buttons click.
const CLICK_ZONE := &"ui_sfx_click_zone"

## Injected config; the default file is loaded when none is set.
var config: UiSoundConfig

var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


## Sets which sound [param button] makes.
static func mark(button: BaseButton, kind: Kind) -> void:
	button.set_meta(META, kind)


## Unmarked buttons inside [param node] (at any depth) play the click.
static func click_zone(node: Node) -> void:
	node.add_to_group(CLICK_ZONE)


## The sound [param button] makes: its mark; unmarked, CLICK inside a click
## zone and NONE elsewhere.
static func kind_of(button: BaseButton) -> Kind:
	if button.has_meta(META):
		return button.get_meta(META) as Kind
	var at: Node = button
	while at:
		if at.is_in_group(CLICK_ZONE):
			return Kind.CLICK
		at = at.get_parent()
	return Kind.NONE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if config == null:
		config = load(DEFAULT_CONFIG)
	_rng.randomize()
	for i in maxi(1, config.voices):
		var p := AudioStreamPlayer.new()
		p.bus = GameSettings.SFX_BUS
		add_child(p)
		_voices.append(p)
	get_tree().node_added.connect(_on_node_added)


## Plays [param kind] on the [code]UiSfx[/code] autoload under
## [param tree]'s root; silent when the autoload is missing (tests).
static func play_in(tree: SceneTree, kind: Kind) -> void:
	if tree == null:
		return
	var sfx := tree.root.get_node_or_null(^"UiSfx") as UiSfxPlayer
	if sfx:
		sfx.play(kind)


## Plays the sound of [param kind] now.
func play(kind: Kind) -> void:
	var stream: AudioStream
	var volume := 0.0
	var pitch := 1.0
	match kind:
		Kind.SELECT:
			stream = config.select_sound
			volume = config.select_volume_db
		Kind.TURN_RIGHT:
			stream = config.turn_right_sound
			volume = config.turn_volume_db
		Kind.TURN_LEFT:
			stream = config.turn_left_sound
			volume = config.turn_volume_db
		Kind.CLICK:
			if config.click_sounds.is_empty():
				return
			stream = config.click_sounds[_rng.randi_range(0, config.click_sounds.size() - 1)]
			volume = config.click_volume_db
			pitch = 1.0 + _rng.randf_range(-config.click_pitch_jitter, config.click_pitch_jitter)
		_:
			return
	if stream == null:
		return
	var p := _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = stream
	p.volume_db = volume
	p.pitch_scale = pitch
	p.play()


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_on_pressed):
		node.button_down.connect(_on_button_down.bind(node))
		node.pressed.connect(_on_pressed.bind(node))


func _on_button_down(button: BaseButton) -> void:
	if not _in_scroll(button):
		play(kind_of(button))


func _on_pressed(button: BaseButton) -> void:
	if _in_scroll(button):
		play(kind_of(button))


## Whether [param node] sits in a list the finger can drag.
static func _in_scroll(node: Node) -> bool:
	var at := node.get_parent()
	while at:
		if at is ScrollContainer:
			return true
		at = at.get_parent()
	return false


func _exit_tree() -> void:
	for p in _voices:
		p.stop()
		p.stream = null
