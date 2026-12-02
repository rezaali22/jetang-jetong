## "Sign in with Google" off the phone (desktop builds, the editor): opens
## Google's sign-in page in the browser through Supabase (OAuth with PKCE)
## and catches the answer on a one-time local address,
## http://localhost:<port>/auth/callback.
##
## Supabase must list that address under Authentication > URL Configuration
## > Redirect URLs, and the Google Web client must allow
## https://<project>.supabase.co/auth/v1/callback (see supabase/README.md).
##
## Example:
##   var d := DesktopGoogleSignIn.new(get_tree(), 47615, 180.0)
##   var r: Dictionary = await d.sign_in(supabase_url, verifier)
##   if r.ok: exchange r.auth_code with the verifier at /auth/v1/token?grant_type=pkce
class_name DesktopGoogleSignIn
extends RefCounted

const CALLBACK_PATH := "/auth/callback"
## Maze backdrop of the browser page (the Stage screen's background). Kept as
## a raw file (importer "keep") so exported builds can still read it.
const BACKGROUND_SVG_PATH := "res://assets/images/auth/maze_background.svg"

var port: int
var timeout_seconds: float
## Opens the sign-in page; replaceable in tests (takes the URL).
var open_url: Callable = DesktopGoogleSignIn.open_browser

var _tree: SceneTree
var _cancelled: bool = false


func _init(p_tree: SceneTree, p_port: int, p_timeout_seconds: float) -> void:
	_tree = p_tree
	port = p_port
	timeout_seconds = p_timeout_seconds


func redirect_url() -> String:
	return "http://localhost:%d%s" % [port, CALLBACK_PATH]


## A fresh PKCE code verifier (96 hex characters).
static func make_verifier() -> String:
	return Crypto.new().generate_random_bytes(48).hex_encode()


## base64url(SHA-256(verifier)), no padding (PKCE "S256").
static func code_challenge(verifier: String) -> String:
	return Marshalls.raw_to_base64(verifier.sha256_buffer()).replace("+", "-").replace("/", "_").replace("=", "")


## Stops a sign-in that is waiting for the browser (it answers "cancelled").
func cancel() -> void:
	_cancelled = true


## Opens the browser and waits for Google, through Supabase, to come back.
## Returns {ok: true, auth_code} or {ok: false, code, detail}; code is
## "cancelled", "timeout" or "failed".
func sign_in(supabase_url: String, verifier: String) -> Dictionary:
	_cancelled = false
	var server := TCPServer.new()
	var err := server.listen(port, "127.0.0.1")
	if err != OK:
		return {"ok": false, "code": "failed", "detail": "port %d is busy (%s)" % [port, error_string(err)]}
	var url := "%s/auth/v1/authorize?provider=google&redirect_to=%s&code_challenge=%s&code_challenge_method=s256" % [
		supabase_url.trim_suffix("/"), redirect_url().uri_encode(), code_challenge(verifier)]
	open_url.call(url)

	var deadline := Time.get_ticks_msec() + int(timeout_seconds * 1000.0)
	var result := {}
	while result.is_empty():
		if _cancelled:
			result = {"ok": false, "code": "cancelled", "detail": "closed in the game"}
			break
		if Time.get_ticks_msec() > deadline:
			result = {"ok": false, "code": "timeout", "detail": "no answer from the browser"}
			break
		await _tree.process_frame
		if not server.is_connection_available():
			continue
		var peer := server.take_connection()
		var request := await _read_request(peer)
		var target := _request_target(request)
		if not target.begins_with(CALLBACK_PATH):
			# The browser asking for /favicon.ico and the like.
			_reply(peer, 404, "")
			continue
		var query := _parse_query(target)
		if query.has("code"):
			result = {"ok": true, "auth_code": query["code"]}
			_reply(peer, 200, _page(true))
		else:
			var why := String(query.get("error_description", query.get("error", "no code")))
			var code := "cancelled" if String(query.get("error", "")) == "access_denied" else "failed"
			result = {"ok": false, "code": code, "detail": why}
			_reply(peer, 200, _page(false))
	server.stop()
	return result


## Opens [param url] in the player's browser. Under WSL the Windows browser
## is used, since Linux there usually has none.
static func open_browser(url: String) -> void:
	if OS.get_name() == "Linux" and FileAccess.get_file_as_string("/proc/version").to_lower().contains("microsoft"):
		if OS.create_process("/mnt/c/Windows/explorer.exe", [url]) > 0:
			return
	OS.shell_open(url)


func _read_request(peer: StreamPeerTCP) -> String:
	var text := ""
	var until := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and not text.contains("\r\n\r\n"):
		peer.poll()
		var n := peer.get_available_bytes()
		if n > 0:
			text += peer.get_utf8_string(n)
		else:
			await _tree.process_frame
	return text


## "GET /auth/callback?code=x HTTP/1.1" -> "/auth/callback?code=x"
static func _request_target(request: String) -> String:
	var parts := request.get_slice("\r\n", 0).split(" ")
	return parts[1] if parts.size() >= 2 else ""


static func _parse_query(target: String) -> Dictionary:
	var out := {}
	if not target.contains("?"):
		return out
	for pair in target.get_slice("?", 1).split("&", false):
		var key := pair.get_slice("=", 0).uri_decode()
		var value := pair.substr(pair.find("=") + 1).uri_decode() if pair.contains("=") else ""
		out[key] = value
	return out


func _reply(peer: StreamPeerTCP, status: int, html: String) -> void:
	var body := html.to_utf8_buffer()
	var head := "HTTP/1.1 %d %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [
		status, "OK" if status == 200 else "Not Found", body.size()]
	peer.put_data(head.to_utf8_buffer())
	peer.put_data(body)
	peer.disconnect_from_host()


static func _page(success: bool) -> String:
	var title := "Berhasil masuk!" if success else "Login belum berhasil"
	var line := "Kamu bisa menutup tab ini dan kembali ke Jetang Jetong." if success \
			else "Tutup tab ini, lalu coba lagi dari game."
	# The page is served once and the server stops, so the backdrop is inlined
	# rather than fetched. Missing file -> the plain purple stays.
	var backdrop := ""
	if FileAccess.file_exists(BACKGROUND_SVG_PATH):
		backdrop = "<div class=\"bg\">%s</div>" % FileAccess.get_file_as_string(BACKGROUND_SVG_PATH)
	return "<!doctype html><html lang=\"id\"><head><meta charset=\"utf-8\"><title>Jetang Jetong</title>" \
			+ "<style>body{margin:0;min-height:100vh;display:grid;place-items:center;background:#2A1650;font-family:sans-serif;color:#fff}" \
			+ ".bg{position:fixed;inset:0;z-index:0}.bg svg{width:100%;height:100%;display:block}" \
			+ "main{position:relative;z-index:1;background:#F7F3FD;color:#1D1035;border-radius:24px;padding:32px 40px;max-width:420px;text-align:center;box-shadow:0 16px 40px rgba(0,0,0,.35)}" \
			+ "h1{margin:0 0 8px;font-size:28px}p{margin:0;color:#4A3A6B}</style></head>" \
			+ "<body>%s<main><h1>%s</h1><p>%s</p></main></body></html>" % [backdrop, title, line]
