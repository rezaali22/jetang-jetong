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
## Placeholder studio name until the real one is decided.
@export var studio_name: String = "RAH Creatives"
@export var studio_hold_seconds: float = 3.0
## Played once as the studio logo fades in.
@export var studio_sound: AudioStream
@export var studio_sound_volume_db: float = -2.0

@export_group("Title")
@export var title_prompt: String = "Klik untuk memulai"
## One full fade-out-and-in cycle of the prompt, in seconds.
@export var title_prompt_blink_seconds: float = 1.2
## Loops while the title is up; fades out when the player taps.
@export var title_music: AudioStream
@export var title_music_volume_db: float = -4.0
## Played when the player taps the title; the loading screen waits for it.
@export var title_start_sound: AudioStream
@export var title_start_sound_volume_db: float = 0.0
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
