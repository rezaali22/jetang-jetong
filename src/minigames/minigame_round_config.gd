## Numbers for the stand-in round that runs until each minigame is built:
## a countdown, then tap as fast as you can, racing the bot in Lawan Bot.
## Values live in res://assets/data/minigame_round.tres.
##
## Example:
##   var rc: MinigameRoundConfig = load(MinigameRoundConfig.DEFAULT_PATH)
##   var round := TapRound.new(rc, rc.bot_rate(bots, "jago"))
class_name MinigameRoundConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/minigame_round.tres"

## What the countdown shows: numbers (3, 2, 1) or one "READY?".
enum CountStyle { NUMBERS, READY }

@export_group("Timing")
## NUMBERS counts down from [member countdown_from]; READY shows "READY?"
## for the whole countdown. Either way "GO!" follows.
@export var count_style: CountStyle = CountStyle.NUMBERS
## The countdown starts here: 3, 2, 1, then "GO!".
@export_range(1, 5) var countdown_from: int = 3
## Seconds each countdown step stays up.
@export_range(0.3, 2.0) var count_step_seconds: float = 0.8
## How long the player taps.
@export_range(3.0, 60.0) var play_seconds: float = 10.0
## How long "GO!" stays over the start of play.
@export_range(0.2, 2.0) var go_seconds: float = 0.6

@export_group("Race")
## Taps that carry a runner to the flag at the end of the lane. Past it the
## runner waits at the flag; the count still goes up.
@export_range(10, 300) var lane_full_taps: int = 70
## Bot taps a second, per difficulty, in [member BotConfig.difficulty_ids]
## order. People manage about 5 to 7.
@export var bot_taps_per_second: PackedFloat32Array = PackedFloat32Array([3.5, 5.0, 6.5])
## Each bot tap comes up to this share sooner or later than even, so the
## bot does not move like a metronome.
@export_range(0.0, 0.9) var bot_tap_jitter: float = 0.35

@export_group("End")
## "RUN OUT!" and its sound when the taps are over, before the result.
@export var run_out: RunOutConfig


## The bot's taps a second for [param difficulty] (an id from [param bots]).
func bot_rate(bots: BotConfig, difficulty: String) -> float:
	var i := bots.difficulty_ids.find(difficulty)
	if i < 0 or i >= bot_taps_per_second.size():
		return bot_taps_per_second[0] if not bot_taps_per_second.is_empty() else 4.0
	return bot_taps_per_second[i]
