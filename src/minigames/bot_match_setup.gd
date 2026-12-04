## What the player chose on the "Lawan Bot" screen: one bot, at one
## difficulty. Plain data, handed to the minigame picker and, later, to the
## match.
##
## Example:
##   var setup := BotMatchSetup.from_config(bots)
##   setup.difficulty = "jago"
class_name BotMatchSetup
extends RefCounted

## An id from [member BotConfig.difficulty_ids].
var difficulty: String = "sedang"
var rounds: int = 3
var bot_name: String = ""


## The config's defaults.
static func from_config(c: BotConfig) -> BotMatchSetup:
	var s := BotMatchSetup.new()
	s.difficulty = c.difficulty_ids[clampi(c.default_difficulty, 0, c.difficulty_ids.size() - 1)]
	s.rounds = c.rounds
	s.bot_name = c.bot_name
	return s
