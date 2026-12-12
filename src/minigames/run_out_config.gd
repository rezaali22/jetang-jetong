## The "RUN OUT!" moment every minigame shows when its round is over:
## the sound and how long the banner stays before the results.
## Values live in res://assets/data/run_out.tres; each minigame's config
## points at it ([member CekihConfig.run_out] and the like).
##
## Example:
##   var banner := RunOutBanner.new(load(RunOutConfig.DEFAULT_PATH))
class_name RunOutConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/run_out.tres"

## Played once as the banner comes up.
@export var sound: AudioStream
@export var volume_db: float = 0.0
## Seconds from the banner coming up to the results.
@export_range(0.5, 6.0) var hold_seconds: float = 2.4
## Strength of the dark veil over the game under the banner (0 = none).
@export_range(0.0, 1.0) var veil_alpha: float = 0.5
