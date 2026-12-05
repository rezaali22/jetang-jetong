## "Lawan Bot" choices and how each difficulty plays. Values live in
## res://assets/data/bot_config.tres. Player-facing text: UI_BOT_* in
## res://assets/data/menu_strings.csv, with each difficulty's name at
## UI_BOT_DIFF_<ID>, its line at UI_BOT_DIFF_<ID>_BODY and what its robot
## says at UI_BOT_DIFF_<ID>_SAY.
##
## The per-difficulty arrays are read by the minigames' bots; the ids are
## also what the score server expects (santai, sedang, jago).
##
## Example:
##   var bots: BotConfig = load(BotConfig.DEFAULT_PATH)
##   var wait := bots.reaction_seconds[bots.difficulty_ids.find("jago")]
class_name BotConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/bot_config.tres"

@export_group("Difficulty")
## Ids, easiest first.
@export var difficulty_ids: PackedStringArray = PackedStringArray(["santai", "sedang", "jago"])
@export var default_difficulty: int = 1
## How long a bot takes to react, in seconds (min, max), per difficulty.
@export var reaction_seconds: Array[Vector2] = [Vector2(0.9, 1.6), Vector2(0.5, 1.0), Vector2(0.25, 0.55)]
## Chance a bot gets an action wrong, per difficulty.
@export var mistake_chance: PackedFloat32Array = PackedFloat32Array([0.3, 0.15, 0.05])
## Each difficulty's robot, column glow and rating bars ("Lawan Bot").
@export var colors: PackedColorArray = PackedColorArray([Color("2ea86b"), Color("f06f0e"), Color("d63b3b")])
## The darker end of each difficulty's half of the VS screen.
@export var dark_colors: PackedColorArray = PackedColorArray([Color("1e7a4c"), Color("c2510a"), Color("9e2323")])

@export_group("Sounds")
## Played as each difficulty is picked: the sleepy bot yawns, the eager one
## says "siap!", the pro hits a gong.
@export var pick_sounds: Array[AudioStream]
@export var pick_volume_db: float = -4.0
## Played as the VS screen slams in; empty keeps it silent, so the
## "Pilih minigame" select sound is the only one.
@export var vs_sound: AudioStream
@export var vs_volume_db: float = -4.0
## How long the VS screen stays before the minigame picker (a tap skips).
@export_range(0.5, 6.0) var vs_seconds: float = 2.8

@export_group("Match")
## Rounds in one match against the bot. The player always faces one bot.
@export_range(1, 9) var rounds: int = 3
## The bot's name in the match.
@export var bot_name: String = "Sari"


## The translation key of a difficulty's name ("jago" -> UI_BOT_DIFF_JAGO).
static func difficulty_key(id: String) -> String:
	return "UI_BOT_DIFF_%s" % id.to_upper()


## Colour [param index] of [param list], else [param fallback] (a config
## with fewer colours than difficulties).
static func pick_color(list: PackedColorArray, index: int, fallback: Color) -> Color:
	return list[index] if index >= 0 and index < list.size() else fallback
