## One loading-screen variant: a background and its line in each language.
class_name LoadingEntry
extends Resource

@export var background: Texture2D
## Shown when the game's language is Indonesian.
@export var text_id: String = ""
## Shown in English (and any other language); empty falls back to
## [member LoadingConfig.text_default].
@export var text_en: String = ""
