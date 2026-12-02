## GDScript face of the JJBilling Android plugin (Google Play Billing,
## tools/android-plugins/jj-support, packaged by addons/jj_support). Off
## Android, or in an export without the plugin, [method available] is false.
##
## Every paid purchase is also announced on [signal purchased], including
## ones the game was closed in the middle of (finished at the next connect),
## so the caller can record each donation once.
##
## Example:
##   var billing := PlayBilling.new()
##   billing.purchased.connect(func(id, order, token) -> void: print(id))
##   if (await billing.connect_store()).ok:
##       await billing.load_products(["donasi_20000"])
##       var r: Dictionary = await billing.purchase("donasi_20000")
##       # r.ok, or r.code: "pending", "cancelled", "offline", "unavailable", "not_set_up", "failed"
class_name PlayBilling
extends RefCounted

const SINGLETON := "JJBilling"

## A purchase was paid and consumed.
signal purchased(product_id: String, order_id: String, purchase_token: String)
signal _done(result: Dictionary)

## Product id -> {price, title} from Google Play.
var products: Dictionary = {}
var _plugin: Object
var _connected: bool = false


func _init() -> void:
	if available():
		_plugin = Engine.get_singleton(SINGLETON)
		_plugin.connect("purchase_succeeded", _on_purchased)


## True when the native plugin is in this build.
static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


## Connects to Google Play. {ok} or {ok: false, code, detail}.
func connect_store() -> Dictionary:
	if _plugin == null:
		return {"ok": false, "code": "unavailable", "detail": "plugin missing"}
	if _connected:
		return {"ok": true}
	var r := await _call("startConnection", [], {"connected": func() -> Dictionary: return {"ok": true}},
			"connect_failed")
	_connected = r.ok
	return r


## Loads Google Play's price for each id into [member products].
## {ok} or {ok: false, code, detail}.
func load_products(ids: PackedStringArray) -> Dictionary:
	if _plugin == null:
		return {"ok": false, "code": "unavailable", "detail": "plugin missing"}
	var on_loaded := func(json: String) -> Dictionary:
		var list: Variant = JSON.parse_string(json)
		for item: Variant in (list if list is Array else []):
			if item is Dictionary:
				products[String(item.get("id", ""))] = {"price": String(item.get("price", "")), "title": String(item.get("title", ""))}
		return {"ok": true}
	return await _call("queryProducts", [",".join(ids)], {"products_loaded": on_loaded}, "products_failed")


## Opens Google Play's payment sheet for [param product_id] (loaded
## before). {ok, product_id, order_id, purchase_token} once paid, else
## {ok: false, code, detail} with code "pending" for a payment still waiting.
func purchase(product_id: String) -> Dictionary:
	if _plugin == null:
		return {"ok": false, "code": "unavailable", "detail": "plugin missing"}
	var on_paid := func(id: String, order: String, token: String) -> Dictionary:
		return {"ok": true, "product_id": id, "order_id": order, "purchase_token": token}
	var on_pending := func(_id: String) -> Dictionary:
		return {"ok": false, "code": "pending", "detail": ""}
	return await _call("purchase", [product_id],
			{"purchase_succeeded": on_paid, "purchase_pending": on_pending}, "purchase_failed")


## Calls [param method] and waits for the first of [param answers] (signal
## -> callable making the result) or [param failure] (code, detail).
func _call(method: String, args: Array, answers: Dictionary, failure: String) -> Dictionary:
	var handlers: Dictionary = {}
	for sig: String in answers:
		var make: Callable = answers[sig]
		handlers[sig] = func(a: Variant = null, b: Variant = null, c: Variant = null) -> void:
			var call_args := [a, b, c].slice(0, make.get_argument_count())
			_done.emit(make.callv(call_args))
	handlers[failure] = func(code: String, detail: String) -> void:
		_done.emit({"ok": false, "code": code, "detail": detail})
	for sig: String in handlers:
		_plugin.connect(sig, handlers[sig])
	_plugin.callv(method, args)
	var result: Dictionary = await _done
	for sig: String in handlers:
		_plugin.disconnect(sig, handlers[sig])
	return result


func _on_purchased(product_id: String, order_id: String, token: String) -> void:
	purchased.emit(product_id, order_id, token)
