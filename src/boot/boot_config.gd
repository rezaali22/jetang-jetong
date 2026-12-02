## Text and timing for the boot sequence (disclaimer, studio logo, title).
## Values live in res://assets/data/boot_config.tres so they can be tuned
## without touching code.
class_name BootConfig
extends Resource

@export_group("Disclaimer")
## Off: the sequence starts at the studio logo.
@export var show_disclaimer: bool = false
@export_multiline var disclaimer_text_id: String = ""
@export_multiline var disclaimer_text_en: String = ""
## Seconds the disclaimer stays fully visible.
@export var disclaimer_hold_seconds: float = 4.0

@export_group("Studio logo")
## Read out by screen readers; also drawn as text when [member studio_logo] is empty.
@export var studio_name: String = "RAH Creatives"
## The RAH mark (orange tile, white letters), drawn at its own pixel size.
@export var studio_logo: Texture2D
## Size the mark is laid out at, in pixels (the SVG is imported larger for sharpness).
@export var studio_logo_size: Vector2 = Vector2(400, 300)
## Spaced-out word under the orange line, below the mark.
@export var studio_tagline: String = "CREATIVES"
@export var studio_background: Color = Color("f4f1ea")
@export var studio_tagline_color: Color = Color("3c1361")
@export var studio_line_color: Color = Color("f06f0e")
## Full width the orange line draws out to, in pixels.
@export var studio_line_width: float = 240.0
## Shortest time the logo stays up before fading out. It stays longer when
## [member studio_sound] is longer, leaving its last 0.7 s for the fade.
@export var studio_hold_seconds: float = 2.4
## Played once as the studio logo appears.
@export var studio_sound: AudioStream
@export var studio_sound_volume_db: float = -2.0

@export_group("Title")
## Text (or translation key) on the start button.
@export var title_prompt: String = "TITLE_PROMPT"
## One full grow-and-settle cycle of the start button, in seconds.
@export var title_prompt_blink_seconds: float = 1.2
## Bottom right of the title, under the version.
@export var copyright_text: String = "© 2026 RAH Creatives"
## Loops while the title is up; fades out when the player taps.
@export var title_music: AudioStream
@export var title_music_volume_db: float = -4.0
## Played when the player taps the title; the loading screen waits for it.
@export var title_start_sound: AudioStream
@export var title_start_sound_volume_db: float = 0.0
## On: a player with no Google session gets the "Masuk dulu, yuk!" card
## when they tap the title, and cannot start until they sign in.
@export var require_sign_in: bool = true
## Scene opened when the player taps the title. Empty: stay on the title.
@export_file("*.tscn") var next_scene_path: String = ""

@export_group("Shared")
## Length of each fade in and fade out (eased in and out).
@export var fade_seconds: float = 0.9
## Black pause between one screen fading out and the next fading in.
@export var gap_seconds: float = 0.4
## A tap skips the disclaimer and the studio logo.
@export var allow_skip: bool = true
## Taps in the first moments of a screen are ignored, so a tap meant for the
## previous screen does not skip this one too.
@export var skip_guard_seconds: float = 0.4
