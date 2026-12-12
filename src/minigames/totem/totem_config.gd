## Every TOTEM number in one place, to tune at playtests without touching the
## logic. Values live in res://assets/data/totem_config.tres; the defaults
## match the prototype's rules.gd tuning (claude.ai artifact "Totem – Jetang
## Jetong", 2026-12-12).
##
## Example:
##   var cfg: TotemConfig = load(TotemConfig.DEFAULT_PATH)
##   var server := TotemServer.for_match(cfg, bots, bot_setup, rng)
class_name TotemConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/totem_config.tres"

@export_group("Round")
## ROUND_TIME: how long one round lasts.
@export_range(5.0, 120.0) var round_seconds: float = 30.0
## TOTEM_BLOCKS: containers in every seat's totem.
@export_range(5, 200) var totem_blocks: int = 50
## MAX_COLOR_RUN: no colour comes more than this many times in a row.
@export_range(1, 10) var max_color_run: int = 3
## COUNTDOWN: "READY" stays up countdown_from x count_step_seconds
## before "GO!" and the timer.
@export_range(1, 5) var countdown_from: int = 2
@export_range(0.3, 2.0) var count_step_seconds: float = 1.0
## MAX_PLAYERS: people plus bots.
@export_range(1, 8) var max_players: int = 8

@export_group("Presses")
## STUN_TIME: a wrong colour locks the seat's buttons this long.
@export_range(0.0, 3.0) var stun_seconds: float = 0.5
## CHORD_MS: a seat's press this soon after its last one is dropped (two
## buttons hit together count once).
@export_range(0, 200) var chord_window_ms: int = 22

@export_group("Timing")
## DROP_TIME: the totem drops one level this fast after a right press.
@export_range(0.0, 0.5) var drop_seconds: float = 0.08
## FINISH_GAG: once everyone is done the round still runs this long, so
## the last cowgirl can pick her nose and flick it.
@export_range(0.0, 5.0) var finish_gag_seconds: float = 1.5
## "MULAI!" stays over the start of play this long.
@export_range(0.2, 2.0) var go_seconds: float = 0.7
## MUSIC_RUSH_MS: the timer turns red and the music speeds up from here.
@export_range(0.0, 30.0) var rush_seconds: float = 10.0
## HOWTO_MS: the how-to-play card shows this long before Get Ready.
@export_range(1.0, 15.0) var tutorial_seconds: float = 4.0
## The results stay until the player taps; taps in the first this-many
## seconds are ignored, so presses still mashed at the end do not close them.
@export_range(0.0, 5.0) var result_tap_lock_seconds: float = 1.0

@export_group("Look")
## VISIBLE_SLOTS: containers drawn per totem (the rest are off the top).
@export_range(4, 30) var visible_slots: int = 14
## The backdrop photos; each round picks one from its seed.
@export var backdrops: Array[Texture2D]
## Each backdrop's name (translation key), same order.
@export var backdrop_keys: PackedStringArray = PackedStringArray()
## Where each photo's crop sits vertically (0 top, 1 bottom), same order.
@export var backdrop_crop: PackedFloat32Array = PackedFloat32Array()
## The container atlas baked from the prototype
## (tools/asset-pipeline/totem/bake_totem_crates.sh).
@export var crates: Texture2D

@export_group("Layout")
## Main Sendiri: the one totem's size (1 = the prototype's 148 x 40 container).
@export_range(0.5, 3.0) var solo_scale: float = 1.8
## Two seats (Lawan Bot, or two players): both totems' size.
@export_range(0.5, 3.0) var duel_scale: float = 1.5
## Three or more seats: the local player's totem, in the middle.
@export_range(0.5, 3.0) var hero_scale: float = 1.5
## Three or more seats: the others' totems at most this big (they shrink to
## fit beside the local one).
@export_range(0.3, 2.0) var side_max_scale: float = 1.0
## Room between the local player's lane and its neighbours (stage px).
@export_range(0.0, 60.0) var lane_gap: float = 20.0
## Three or more seats: the others' lanes are darkened this much, so the
## local totem stands out.
@export_range(0.0, 0.8) var side_dim: float = 0.22

@export_group("Bots")
## Bots in a Lawan Bot round, all at the difficulty picked there.
@export_range(0, 7) var bot_count: int = 1
## Presses a second per difficulty (Mudah 2.2, Sedang 3.2, Jago 4.5), in
## [member BotConfig.difficulty_ids] order.
@export var bot_rate: PackedFloat32Array = PackedFloat32Array([2.2, 3.2, 4.5])
## Chance of a wrong colour per difficulty (15%, 8%, 3%).
@export var bot_miss: PackedFloat32Array = PackedFloat32Array([0.15, 0.08, 0.03])
## Each gap between presses lands within this share of the average (0.3 = ±30%).
@export_range(0.0, 0.9) var bot_jitter: float = 0.3
## Bots added to Main Sendiri (difficulty indices). Empty: the player alone
## against the clock. The prototype's 8-player simulation was [2, 2, 1, 1, 1, 0, 0].
@export var simulation_levels: PackedInt32Array = PackedInt32Array()

@export_group("Sound")
## Plays from the 3-2-1 to the end of play, looped.
@export var music: AudioStream
@export var music_volume_db: float = -4.0
## The music's speed in the last [member rush_seconds] (116 -> 150 BPM).
@export_range(1.0, 2.0) var rush_pitch: float = 1.29
## Plays, looped, from the results until the player leaves them.
@export var result_music: AudioStream
@export var result_music_volume_db: float = -4.0
## The last container: CEKIH's right-answer chime.
@export var finish_sound: AudioStream
## A wrong colour: CEKIH's "tetot".
@export var wrong_sound: AudioStream
@export var sfx_volume_db: float = 0.0
## Bots' sounds are this much quieter than the player's.
@export_range(-30.0, 0.0) var bot_sfx_db: float = -9.0
## The blip of a right press, per lane colour (Hz); its volume.
@export var hit_pitches: PackedFloat32Array = PackedFloat32Array([392.0, 523.0, 659.0])
@export var hit_volume_db: float = -10.0
## "RUN OUT!" and its sound at the end of the round, with the totems
## wobbling, before the results.
@export var run_out: RunOutConfig
## The referee's "READY" and "GO!" at the start of the round.
@export var ready_go: ReadyGoConfig


## The difficulty index of [param difficulty] (an id from [param bots]),
## or the middle one when unknown.
func level_of(bots: BotConfig, difficulty: String) -> int:
	var i := bots.difficulty_ids.find(difficulty) if bots else -1
	return i if i >= 0 else 1


## A bot's presses a second at difficulty index [param level].
func rate_of(level: int) -> float:
	if bot_rate.is_empty():
		return 3.0
	return bot_rate[clampi(level, 0, bot_rate.size() - 1)]


## A bot's chance of a wrong press at difficulty index [param level].
func miss_of(level: int) -> float:
	if bot_miss.is_empty():
		return 0.0
	return bot_miss[clampi(level, 0, bot_miss.size() - 1)]


## The backdrop for a round with [param round_seed], as an index into
## [member backdrops] (-1 with none).
func backdrop_for(round_seed: int) -> int:
	return -1 if backdrops.is_empty() else posmod(round_seed, backdrops.size())
