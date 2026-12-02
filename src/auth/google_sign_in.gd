## GDScript face of the JJGoogleSignIn Android plugin
## (tools/android-plugins/jj-google-sign-in, packaged by
## addons/jj_google_sign_in). Off Android, or in an export without the
## plugin, [method available] is false.
##
## Example:
##   var g := GoogleSignIn.new()
##   if g.available():
##       var r: Dictionary = await g.sign_in(web_client_id, nonce.sha256_text())
##       if r.ok: print(r.id_token)
##       else: print(r.code)   # "cancelled", "no_account", "offline", "failed"
class_name GoogleSignIn
extends RefCounted

const SINGLETON := "JJGoogleSignIn"

signal _finished(result: Dictionary)


## True when the native plugin is in this build.
static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


## Opens Google's account sheet. Returns
## {ok: true, id_token, email, display_name} or {ok: false, code, detail}.
## [param hashed_nonce] is the SHA-256 hex of the raw nonce sent to Supabase.
func sign_in(web_client_id: String, hashed_nonce: String) -> Dictionary:
	if not available():
		return {"ok": false, "code": "failed", "detail": "plugin missing"}
	var plugin := Engine.get_singleton(SINGLETON)
	var on_ok := func(id_token: String, email: String, display_name: String) -> void:
		_finished.emit({"ok": true, "id_token": id_token, "email": email, "display_name": display_name})
	var on_fail := func(code: String, detail: String) -> void:
		_finished.emit({"ok": false, "code": code, "detail": detail})
	plugin.connect("sign_in_succeeded", on_ok)
	plugin.connect("sign_in_failed", on_fail)
	plugin.call("signIn", web_client_id, hashed_nonce)
	var result: Dictionary = await _finished
	plugin.disconnect("sign_in_succeeded", on_ok)
	plugin.disconnect("sign_in_failed", on_fail)
	return result


## Forgets the chosen Google account on this phone (next sign-in shows the picker).
func sign_out() -> void:
	if available():
		Engine.get_singleton(SINGLETON).call("signOut")
