## One stand-in round, as plain logic (no nodes, so it can be unit tested):
## a countdown, then [member MinigameRoundConfig.play_seconds] of tapping.
## With a bot, the bot taps on its own at its difficulty's rate and the
## round ends in a win, a loss or a tie.
##
## The screen calls [method advance] every frame and [method tap] on each
## press, then reads the counts.
##
## Example:
##   var r := TapRound.new(config, 5.0)     # a bot at 5 taps a second
##   r.start()
##   r.advance(delta)                       # every frame
##   if r.tap(): ...                        # counted (only while playing)
##   if r.phase == TapRound.Phase.DONE: print(r.outcome())
class_name TapRound
extends RefCounted

enum Phase { READY, COUNTDOWN, PLAY, DONE }
## Against a bot; NONE when playing alone.
enum Outcome { NONE, WIN, LOSE, TIE }

## A long frame (the app was in the background) counts as this much at most.
const MAX_STEP := 0.1

var config: MinigameRoundConfig
var phase: Phase = Phase.READY
## Seconds of tapping left.
var time_left: float = 0.0
## Seconds of countdown left.
var count_left: float = 0.0
var player_taps: int = 0
var bot_taps: int = 0
## True when there is a bot to race.
var has_bot: bool = false

var _bot_rate: float = 0.0
var _until_bot_tap: float = 0.0
var _rng: RandomNumberGenerator


## [param bot_rate] is the bot's taps a second (0 for no bot).
## [param rng] is injectable for tests.
func _init(p_config: MinigameRoundConfig, bot_rate: float = 0.0, rng: RandomNumberGenerator = null) -> void:
	config = p_config
	_bot_rate = maxf(0.0, bot_rate)
	has_bot = _bot_rate > 0.0
	_rng = rng if rng else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()


## Starts (or restarts) the round at the countdown.
func start() -> void:
	phase = Phase.COUNTDOWN
	count_left = config.countdown_from * config.count_step_seconds
	time_left = config.play_seconds
	player_taps = 0
	bot_taps = 0
	_until_bot_tap = _next_gap()


## Moves the round on by [param delta] seconds.
func advance(delta: float) -> void:
	var dt := clampf(delta, 0.0, MAX_STEP)
	match phase:
		Phase.COUNTDOWN:
			count_left -= dt
			if count_left <= 0.0:
				count_left = 0.0
				phase = Phase.PLAY
		Phase.PLAY:
			var step := minf(dt, time_left)
			time_left -= step
			if has_bot:
				_until_bot_tap -= step
				while _until_bot_tap <= 0.0:
					bot_taps += 1
					_until_bot_tap += _next_gap()
			if time_left <= 0.0:
				time_left = 0.0
				phase = Phase.DONE


## The number on screen during the countdown (3, 2, 1), or 0 once it is over.
func countdown_number() -> int:
	if phase != Phase.COUNTDOWN:
		return 0
	return clampi(ceili(count_left / config.count_step_seconds), 1, config.countdown_from)


## Counts a tap. False (not counted) outside play.
func tap() -> bool:
	if phase != Phase.PLAY:
		return false
	player_taps += 1
	return true


## How far along its lane each runner is, 0..1.
func lane_progress(taps: int) -> float:
	return clampf(float(taps) / float(maxi(1, config.lane_full_taps)), 0.0, 1.0)


func outcome() -> Outcome:
	if not has_bot or phase != Phase.DONE:
		return Outcome.NONE
	if player_taps > bot_taps:
		return Outcome.WIN
	if player_taps < bot_taps:
		return Outcome.LOSE
	return Outcome.TIE


## 1 for a win or a tie, 2 for a loss (what the score server takes).
func place() -> int:
	return 2 if outcome() == Outcome.LOSE else 1


func _next_gap() -> float:
	if _bot_rate <= 0.0:
		return INF
	var j := config.bot_tap_jitter
	return (1.0 / _bot_rate) * (1.0 + _rng.randf_range(-j, j))
