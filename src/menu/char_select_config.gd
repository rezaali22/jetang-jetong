## "Pilih Karakter" choices, timer and sounds. Values live in
## res://assets/data/char_select_config.tres. Each character's name is at
## UI_CHAR_<ID> in res://assets/data/menu_strings.csv.
##
## The pick only matters inside a match (the VS screen, later the
## minigames); it is not part of the player's profile.
##
## Example:
##   var chars: CharSelectConfig = load(CharSelectConfig.DEFAULT_PATH)
##   var face := chars.portrait_of("koboi")
class_name CharSelectConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/char_select_config.tres"

@export_group("Characters")
## Ids, in slot order (left to right, top to bottom).
@export var ids: PackedStringArray = PackedStringArray(["futuris", "koboi", "agen"])
## One portrait per id, same order.
@export var portraits: Array[Texture2D]
## Slots on screen; the ones past the characters are locked "coming soon".
@export_range(1, 6) var slot_count: int = 6
## The slot under the cursor when the screen opens with no earlier pick.
@export var default_index: int = 0

@export_group("Screen")
## The pixel-art sky behind the slots.
@export var background: Texture2D
## Seconds on the clock; at zero the slot under the cursor is taken.
@export_range(5, 99) var seconds: int = 30
## How long "SIAP!" stays before the screen moves on.
@export_range(0.3, 4.0) var ready_hold_seconds: float = 1.5

@export_group("Sounds")
## The cursor moving to another slot ("Klik tombol", 01).
@export var move_sound: AudioStream
@export var move_volume_db: float = -2.0
## The pick confirmed ("wuuung-weng", 27).
@export var confirm_sound: AudioStream
@export var confirm_volume_db: float = -4.0
## Confirming a locked slot.
@export var locked_sound: AudioStream
@export var locked_volume_db: float = -4.0


## The translation key of a character's name ("koboi" -> UI_CHAR_KOBOI).
static func name_key(id: String) -> String:
	return "UI_CHAR_%s" % id.to_upper()


## The portrait of character [param id]; null when unknown.
func portrait_of(id: String) -> Texture2D:
	var i := ids.find(id)
	return portraits[i] if i >= 0 and i < portraits.size() else null


## The id in slot [param slot]; "" for a locked slot.
func id_at(slot: int) -> String:
	return ids[slot] if slot >= 0 and slot < ids.size() else ""


## The slot the cursor starts on: [param current_id]'s, else the default.
func start_slot(current_id: String) -> int:
	var i := ids.find(current_id)
	if i >= 0:
		return i
	return clampi(default_index, 0, maxi(0, ids.size() - 1))


## Where the cursor goes from [param slot] on [param direction] (one of
## Vector2i.LEFT, RIGHT, UP, DOWN) in the prototype's two-column grid of
## six: sideways swaps the pair, up and down wrap through the rows.
## Unknown directions or slots stay put.
static func neighbor(slot: int, direction: Vector2i, count: int = 6) -> int:
	if slot < 0 or slot >= count:
		return slot
	var col := slot % 2
	var row := slot / 2
	var rows := ceili(count / 2.0)
	var next := slot
	match direction:
		Vector2i.LEFT, Vector2i.RIGHT:
			next = row * 2 + (1 - col)
		Vector2i.UP:
			next = posmod(row - 1, rows) * 2 + col
		Vector2i.DOWN:
			next = posmod(row + 1, rows) * 2 + col
	return next if next < count else slot
