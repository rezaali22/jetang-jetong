## "Lawan Bot" choices and how each difficulty plays. Values live in
## res://assets/data/bot_config.tres. Player-facing text: UI_BOT_* in
## res://assets/data/menu_strings.csv, with each difficulty's name at
## UI_BOT_DIFF_<ID> and its line at UI_BOT_DIFF_<ID>_BODY.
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
## Tile colour per difficulty.
@export var colors: PackedColorArray = PackedColorArray([Color("1e7b34"), Color("c2510a"), Color("b3261e")])

@export_group("Match")
## Rounds in one match against the bot. The player always faces one bot.
@export_range(1, 9) var rounds: int = 3
## The bot's name in the match.
@export var bot_name: String = "Sari"


## The translation key of a difficulty's name ("jago" -> UI_BOT_DIFF_JAGO).
static func difficulty_key(id: String) -> String:
	return "UI_BOT_DIFF_%s" % id.to_upper()
