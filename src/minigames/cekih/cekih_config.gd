## Every CEKIH number in one place, to tune at playtests without touching the
## logic. Values live in res://assets/data/cekih_config.tres; the defaults
## here match "Spesifikasi Implementasi CEKIH" § Parameter (2026-12-08).
## Values the spec marks "usulan" (proposed) are marked the same way below.
##
## Example:
##   var cfg: CekihConfig = load(CekihConfig.DEFAULT_PATH)
##   var server := CekihServer.new(cfg, participants, rng)
class_name CekihConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/cekih_config.tres"

@export_group("Round")
## ROUND_DURATION: how long one round lasts.
@export_range(5.0, 120.0) var round_seconds: float = 30.0
## CARD_LIMIT: at most this many cards are won in a round; the round ends
## once the last is won (after its circle), or when the time is up, first
## of the two. 0: no limit. Each player's meter is their wins / this.
@export_range(0, 200) var card_limit: int = 25
## COUNTDOWN: "READY" stays up countdown_from x count_step_seconds
## before "GO!" and the timer.
@export_range(1, 5) var countdown_from: int = 2
@export_range(0.3, 2.0) var count_step_seconds: float = 1.0
## MAX_PLAYERS: people plus bots.
@export_range(1, 8) var max_players: int = 8
## The how-to-play card ([CekihTutorial]) stays this long before Get Ready.
@export_range(1.0, 15.0) var tutorial_seconds: float = 5.0

@export_group("Score")
## POINTS_CORRECT: the first player to press the biggest card.
@export var points_correct: int = 10
## POINTS_WRONG: a wrong card (negative).
@export var points_wrong: int = -5
## SCORE_MIN: a score never goes below this.
@export var score_min: int = 0

@export_group("Timing")
## CORRECT_REVEAL (usulan): the circle shows this long before new cards.
@export_range(0.05, 2.0) var correct_reveal_seconds: float = 0.15
## DEAL_ANIM (usulan): new cards slide in this fast.
@export_range(0.0, 1.0) var deal_anim_seconds: float = 0.15
## Changing cards turn over to their back and over again to the new face,
## in this long all told. Presses are taken once the new face shows (3/4 in).
## 0 swaps them at once.
@export_range(0.0, 1.0) var flip_anim_seconds: float = 0.2
## WRONG_MARK (usulan): how long the cross stays on a card.
@export_range(0.05, 2.0) var wrong_mark_seconds: float = 0.4
## CHORD_WINDOW (usulan): two buttons down within this many ms count as
## pressed together, and the press is dropped.
@export_range(0, 200) var chord_window_ms: int = 40
## LOW_TIME: the bomb timer turns red from here.
@export_range(0.0, 30.0) var low_time_seconds: float = 5.0
## The results stay until the player taps (or presses a key or button).
## Taps in the first this-many seconds are ignored, so presses still
## mashed at the round's end do not close them at once.
@export_range(0.0, 5.0) var result_tap_lock_seconds: float = 1.0

@export_group("Server")
## How often the server sends the time left (screens smooth it between).
@export_range(50, 1000) var tick_ms: int = 250
## (usulan) After the first right press the server waits this long for a
## right press with a smaller reaction time before it names the winner.
@export_range(0, 500) var claim_window_ms: int = 80
## Reaction times below this are raised to it (anti-cheat).
@export_range(0, 500) var min_reaction_ms: int = 100
## A press may claim a reaction time at most this much shorter than the
## server saw (time since the deal), to cover the trip to the server.
@export_range(0, 2000) var max_lag_ms: int = 300

@export_group("Bots")
## Bots in a Lawan Bot round. All play at the difficulty picked there.
@export_range(1, 7) var bot_count: int = 1
## Average reaction per difficulty (usulan: Mudah 1.2 s, Sedang 0.8 s,
## Jago 0.5 s), in [member BotConfig.difficulty_ids] order.
@export var bot_reaction_ms: PackedFloat32Array = PackedFloat32Array([1200.0, 800.0, 500.0])
## Chance of pressing a wrong card per difficulty (usulan: 15%, 8%, 3%).
@export var bot_mistake_chance: PackedFloat32Array = PackedFloat32Array([0.15, 0.08, 0.03])
## Each reaction lands within this share of the average (0.2 = ±20%).
@export_range(0.0, 0.9) var bot_reaction_spread: float = 0.2
## No bot reacts faster than this.
@export_range(0, 2000) var bot_min_reaction_ms: int = 250

@export_group("Look")
## Cards lean up to this many degrees either way while in play.
@export_range(0.0, 20.0) var card_tilt_degrees: float = 6.0
## Cards sit up to this many px higher or lower than the row.
@export_range(0.0, 30.0) var card_jitter_px: float = 12.0
## The "press the biggest card" line shows on the first question only;
## false keeps it up the whole round.
@export var hint_first_question_only: bool = true
## Behind play (the magnolia photo, original).
@export var play_backdrop: Texture2D
## Behind the results (the same photo, pixelated).
@export var result_backdrop: Texture2D
## The results backdrop is shown this bright and this saturated (1 = as is).
@export_range(0.0, 1.0) var result_backdrop_brightness: float = 0.55
@export_range(0.0, 1.0) var result_backdrop_saturation: float = 0.6

@export_group("Sound")
## Plays from the 3-2-1 to round end, looped (retro arcade comedy funk).
@export var music: AudioStream
@export var music_volume_db: float = -4.0
## Plays, looped, from the moment the results show the points until the
## player leaves them (brass funk city pop).
@export var result_music: AudioStream
@export var result_music_volume_db: float = -4.0
## CK+3: anyone's right answer. Several may overlap.
@export var correct_sound: AudioStream
## CK-: a wrong answer. A new one cuts the last one off.
@export var wrong_sound: AudioStream
@export var sfx_volume_db: float = 0.0
## The music dips by this much while a sound effect plays (about 30%).
@export_range(-24.0, 0.0) var music_duck_db: float = -3.1
## "RUN OUT!" and its sound at the end of the round, before the results.
@export var run_out: RunOutConfig
## The referee's "READY" and "GO!" at the start of the round.
@export var ready_go: ReadyGoConfig


## The difficulty index of [param difficulty] (an id from [param bots]),
## or the middle one when unknown.
func level_of(bots: BotConfig, difficulty: String) -> int:
	var i := bots.difficulty_ids.find(difficulty) if bots else -1
	return i if i >= 0 else 1


## Average bot reaction in ms at difficulty index [param level].
func bot_mean_ms(level: int) -> float:
	if bot_reaction_ms.is_empty():
		return 800.0
	return bot_reaction_ms[clampi(level, 0, bot_reaction_ms.size() - 1)]


## A bot's chance of a wrong press at difficulty index [param level].
func bot_mistake(level: int) -> float:
	if bot_mistake_chance.is_empty():
		return 0.0
	return bot_mistake_chance[clampi(level, 0, bot_mistake_chance.size() - 1)]
