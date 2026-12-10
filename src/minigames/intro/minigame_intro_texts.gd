## Each minigame's name and short intro description, read from Supabase's
## [code]minigames[/code] table (columns name_id, name_en, intro_id,
## intro_en; see supabase/migrations/20261209000000_minigame_intros.sql).
## Fetched once when the menu opens and kept on the phone, so nothing waits
## on the network and the texts are there offline. A minigame with no
## description gets "" (the intro then slams in its name); one with no name
## row gets "" from [method name_for] (callers fall back to the translation).
##
## Example:
##   var texts := MinigameIntroTexts.from_config(get_tree(), load(AccountScreen.DEFAULT_CONFIG))
##   texts.fetch_all()                      # fire and forget
##   var line := texts.text_for("cekih", "en")
##   var name := texts.name_for("cekih", "en")
class_name MinigameIntroTexts
extends RefCounted

const CACHE_PATH := "user://minigame_intros.cfg"
## The language every description is written in first.
const FALLBACK_LOCALE := "id"
## The locales with a column of their own (intro_<locale>, name_<locale>).
const LOCALES := ["id", "en"]
## Column prefixes in the table.
const INTRO_PREFIX := "intro_"
const NAME_PREFIX := "name_"

## Null: offline only (tests, the mock backend).
var api: SupabaseApi
var cache_path: String

## id -> {locale -> text}
var _texts: Dictionary = {}
## id -> {locale -> name}
var _names: Dictionary = {}


func _init(p_api: SupabaseApi, p_cache_path: String = CACHE_PATH) -> void:
	api = p_api
	cache_path = p_cache_path
	_load()


## A reader for the project in [param config] (anyone may read the table).
## With the mock backend nothing is fetched; the saved copy is still used.
static func from_config(tree: SceneTree, config: AuthConfig) -> MinigameIntroTexts:
	var api: SupabaseApi = null
	if not config.use_mock and not config.supabase_url.is_empty():
		api = SupabaseApi.new(tree, config.supabase_url, config.supabase_publishable_key)
	return MinigameIntroTexts.new(api)


## Fetches every name and description and saves them. Returns true when the server
## answered; on failure the texts already held stay as they were.
func fetch_all() -> bool:
	if api == null:
		return false
	var r: Dictionary = await api.send(HTTPClient.METHOD_GET, "/rest/v1/minigames?select=id,name_id,name_en,intro_id,intro_en")
	if not SupabaseApi.ok(r) or not r.data is Array:
		if not r.offline:
			push_warning("minigames intros failed (%d): %s" % [r.code, r.text])
		return false
	_texts = parse_rows(r.data, INTRO_PREFIX)
	_names = parse_rows(r.data, NAME_PREFIX)
	_save()
	return true


## The description of minigame [param id] in [param locale] (a code like
## "en" or "en_US"), falling back to Indonesian; "" when there is none.
func text_for(id: String, locale: String) -> String:
	return pick(_texts.get(id, {}), locale)


## The name of minigame [param id] in [param locale], falling back to
## Indonesian; "" when the table has no name for it.
func name_for(id: String, locale: String) -> String:
	return pick(_names.get(id, {}), locale)


## Rows of {id, <prefix>id, <prefix>en} as id -> {locale -> text}, skipping
## empty texts and anything malformed (the table is edited by hand).
## [param prefix] picks the columns: [constant INTRO_PREFIX] or
## [constant NAME_PREFIX].
static func parse_rows(rows: Array, prefix: String = INTRO_PREFIX) -> Dictionary:
	var out: Dictionary = {}
	for row: Variant in rows:
		if not row is Dictionary or not row.get("id") is String:
			continue
		var by_locale: Dictionary = {}
		for loc in LOCALES:
			var v: Variant = row.get(prefix + loc)
			if v is String and not (v as String).strip_edges().is_empty():
				by_locale[loc] = (v as String).strip_edges()
		if not by_locale.is_empty():
			out[row.id] = by_locale
	return out


## The text in [param locale]'s language, else Indonesian, else "".
static func pick(by_locale: Dictionary, locale: String) -> String:
	var lang := locale.get_slice("_", 0).to_lower()
	if by_locale.has(lang):
		return by_locale[lang]
	return by_locale.get(FALLBACK_LOCALE, "")


## Saved as section = id; an intro under key <locale>, a name under
## name_<locale> (the intro-only files from before still load).
func _save() -> void:
	var f := ConfigFile.new()
	for id: String in _texts:
		for loc: String in _texts[id]:
			f.set_value(id, loc, _texts[id][loc])
	for id: String in _names:
		for loc: String in _names[id]:
			f.set_value(id, NAME_PREFIX + loc, _names[id][loc])
	f.save(cache_path)


func _load() -> void:
	var f := ConfigFile.new()
	if f.load(cache_path) != OK:
		return
	for id in f.get_sections():
		var intros: Dictionary = {}
		var names: Dictionary = {}
		for key in f.get_section_keys(id):
			var v: Variant = f.get_value(id, key, "")
			if not v is String or (v as String).is_empty():
				continue
			if key.begins_with(NAME_PREFIX):
				names[key.trim_prefix(NAME_PREFIX)] = v
			else:
				intros[key] = v
		if not intros.is_empty():
			_texts[id] = intros
		if not names.is_empty():
			_names[id] = names
