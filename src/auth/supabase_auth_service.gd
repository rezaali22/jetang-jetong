## The real account backend: Google sign-in, accounts and profiles in Supabase.
##
## On Android the phone gets a Google ID token (Credential Manager,
## [GoogleSignIn]) carrying the SHA-256 of a fresh random nonce; Supabase
## checks the token against Google and the raw nonce. On desktop the browser
## opens Google's page through Supabase with PKCE ([DesktopGoogleSignIn]).
## Either way Supabase answers with its own session (access + refresh
## token). The server setup is in supabase/README.md.
##
## Only Google is offered (sign-in is required, no guest, no unlinking);
## e-mail, Apple and guest calls answer NOT_SUPPORTED.
##
## Example:
##   var svc := SupabaseAuthService.new(config, store, get_tree())
##   var r: AuthResult = await svc.sign_in_google()
class_name SupabaseAuthService
extends AuthService

## Answer of [method device_status].
enum DeviceState {
	## This device holds the account.
	ACTIVE,
	## The account signed in on another device since; sign out here.
	REPLACED,
	## Could not tell (offline, server trouble, the migration not run).
	UNKNOWN,
}

## Refresh the access token this long before it runs out.
const REFRESH_MARGIN_SECONDS := 60
## Storage bucket for Kirim Masukan screenshots
## (supabase/migrations/20261203040000_support_pages_design.sql).
const SCREENSHOT_BUCKET := "feedback-screenshots"

var config: AuthConfig
var store: AccountStore
var api: SupabaseApi
var google: GoogleSignIn

var _display_name: String = ""
var _tree: SceneTree
var _desktop: DesktopGoogleSignIn


## [param p_api] and [param p_google] are injectable for tests.
func _init(p_config: AuthConfig, p_store: AccountStore, p_tree: SceneTree,
		p_api: SupabaseApi = null, p_google: GoogleSignIn = null) -> void:
	config = p_config
	store = p_store
	_tree = p_tree
	api = p_api if p_api else SupabaseApi.new(p_tree, config.supabase_url, config.supabase_publishable_key)
	api.timeout_seconds = config.http_timeout_seconds
	google = p_google if p_google else GoogleSignIn.new()


## Gets a fresh token for the saved session. Offline, the phone's copy of
## the session is answered, so the game keeps working without a network.
func restore_session() -> AuthResult:
	if not store.signed_in() or store.refresh_token.is_empty():
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	var status := await _refresh()
	if status == AuthResult.Status.OFFLINE or status == AuthResult.Status.FAILED:
		return _session_result()
	if status != AuthResult.Status.OK:
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	# Finishes what an offline sign-in could not save (name, @username).
	return await complete_profile(await _session_with_profile(), _display_name, config, store)


## On Android: Google's account sheet (Credential Manager plugin). Anywhere
## else: Google's sign-in page in the browser ([DesktopGoogleSignIn]).
func sign_in_google() -> AuthResult:
	var r: Dictionary
	var google_name := ""
	if GoogleSignIn.available():
		var raw_nonce := Crypto.new().generate_random_bytes(32).hex_encode()
		var g: Dictionary = await google.sign_in(config.google_web_client_id, raw_nonce.sha256_text())
		if not g.ok:
			return _google_failure(g)
		google_name = String(g.display_name)
		r = await api.send(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=id_token",
				{"provider": "google", "id_token": g.id_token, "nonce": raw_nonce})
	elif OS.has_feature("android"):
		push_error("JJGoogleSignIn plugin missing from this build: enable addons/jj_google_sign_in and Use Gradle Build")
		return AuthResult.make(AuthResult.Status.FAILED)
	else:
		var verifier := DesktopGoogleSignIn.make_verifier()
		_desktop = DesktopGoogleSignIn.new(_tree, config.desktop_oauth_port, config.desktop_oauth_timeout_seconds)
		var d: Dictionary = await _desktop.sign_in(config.supabase_url, verifier)
		_desktop = null
		if not d.ok:
			return _google_failure(d)
		r = await api.send(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=pkce",
				{"auth_code": d.auth_code, "code_verifier": verifier})

	if r.offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if not SupabaseApi.ok(r):
		push_warning("Supabase refused the Google sign-in (%d): %s" % [r.code, r.text])
		return AuthResult.make(AuthResult.Status.FAILED)
	# This device takes the account before the session is kept, so no check
	# can see the new session before the server knows it is this device's.
	var claimed := await _claim_device(String((r.data as Dictionary).get("access_token", "")) if r.data is Dictionary else "")
	_keep_session(r.data, "google")
	if not claimed:
		store.claim_pending = true
		store.save()
	if _display_name.is_empty():
		_display_name = google_name

	# Display name from Google for a new account, the account's own name
	# when coming back (on any phone), and a @username made if there is none.
	return await complete_profile(await _session_with_profile(), _display_name, config, store)


## A leftover guest linking Google: the same as signing in (a guest's
## progress lives on the phone and stays there).
func link_google() -> AuthResult:
	return await sign_in_google()


## True off Android: sign-in happens in the browser.
func uses_browser() -> bool:
	return not GoogleSignIn.available() and not OS.has_feature("android")


## Gives up waiting for the browser; the sign-in answers CANCELLED.
func cancel_sign_in() -> void:
	if _desktop:
		_desktop.cancel()


func _google_failure(g: Dictionary) -> AuthResult:
	match String(g.code):
		"cancelled":
			return AuthResult.make(AuthResult.Status.CANCELLED)
		"offline":
			return AuthResult.make(AuthResult.Status.OFFLINE)
	push_warning("Google sign-in failed: %s %s" % [g.code, g.detail])
	return AuthResult.make(AuthResult.Status.FAILED)


func save_profile(profile: PlayerProfile) -> AuthResult:
	var fields := {"nickname": profile.nickname}
	if not profile.character_id.is_empty():
		fields["character_id"] = profile.character_id
	return await _update_profile(fields)


func check_username(username: String) -> AuthResult:
	var r := await _authed(HTTPClient.METHOD_POST, "/rest/v1/rpc/username_available", {"p_username": username})
	if r.has("status"):
		return AuthResult.make(r.status)
	if not SupabaseApi.ok(r.reply):
		return AuthResult.make(AuthResult.Status.FAILED)
	return AuthResult.make(AuthResult.Status.OK if r.reply.data == true else AuthResult.Status.USERNAME_TAKEN)


func save_username(username: String) -> AuthResult:
	return await _update_profile({"username": username})


func send_feedback(category: String, message: String, meta: Dictionary = {},
		screenshot: PackedByteArray = PackedByteArray()) -> AuthResult:
	var row := {"category": category, "message": message}
	for key: String in ["app_version", "platform", "locale", "log"]:
		if meta.has(key):
			row[key] = String(meta[key])
	if meta.get("device") is Dictionary:
		row["device"] = meta.device
	if not screenshot.is_empty():
		# Into the player's own folder (the only place Storage lets them write).
		var file := "%s/%s.jpg" % [store.uid, Crypto.new().generate_random_bytes(12).hex_encode()]
		var status := await _fresh_session()
		if status != AuthResult.Status.OK:
			return AuthResult.make(status)
		var up: Dictionary = await api.send_raw(HTTPClient.METHOD_POST,
				"/storage/v1/object/%s/%s" % [SCREENSHOT_BUCKET, file], screenshot, "image/jpeg", store.access_token)
		if up.offline:
			return AuthResult.make(AuthResult.Status.OFFLINE)
		if not SupabaseApi.ok(up):
			push_warning("Screenshot upload failed (%d): %s" % [up.code, up.text])
			return AuthResult.make(AuthResult.Status.FAILED)
		row["screenshot_path"] = file
	var r := await _authed(HTTPClient.METHOD_POST, "/rest/v1/feedback", row,
			PackedStringArray(["Prefer: return=minimal"]))
	if r.has("status"):
		return AuthResult.make(r.status)
	var reply: Dictionary = r.reply
	if SupabaseApi.ok(reply):
		return AuthResult.make(AuthResult.Status.OK)
	# Codes raised by public.feedback_guard().
	if reply.text.contains("feedback_rate_limited"):
		return AuthResult.make(AuthResult.Status.TOO_MANY)
	push_warning("Sending feedback failed (%d): %s" % [reply.code, reply.text])
	return AuthResult.make(AuthResult.Status.FAILED)


func record_donation(product_id: String, order_id: String, purchase_token: String,
		amount_idr: int) -> AuthResult:
	var row := {"product_id": product_id, "order_id": order_id, "purchase_token": purchase_token}
	if amount_idr > 0:
		row["amount_idr"] = amount_idr
	var r := await _authed(HTTPClient.METHOD_POST, "/rest/v1/donations", row,
			PackedStringArray(["Prefer: return=minimal"]))
	if r.has("status"):
		return AuthResult.make(r.status)
	var reply: Dictionary = r.reply
	# Already recorded (the same purchase reported twice) counts as done.
	if SupabaseApi.ok(reply) or reply.code == 409 or reply.text.contains("23505"):
		return AuthResult.make(AuthResult.Status.OK)
	push_warning("Recording a donation failed (%d): %s" % [reply.code, reply.text])
	return AuthResult.make(AuthResult.Status.FAILED)


func sign_out() -> void:
	var token := store.access_token
	if not token.is_empty():
		# Ends this device's session on the server too; not waited for.
		# scope=local: only this one (the default would end every device's,
		# including the one that just took the account from this phone).
		api.send(HTTPClient.METHOD_POST, "/auth/v1/logout?scope=local", null, token)
	google.sign_out()
	store.clear_session()


func delete_account() -> AuthResult:
	var r := await _authed(HTTPClient.METHOD_POST, "/functions/v1/delete-account", {})
	if r.has("status"):
		return AuthResult.make(r.status)
	if not SupabaseApi.ok(r.reply):
		push_warning("delete-account failed (%d): %s" % [r.reply.code, r.reply.text])
		return AuthResult.make(AuthResult.Status.FAILED)
	google.sign_out()
	store.clear_session()
	return AuthResult.make(AuthResult.Status.OK)


## A request as the signed-in player, for other services that share this
## session (rooms, scores). The access token is renewed first when it is
## about to run out. Returns {reply: Dictionary} (as [method SupabaseApi.send])
## or {status: AuthResult.Status} when it could not be sent (OFFLINE,
## NO_SESSION, FAILED).
##
## Example:
##   var r := await auth.request(HTTPClient.METHOD_POST, "/rest/v1/rpc/my_rank", {})
##   if r.has("reply") and SupabaseApi.ok(r.reply): print(r.reply.data)
func request(method: HTTPClient.Method, path: String, body: Variant = null,
		extra_headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	return await _authed(method, path, body, extra_headers)


## Whether this device still holds the account (one device per account,
## supabase/migrations/20261203060000_single_device.sql). Sends a claim
## left over from an offline sign-in first. Returns {state: DeviceState,
## device_name: String} (device_name: where the account went, "" if unknown).
##
## Example:
##   var d := await svc.device_status()
##   if d.state == SupabaseAuthService.DeviceState.REPLACED: svc.sign_out()
func device_status() -> Dictionary:
	var args := _device_args()
	if store.claim_pending:
		var c := await _authed(HTTPClient.METHOD_POST, "/rest/v1/rpc/claim_device", args)
		if c.has("reply") and SupabaseApi.ok(c.reply):
			store.claim_pending = false
			store.save()
			return {"state": DeviceState.ACTIVE, "device_name": ""}
		return {"state": DeviceState.UNKNOWN, "device_name": ""}
	var r := await _authed(HTTPClient.METHOD_POST, "/rest/v1/rpc/device_status", args)
	if not r.has("reply"):
		return {"state": DeviceState.UNKNOWN, "device_name": ""}
	var reply: Dictionary = r.reply
	if not SupabaseApi.ok(reply) or not reply.data is Dictionary:
		if not SupabaseApi.ok(reply):
			push_warning("Device check failed (%d): %s" % [reply.code, reply.text])
		return {"state": DeviceState.UNKNOWN, "device_name": ""}
	var d: Dictionary = reply.data
	if d.get("active", true) == false:
		var where: Variant = d.get("device_name")
		return {"state": DeviceState.REPLACED, "device_name": String(where) if where is String else ""}
	return {"state": DeviceState.ACTIVE, "device_name": ""}


## What the other device is called when this one is signed out: the phone
## model on Android ("2311DRK48G"), else the system's name ("Windows").
static func device_label() -> String:
	var model := OS.get_model_name().strip_edges()
	if model.is_empty() or model == "GenericDevice":
		return OS.get_name()
	return model.left(64)


func _device_args() -> Dictionary:
	return {"p_device": store.ensure_device_id(), "p_name": device_label(), "p_platform": OS.get_name()}


## Tells the server this device now holds the account, with the new
## session's [param access_token]. False when it could not be told.
func _claim_device(access_token: String) -> bool:
	if access_token.is_empty():
		return false
	var r: Dictionary = await api.send(HTTPClient.METHOD_POST, "/rest/v1/rpc/claim_device", _device_args(), access_token)
	if r.offline:
		return false
	if not SupabaseApi.ok(r):
		push_warning("Claiming the device failed (%d): %s" % [r.code, r.text])
		return false
	return true


## Saves a Supabase token answer (from id_token or refresh_token).
func _keep_session(data: Variant, provider: String) -> void:
	var d: Dictionary = data if data is Dictionary else {}
	var user: Dictionary = d.get("user", {}) if d.get("user") is Dictionary else {}
	var meta: Dictionary = user.get("user_metadata", {}) if user.get("user_metadata") is Dictionary else {}
	_display_name = String(meta.get("full_name", meta.get("name", "")))
	var expires_at := int(d.get("expires_at", 0))
	if expires_at == 0:
		expires_at = int(Time.get_unix_time_from_system()) + int(d.get("expires_in", 3600))
	if not user.is_empty():
		store.uid = String(user.get("id", store.uid))
		store.provider = provider
	store.set_tokens(String(d.get("access_token", "")), String(d.get("refresh_token", "")),
			expires_at, String(user.get("email", "")))


## OK, OFFLINE, FAILED (server trouble; session kept) or NO_SESSION
## (the server refused the refresh token, e.g. the account was deleted).
func _refresh() -> AuthResult.Status:
	var r: Dictionary = await api.send(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token",
			{"refresh_token": store.refresh_token})
	if r.offline:
		return AuthResult.Status.OFFLINE
	if SupabaseApi.ok(r):
		_keep_session(r.data, store.provider)
		return AuthResult.Status.OK
	if r.code == 400 or r.code == 401 or r.code == 403:
		store.clear_session()
		return AuthResult.Status.NO_SESSION
	return AuthResult.Status.FAILED


## Sends with a valid access token, refreshing it first when it is about
## to run out. Returns {reply: Dictionary} or {status: AuthResult.Status}.
func _authed(method: HTTPClient.Method, path: String, body: Variant,
		extra_headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	var status := await _fresh_session()
	if status != AuthResult.Status.OK:
		return {"status": status}
	var reply: Dictionary = await api.send(method, path, body, store.access_token, extra_headers)
	if reply.offline:
		return {"status": AuthResult.Status.OFFLINE}
	return {"reply": reply}


## OK with an access token good for a while longer (refreshed when it was
## about to run out), else NO_SESSION, OFFLINE or FAILED.
func _fresh_session() -> AuthResult.Status:
	if not store.signed_in() or store.refresh_token.is_empty():
		return AuthResult.Status.NO_SESSION
	if int(Time.get_unix_time_from_system()) >= store.expires_at - REFRESH_MARGIN_SECONDS:
		return await _refresh()
	return AuthResult.Status.OK


## Changes the player's own profile row. The row always exists (the
## database makes it at the account's first sign-in), so this is a plain
## update; an upsert would trip over the required username.
func _update_profile(fields: Dictionary) -> AuthResult:
	var r := await _authed(HTTPClient.METHOD_PATCH, "/rest/v1/profiles?id=eq.%s" % store.uid.uri_encode(), fields,
			PackedStringArray(["Prefer: return=representation"]))
	if r.has("status"):
		return AuthResult.make(r.status)
	var reply: Dictionary = r.reply
	if reply.code == 409 or reply.text.contains("23505"):
		return AuthResult.make(AuthResult.Status.USERNAME_TAKEN)
	if not SupabaseApi.ok(reply):
		push_warning("Saving the profile failed (%d): %s" % [reply.code, reply.text])
		return AuthResult.make(AuthResult.Status.FAILED)
	if not (reply.data is Array) or reply.data.is_empty():
		push_warning("Saving the profile changed nothing: no profile row for %s" % store.uid)
		return AuthResult.make(AuthResult.Status.FAILED)
	return AuthResult.make(AuthResult.Status.OK)


## The session as the phone knows it, without asking the server.
func _session_result() -> AuthResult:
	var r := AuthResult.make(AuthResult.Status.OK)
	r.uid = store.uid
	r.provider = store.provider
	r.email = store.email
	r.display_name = _display_name
	if not store.nickname.is_empty():
		r.profile = PlayerProfile.make(store.nickname, "")
	return r


## The session plus the account's profile from the database. The phone's
## copy of the name is never used here: when the database has no name (or
## cannot be read), the profile is null and [method AuthService.complete_profile]
## takes the Google name instead.
func _session_with_profile() -> AuthResult:
	var result := _session_result()
	result.profile = null
	var r := await _authed(HTTPClient.METHOD_GET,
			"/rest/v1/profiles?id=eq.%s&select=nickname,character_id,username" % store.uid.uri_encode(), null)
	if r.has("reply") and SupabaseApi.ok(r.reply) and r.reply.data is Array and not r.reply.data.is_empty():
		var row: Dictionary = r.reply.data[0]
		result.profile = PlayerProfile.from_dict({
			"nickname": row.get("nickname") if row.get("nickname") != null else "",
			"character_id": row.get("character_id") if row.get("character_id") != null else "",
		})
		result.username = String(row.get("username")) if row.get("username") != null else ""
	elif r.has("reply") and not SupabaseApi.ok(r.reply):
		push_warning("Reading the profile failed (%d): %s" % [r.reply.code, r.reply.text])
	return result
