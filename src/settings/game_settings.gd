## The player's settings: volumes, vibration, language, graphics quality
## and the title screen's mute. Saved in user://settings.cfg and applied to
## the audio buses, the translation server and the viewport.
##
## Example:
##   var settings := GameSettings.new(load("res://assets/data/settings_config.tres"))
##   settings.load_from_disk()
##   settings.apply(get_viewport())
##   settings.music_percent = 40
##   settings.save()
class_name GameSettings
extends RefCounted

## Emitted by [method notify_changed] after any setting changes, so other
## controls on screen (the title's sound and language buttons) can follow.
signal changed

enum Quality { AUTO, LOW, MEDIUM, HIGH }

const DEFAULT_PATH := "user://settings.cfg"
const DEFAULT_CONFIG := "res://assets/data/settings_config.tres"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
## Languages the game ships, in the order the picker shows them.
const LANGUAGES: PackedStringArray = ["id", "en"]

var config: SettingsConfig
var path: String

var music_percent: int = 70
var sfx_percent: int = 85
var vibration: bool = true
var graphics: Quality = Quality.AUTO
## "id", "en", or "" to follow the phone's language.
var language: String = ""
## The title screen's speaker button: silences everything.
var muted: bool = false


## [param p_config] null loads the default file; [param p_path] is
## injectable so tests can use a throwaway file.
func _init(p_config: SettingsConfig = null, p_path: String = DEFAULT_PATH) -> void:
	config = p_config if p_config else load(DEFAULT_CONFIG)
	path = p_path
	reset_to_defaults()


## Loaded and applied in one go (what every screen does on open).
static func load_and_apply(viewport: Viewport) -> GameSettings:
	var s := GameSettings.new()
	s.load_from_disk()
	s.apply(viewport)
	return s


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	music_percent = clampi(int(cfg.get_value("audio", "music", music_percent)), 0, 100)
	sfx_percent = clampi(int(cfg.get_value("audio", "sfx", sfx_percent)), 0, 100)
	muted = bool(cfg.get_value("audio", "muted", muted))
	vibration = bool(cfg.get_value("feel", "vibration", vibration))
	graphics = clampi(int(cfg.get_value("display", "graphics", graphics)), 0, Quality.HIGH) as Quality
	var lang := String(cfg.get_value("display", "language", ""))
	language = lang if lang in LANGUAGES else ""


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_percent)
	cfg.set_value("audio", "sfx", sfx_percent)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("feel", "vibration", vibration)
	cfg.set_value("display", "graphics", int(graphics))
	cfg.set_value("display", "language", language)
	var err := cfg.save(path)
	if err != OK:
		push_error("GameSettings: could not save %s (%s)" % [path, error_string(err)])


## Back to the config defaults; the language follows the phone again.
func reset_to_defaults() -> void:
	music_percent = config.default_music_percent
	sfx_percent = config.default_sfx_percent
	vibration = config.default_vibration
	graphics = clampi(config.default_graphics, 0, Quality.HIGH) as Quality
	language = ""
	muted = false


## Applies everything; [param viewport] may be null (no graphics change).
func apply(viewport: Viewport = null) -> void:
	apply_audio()
	apply_language()
	if viewport:
		apply_graphics(viewport)


func apply_audio() -> void:
	AudioServer.set_bus_mute(0, muted)
	_set_bus(MUSIC_BUS, music_percent)
	_set_bus(SFX_BUS, sfx_percent)


func apply_language() -> void:
	TranslationServer.set_locale(language if not language.is_empty() else OS.get_locale())


func apply_graphics(viewport: Viewport) -> void:
	var i := int(graphics)
	if i < config.graphics_3d_scale.size():
		viewport.scaling_3d_scale = config.graphics_3d_scale[i]
	if i < config.graphics_msaa.size():
		viewport.msaa_3d = config.graphics_msaa[i] as Viewport.MSAA


## The language now shown: the saved choice, else the phone's when the game
## has it, else Indonesian.
func current_language() -> String:
	if not language.is_empty():
		return language
	var phone := TranslationServer.get_locale().get_slice("_", 0)
	return phone if phone in LANGUAGES else LANGUAGES[0]


## A short buzz, when vibration is on and the device has a motor.
func vibrate() -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(config.vibrate_ms)


## Saves, applies the audio and language, and tells listeners.
func notify_changed() -> void:
	save()
	apply_audio()
	apply_language()
	changed.emit()


func _set_bus(bus_name: StringName, percent: int) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_volume_linear(bus, float(percent) / 100.0)
	AudioServer.set_bus_mute(bus, percent == 0)
