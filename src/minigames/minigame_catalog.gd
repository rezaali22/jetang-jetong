## The minigames, in "Pilih minigame" order. Values live in
## res://assets/data/minigames.tres. The ids match the database's minigames
## table (scores are filed under them); the shown name comes from that table
## through [member name_lookup], else from the translation key MG_<ID> in
## res://assets/data/menu_strings.csv.
##
## Example:
##   var catalog: MinigameCatalog = load(MinigameCatalog.DEFAULT_PATH)
##   catalog.name_lookup = intro_texts.name_for
##   for i in catalog.count():
##       print(catalog.name_of(catalog.ids[i]))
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
## Ids whose card is drawn live by its own code (MELEDAK's animated card,
## [MeledakCardArt]; TOTEM's container stack, [TotemCardArt]) instead of a
## baked picture.
const LIVE_ART_IDS: Array[String] = ["meledak", "totem"]
## Ids drawn as an art card (picture + logo) instead of icon + name.
@export var art_ids: PackedStringArray = PackedStringArray()
## The baked card per [member art_ids] entry, same order; the card when not
## picked sits beside it, ending in [constant DIM_SUFFIX]. Both are made by
## tools/asset-pipeline/minigame_cards/bake_minigame_cards.gd.
@export var art_paths: PackedStringArray = PackedStringArray()

const DIM_SUFFIX := "_dim.png"

## The database's names: (id, locale) -> name, "" when it has none (see
## [method MinigameIntroTexts.name_for]). Unset: translations only.
var name_lookup: Callable

var _art_cache: Dictionary = {}


## How many minigames there are.
func count() -> int:
	return ids.size()


## The tile colour of the minigame at [param index].
func color_of(index: int) -> Color:
	return colors[index] if index < colors.size() else PlayUi.PURPLE


## The tile icon for the minigame at [param index]. Art cards (baked or
## live) have no icon and are skipped, so the other tiles keep the
## prototype's repeating order.
func shape_of(index: int) -> Shape:
	var plain := 0
	for i in mini(index, ids.size()):
		if not art_ids.has(ids[i]) and not LIVE_ART_IDS.has(ids[i]):
			plain += 1
	return (plain % 4) as Shape


## The baked art card of the minigame at [param index], or null when the
## minigame is an ordinary icon tile. Loaded once, then cached.
func art_of(index: int) -> Texture2D:
	return _art_texture(index, false)


## [method art_of] as the card looks when not picked (darkened, greyed).
func art_dim_of(index: int) -> Texture2D:
	return _art_texture(index, true)


## Starts loading every art card on a background thread, so the first
## [method art_of] does not decode them on the main thread. Safe to call
## more than once.
func preload_art() -> void:
	for path in _art_files():
		if not _art_cache.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)


func _art_files() -> PackedStringArray:
	var out := PackedStringArray()
	for path in art_paths:
		out.append(path)
		out.append(path.get_basename() + DIM_SUFFIX)
	return out


func _art_texture(index: int, dim: bool) -> Texture2D:
	if index < 0 or index >= ids.size():
		return null
	var at := art_ids.find(ids[index])
	if at < 0 or at >= art_paths.size():
		return null
	var path := art_paths[at].get_basename() + DIM_SUFFIX if dim else art_paths[at]
	if not _art_cache.has(path):
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Picks up the preload (waiting for it if it is still running).
			_art_cache[path] = ResourceLoader.load_threaded_get(path) as Texture2D
		else:
			_art_cache[path] = load(path) as Texture2D
	return _art_cache[path]


## Whether [param id] gets the "Baru!" tag.
func is_new(id: String) -> bool:
	return new_ids.has(id)


## The name of minigame [param id] in the current language: the database's
## when [member name_lookup] has one, else the translation of
## [method name_key].
func name_of(id: String) -> String:
	if name_lookup.is_valid():
		var from_db: String = name_lookup.call(id, TranslationServer.get_locale())
		if not from_db.is_empty():
			return from_db
	return TranslationServer.translate(name_key(id))


## The translation key of a minigame's name ("balap_karung" -> MG_BALAP_KARUNG).
static func name_key(id: String) -> String:
	return "MG_%s" % id.to_upper()
