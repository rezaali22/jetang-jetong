## Reads the Settings > Dukungan pages (Kirim masukan, Kebijakan Privasi,
## Syarat Layanan, Donasi) from Supabase's [code]app_pages[/code] table and
## keeps the last copy of each on the phone, so a page still opens offline.
## The text and per-page settings live in the database
## (supabase/migrations/20261203020000_support_pages.sql), never in the game.
##
## Example:
##   var content := SupportContent.from_config(get_tree(), load(AccountScreen.DEFAULT_CONFIG))
##   var r: Dictionary = await content.fetch_page("privacy", "id")
##   if r.ok: show(r.page.title, SupportContent.to_bbcode(r.page.body))
class_name SupportContent
extends RefCounted

const CACHE_PATH := "user://support_pages.cfg"
## The language every page has; used when the player's language is missing.
const FALLBACK_LOCALE := "id"
const COLUMNS := "slug,locale,title,body,data,updated_at"

var api: SupabaseApi
var cache_path: String


func _init(p_api: SupabaseApi, p_cache_path: String = CACHE_PATH) -> void:
	api = p_api
	cache_path = p_cache_path


## A reader for the project in [param config] (anyone may read the pages).
static func from_config(tree: SceneTree, config: AuthConfig) -> SupportContent:
	return SupportContent.new(SupabaseApi.new(tree, config.supabase_url, config.supabase_publishable_key))


## Fetches page [param slug] in [param locale] (falling back to Indonesian).
## Returns {ok, page: Dictionary, from_cache: bool, offline: bool}. When the
## server cannot be reached, the copy saved last time is returned instead
## (from_cache true); ok is false only when there is neither.
## page has title, body, data (Dictionary) and updated_at.
func fetch_page(slug: String, locale: String) -> Dictionary:
	var locales := locale if locale == FALLBACK_LOCALE else "%s,%s" % [locale, FALLBACK_LOCALE]
	var path := "/rest/v1/app_pages?select=%s&slug=eq.%s&locale=in.(%s)" % [COLUMNS, slug.uri_encode(), locales]
	var r: Dictionary = await api.send(HTTPClient.METHOD_GET, path)
	if SupabaseApi.ok(r) and r.data is Array:
		var row := pick_row(r.data, locale)
		if not row.is_empty():
			var page := clean_page(row)
			_save(slug, locale, page)
			return {"ok": true, "page": page, "from_cache": false, "offline": false}
	elif not r.offline:
		push_warning("app_pages %s failed (%d): %s" % [slug, r.code, r.text])
	var cached := _load(slug, locale)
	return {"ok": not cached.is_empty(), "page": cached, "from_cache": true, "offline": r.offline}


## The row in [param locale], else the Indonesian one, else {}.
static func pick_row(rows: Array, locale: String) -> Dictionary:
	var fallback: Dictionary = {}
	for row: Variant in rows:
		if not row is Dictionary:
			continue
		if row.get("locale") == locale:
			return row
		if row.get("locale") == FALLBACK_LOCALE:
			fallback = row
	return fallback


## A row with every field present and of the right type (the table can be
## edited by hand, so nothing is trusted).
static func clean_page(row: Dictionary) -> Dictionary:
	var data: Variant = row.get("data")
	return {
		"title": String(row.get("title", "")) if row.get("title") != null else "",
		"body": String(row.get("body", "")) if row.get("body") != null else "",
		"data": data if data is Dictionary else {},
		"updated_at": String(row.get("updated_at", "")) if row.get("updated_at") != null else "",
	}


## "2026-12-03T08:15:00+00:00" -> "03/12/2026" ("" when unreadable).
static func short_date(timestamp: String) -> String:
	var parts := timestamp.left(10).split("-")
	if parts.size() != 3 or not parts[0].is_valid_int():
		return ""
	return "%s/%s/%s" % [parts[2], parts[1], parts[0]]


## "2026-12-03T08:15:00+00:00" -> "3 Desember 2026", with [param months]
## the twelve month names of the page's language ("" when unreadable).
static func long_date(timestamp: String, months: PackedStringArray) -> String:
	var parts := timestamp.left(10).split("-")
	if parts.size() != 3 or not parts[0].is_valid_int() or months.size() != 12:
		return ""
	var month := parts[1].to_int()
	if month < 1 or month > 12:
		return ""
	return "%d %s %s" % [parts[2].to_int(), months[month - 1], parts[0]]


## The page text format as blocks: [{kind, text}], kind "h" (heading),
## "p" (paragraph, its lines joined) or "li" (bullet). Text is as typed;
## pass it through [method inline_bbcode] to show it.
static func parse_blocks(body: String) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	var paragraph := PackedStringArray()
	for raw in body.replace("\r\n", "\n").split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("## ") or line.begins_with("- "):
			if not paragraph.is_empty():
				blocks.append({"kind": "p", "text": " ".join(paragraph)})
				paragraph.clear()
		if line.is_empty():
			continue
		if line.begins_with("## "):
			blocks.append({"kind": "h", "text": line.substr(3).strip_edges()})
		elif line.begins_with("- "):
			blocks.append({"kind": "li", "text": line.substr(2).strip_edges()})
		else:
			paragraph.append(line)
	if not paragraph.is_empty():
		blocks.append({"kind": "p", "text": " ".join(paragraph)})
	return blocks


## One line of page text as BBCode: [ is shown as typed and **bold** is
## bold (in [param bold_color] when given). An unclosed ** stays as typed.
static func inline_bbcode(text: String, bold_color: Color = Color(0, 0, 0, 0)) -> String:
	var parts := _escape(text).split("**")
	if parts.size() % 2 == 0:
		return _escape(text)
	var open := "[b]" if bold_color.a == 0.0 else "[color=#%s][b]" % bold_color.to_html(false)
	var close := "[/b]" if bold_color.a == 0.0 else "[/b][/color]"
	var out := ""
	for i in parts.size():
		out += parts[i] if i % 2 == 0 else open + parts[i] + close
	return out


## The page text format (see the migration) as RichTextLabel BBCode:
## "## Heading" lines, "- item" bullets, blank lines between paragraphs.
## Square brackets typed in the text are shown as they are.
static func to_bbcode(body: String, heading_size: int = 22) -> String:
	var blocks := parse_blocks(body)
	# A blank line between blocks, except right under a heading and
	# between the items of one list.
	var out := ""
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		if i > 0:
			var before: String = blocks[i - 1].kind
			var tight: bool = before == "h" or (before == "li" and b.kind == "li")
			out += "\n" if tight else "\n\n"
		match b.kind:
			"h":
				out += "[font_size=%d][b]%s[/b][/font_size]" % [heading_size, _escape(b.text).replace("**", "")]
			"li":
				out += "[indent]•  %s[/indent]" % inline_bbcode(b.text)
			_:
				out += inline_bbcode(b.text)
	return out


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _save(slug: String, locale: String, page: Dictionary) -> void:
	var file := ConfigFile.new()
	file.load(cache_path)
	file.set_value(slug, locale, JSON.stringify(page))
	file.save(cache_path)


func _load(slug: String, locale: String) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(cache_path) != OK:
		return {}
	for loc: String in [locale, FALLBACK_LOCALE]:
		var saved := String(file.get_value(slug, loc, ""))
		if saved.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(saved)
		if parsed is Dictionary:
			return clean_page(parsed)
	return {}
