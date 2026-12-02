## Backgrounds, text, music and timing for the loading screen.
## Values live in res://assets/data/loading_config.tres.
class_name LoadingConfig
extends Resource

## One is picked at random each time, never the same one twice in a row.
@export var entries: Array[LoadingEntry] = []
## Shown when an entry has no line for the language.
@export var text_default: String = "Loading..."
## Language codes that count as Indonesian. Older Android reports "in".
@export var indonesian_languages: PackedStringArray = ["id", "in"]
## The screen stays at least this long, even when loading is faster.
@export var min_seconds: float = 5.0
@export var fade_seconds: float = 0.4
@export var font_size: int = 76
## Loops while the screen is up, fading in and out with it.
@export var music: AudioStream
@export var music_volume_db: float = -6.0


## The line for [param entry] in [param language] (e.g. "id", "en").
func text_for(entry: LoadingEntry, language: String) -> String:
	if language in indonesian_languages and not entry.text_id.is_empty():
		return entry.text_id
	if not language in indonesian_languages and not entry.text_en.is_empty():
		return entry.text_en
	return text_default
