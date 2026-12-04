## The minigames, in "Pilih minigame" order. Values live in
## res://assets/data/minigames.tres; names are translation keys
## MG_<ID> in res://assets/data/menu_strings.csv. The ids match the
## database's minigames table (scores are filed under them).
##
## Example:
##   var catalog: MinigameCatalog = load(MinigameCatalog.DEFAULT_PATH)
##   for i in catalog.count():
##       print(tr(MinigameCatalog.name_key(catalog.ids[i])))
class_name MinigameCatalog
extends Resource

const DEFAULT_PATH := "res://assets/data/minigames.tres"

## Tile icon shapes, in the prototype's repeating order.
enum Shape { CIRCLE, SQUARE, TRIANGLE, PENTAGON }

## Minigame ids (lower case, _), in picker order.
@export var ids: PackedStringArray = PackedStringArray()
## Tile colour per id, same order.
@export var colors: PackedColorArray = PackedColorArray()
## Ids that get the "Baru!" tag.
@export var new_ids: PackedStringArray = PackedStringArray()


func count() -> int:
	return ids.size()


func color_of(index: int) -> Color:
	return colors[index] if index < colors.size() else PlayUi.PURPLE


## The tile icon for the minigame at [param index].
func shape_of(index: int) -> Shape:
	return (index % 4) as Shape


func is_new(id: String) -> bool:
	return new_ids.has(id)


## The translation key of a minigame's name ("balap_karung" -> MG_BALAP_KARUNG).
static func name_key(id: String) -> String:
	return "MG_%s" % id.to_upper()
