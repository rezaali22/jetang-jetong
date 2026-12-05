## One loading-screen variant: a 2.5D scene, its line in each language, and
## what moves in it.
class_name LoadingEntry
extends Resource

## A [LoadingScene] .tres. A path, not a reference, so only the scene that is
## picked gets loaded (each holds a dozen or more layer textures).
@export_file("*.tres") var scene_path: String = ""
## Shown when the game's language is Indonesian.
@export var text_id: String = ""
## Shown in English (and any other language); empty falls back to
## [member LoadingConfig.text_default].
@export var text_en: String = ""
## [LoadingMotion] kinds that play in this scene on top of
## [member LoadingConfig.motions] (e.g. "swing" for the playground).
@export var extra_motions: PackedStringArray = PackedStringArray()

@export_group("Birds")
## Birds flying across per pass; 0 = none.
@export var birds: int = 0
## The flock flies just in front of this top-level layer (index in the
## scene's layers), so nearer layers pass in front of it.
@export var birds_after_layer: int = 0
## Height range the flock flies in: x = top, y = bottom (design px).
@export var birds_band: Vector2 = Vector2(90, 200)
