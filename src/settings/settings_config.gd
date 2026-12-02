## Defaults for the Settings panel. Values live in
## res://assets/data/settings_config.tres so they can be tuned without
## touching code. Player-facing text is in res://assets/data/menu_strings.csv.
class_name SettingsConfig
extends Resource

@export_group("Defaults")
## Music volume on first launch and after "Kembalikan ke default", 0 to 100.
@export_range(0, 100) var default_music_percent: int = 70
## Sound-effect volume on first launch and after a reset, 0 to 100.
@export_range(0, 100) var default_sfx_percent: int = 85
@export var default_vibration: bool = true
## Index into the quality list: 0 Otomatis, 1 Rendah, 2 Sedang, 3 Tinggi.
@export_range(0, 3) var default_graphics: int = 0

@export_group("Graphics presets")
## 3D render scale per quality (Otomatis, Rendah, Sedang, Tinggi). 2D is
## always drawn at full size.
@export var graphics_3d_scale: PackedFloat32Array = PackedFloat32Array([0.85, 0.6, 0.85, 1.0])
## 3D MSAA per quality, as [enum Viewport.MSAA] values.
@export var graphics_msaa: PackedInt32Array = PackedInt32Array([1, 0, 1, 2])

@export_group("Feel")
## Length of the buzz on taps that matter, in milliseconds.
@export var vibrate_ms: int = 30

# Kirim masukan, Kebijakan Privasi, Syarat Layanan and Donasi are read from
# the database (SupportContent, table app_pages), not set here.
