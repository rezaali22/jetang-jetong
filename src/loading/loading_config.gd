## Scenes, text, look, music and timing for the loading screen.
## Values live in res://assets/data/loading_config.tres.
class_name LoadingConfig
extends Resource

## One is picked at random each time, never the same one twice in a row.
@export var entries: Array[LoadingEntry] = []
## Shown when an entry has no line for the language.
@export var text_default: String = "Loading..."
## Language codes that count as Indonesian. Older Android reports "in".
@export var indonesian_languages: PackedStringArray = PackedStringArray(["id", "in"])
## The screen stays at least this long, even when loading is faster.
@export var min_seconds: float = 5.0
@export var fade_seconds: float = 0.4

@export_group("Text")
@export var font_size: int = 54
## Outline and drop-shadow ink.
@export var text_ink: Color = Color("3c1361")
@export var text_outline: int = 9
@export var text_shadow_drop: float = 5.0
## Gap between the text's bottom and the screen's bottom, in design px.
@export var text_bottom: float = 50.0

@export_group("Progress bar")
@export var bar_segments: int = 15
@export var bar_size: Vector2 = Vector2(260, 16)
## Gap between the bar's bottom and the screen's bottom, in design px.
@export var bar_bottom: float = 22.0
@export var bar_border: int = 3
@export var bar_padding: float = 3.0
@export var bar_gap: float = 3.0
@export var bar_back: Color = Color("3c1361")
@export var bar_rim: Color = Color("ffffff")
@export var bar_fill: Color = Color("f06f0e")

@export_group("Motion")
## Camera sway at depth 1, in design px (x, y). Zero keeps the scene still.
@export var camera_drift: Vector2 = Vector2.ZERO
## Seconds per sway cycle (x, y).
@export var camera_drift_seconds: Vector2 = Vector2(9, 6.5)
## Extra scale at depth 1 once the camera has pushed in. Zero = no push-in.
@export var camera_push_in: float = 0.0
## Which of the prototype's group motions play in every scene ([LoadingMotion]
## kinds: spin, spinr, bob, swing, fly, flame, rise, rock, wave); entries add
## their own ([member LoadingEntry.extra_motions]). The rest hold still.
@export var motions: PackedStringArray = PackedStringArray(["flame"])
## Bokeh drifts up as it pulses; off = it only pulses.
@export var bokeh_float: bool = false

@export_group("Birds")
## How the flocks look and fly; how many and where is per entry.
@export var bird_color: Color = Color("3c1361")
## Wingspan of the lead bird, design px.
@export var bird_wingspan: float = 52.0
## Stroke width, design px (4 = one pixel after the pixel filter; thicker
## keeps the wings unbroken).
@export var bird_stroke: float = 7.0
## Design px per second.
@export var bird_speed: float = 300.0
@export var bird_flap_seconds: float = 0.5
## Seconds from the screen opening until the first bird enters.
@export var bird_first_seconds: float = 0.3
## Seconds between one pass leaving and the next entering.
@export var bird_gap_seconds: float = 2.0

@export_group("Pixel look")
## Design px per scene pixel (the prototype's filter samples every 4 px).
@export var pixel_size: int = 4
## Colour steps per channel.
@export var color_levels: float = 8.0
## Ordered dither across the colour steps: 0 = hard steps exactly as the
## prototype (glows over the dark sky band into rings), 1 = a full step.
@export_range(0.0, 1.0) var color_dither: float = 0.3
@export var crt_line_alpha: float = 0.2
@export var crt_vignette_alpha: float = 0.55

@export_group("Music")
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


## How many of [param segments] bar segments are lit at [param progress] 0..1.
static func lit_segments(progress: float, segments: int) -> int:
	return clampi(ceili(clampf(progress, 0.0, 1.0) * segments - 0.0001), 0, segments)
