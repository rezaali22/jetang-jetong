## Minimal Supabase REST client (Auth, PostgREST, Edge Functions) over
## HTTPRequest. Only the publishable key is ever sent from the game.
##
## Example:
##   var api := SupabaseApi.new(get_tree(), url, publishable_key)
##   var r: Dictionary = await api.send(HTTPClient.METHOD_GET, "/rest/v1/profiles?select=*", null, token)
##   if r.offline: ...           # no connection at all
##   elif r.code == 200: print(r.data)
class_name SupabaseApi
extends RefCounted

var base_url: String
var publishable_key: String
var timeout_seconds: float = 15.0

var _tree: SceneTree


func _init(p_tree: SceneTree, p_url: String, p_key: String) -> void:
	_tree = p_tree
	base_url = p_url.trim_suffix("/")
	publishable_key = p_key


## Sends one request. [param body] is turned into JSON unless null.
## [param bearer] is the player's access token ("" for none).
## Returns {offline: bool, code: int, data: Variant (parsed JSON or null), text: String}.
func send(method: HTTPClient.Method, path: String, body: Variant = null, bearer: String = "",
		extra_headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	var headers := PackedStringArray([
		"apikey: %s" % publishable_key,
		"Content-Type: application/json",
		"Accept: application/json",
	])
	if not bearer.is_empty():
		headers.append("Authorization: Bearer %s" % bearer)
	headers.append_array(extra_headers)
	var http := HTTPRequest.new()
	http.timeout = timeout_seconds
	_tree.root.add_child(http)
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(base_url + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"offline": true, "code": 0, "data": null, "text": error_string(err)}
	var reply: Array = await http.request_completed
	http.queue_free()
	var result: int = reply[0]
	var code: int = reply[1]
	var text: String = (reply[3] as PackedByteArray).get_string_from_utf8()
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"offline": true, "code": 0, "data": null, "text": "http result %d" % result}
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	return {"offline": false, "code": code, "data": data, "text": text}


## Sends raw bytes (a file upload to Storage) as [param content_type].
## Returns the same dictionary as [method send].
func send_raw(method: HTTPClient.Method, path: String, body: PackedByteArray, content_type: String,
		bearer: String = "", extra_headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	var headers := PackedStringArray([
		"apikey: %s" % publishable_key,
		"Content-Type: %s" % content_type,
		"Accept: application/json",
	])
	if not bearer.is_empty():
		headers.append("Authorization: Bearer %s" % bearer)
	headers.append_array(extra_headers)
	var http := HTTPRequest.new()
	http.timeout = timeout_seconds * 2.0
	_tree.root.add_child(http)
	var err := http.request_raw(base_url + path, headers, method, body)
	if err != OK:
		http.queue_free()
		return {"offline": true, "code": 0, "data": null, "text": error_string(err)}
	var reply: Array = await http.request_completed
	http.queue_free()
	var text: String = (reply[3] as PackedByteArray).get_string_from_utf8()
	if reply[0] != HTTPRequest.RESULT_SUCCESS:
		return {"offline": true, "code": 0, "data": null, "text": "http result %d" % reply[0]}
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	return {"offline": false, "code": reply[1], "data": data, "text": text}


## True for any 2xx answer.
static func ok(r: Dictionary) -> bool:
	return not r.offline and r.code >= 200 and r.code < 300
