## Which sounds the buttons make. Values live in
## res://assets/data/ui_sound_config.tres so they can be swapped and tuned
## without touching code. Sources: the "Jetang Jetong – Musik & SFX"
## artifact (27 "wuuung-weng", 02 "pok!" = "Klik tombol (variasi)"). Every
## click uses that one sound at a fixed pitch, so all buttons sound alike.
class_name UiSoundConfig
extends Resource

## Big choices ("Lanjut", "Ayo main!", "Mulai", "Buat room").
@export var select_sound: AudioStream
@export var select_volume_db: float = -4.0
## Every other button; one is picked at random per tap.
@export var click_sounds: Array[AudioStream] = []
@export var click_volume_db: float = -2.0
## Each click is played at a random pitch in [1 - jitter, 1 + jitter], so
## a run of taps does not sound like a machine gun.
@export_range(0.0, 0.3) var click_pitch_jitter: float = 0.06
## Sounds that can overlap (quick taps).
@export_range(1, 8) var voices: int = 4
