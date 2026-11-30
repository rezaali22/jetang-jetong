## Backgrounds, text and timing for the loading screen.
## Values live in res://assets/data/loading_config.tres.
class_name LoadingConfig
extends Resource

## One is picked at random each time, never the same one twice in a row.
@export var entries: Array[LoadingEntry] = []
## Shown for every other phone language.
@export var text_default: String = "Loading..."
## Language codes that count as Indonesian. Older Android reports "in".
@export var indonesian_languages: PackedStringArray = ["id", "in"]
## The screen stays at least this long, even when loading is faster.
@export var min_seconds: float = 5.0
@export var fade_seconds: float = 0.4
@export var font_size: int = 84


## The line for [param entry] in [param language] (e.g. "id", "en").
func text_for(entry: LoadingEntry, language: String) -> String:
	if language in indonesian_languages and not entry.text_id.is_empty():
		return entry.text_id
	return text_default
