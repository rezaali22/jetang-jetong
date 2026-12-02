## A pretend backend for building and testing the account screens without
## Google, Apple or a server. "Accounts" live in a file in user://, so
## signing in twice shows the returning-player path.
##
## Ways to see the unhappy paths:
## - an e-mail containing "+offline" answers OFFLINE;
## - [member offline] makes every call answer OFFLINE;
## - [member google_cancels] makes Google answer CANCELLED.
##
## Example:
##   var svc := MockAuthService.new(config, store, get_tree())
##   var r: AuthResult = await svc.sign_in_google()
class_name MockAuthService
extends AuthService

const DEFAULT_SERVER_PATH := "user://mock_auth_server.cfg"

var config: AuthConfig
var store: AccountStore
var offline: bool = false
var google_cancels: bool = false
## Shows the Apple button even off iOS (for previews).
var force_apple: bool = false

var _tree: SceneTree
var _server_path: String
var _server := ConfigFile.new()


func _init(p_config: AuthConfig, p_store: AccountStore, p_tree: SceneTree,
		p_server_path: String = DEFAULT_SERVER_PATH) -> void:
	config = p_config
	store = p_store
	_tree = p_tree
	_server_path = p_server_path
	_server.load(_server_path)


func is_mock() -> bool:
	return true


func apple_available() -> bool:
	return force_apple or super.apple_available()


func restore_session() -> AuthResult:
	if not store.signed_in() or not _server.has_section(store.uid):
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	return _result_for(store.uid)


func sign_in_google() -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if google_cancels:
		return AuthResult.make(AuthResult.Status.CANCELLED)
	var uid := _find("google", config.mock_google_email)
	if uid.is_empty():
		uid = _create("google", config.mock_google_email, config.mock_google_name)
	return await complete_profile(_start_session(uid), config.mock_google_name, config, store)


func sign_in_apple() -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	var email := "anon@relay.example.com"
	var uid := _find("apple", email)
	if uid.is_empty():
		uid = _create("apple", email, "")
	return _start_session(uid)


func sign_up_email(email: String, password: String) -> AuthResult:
	await _wait()
	email = AuthRules.clean_email(email)
	if offline or email.contains("+offline"):
		return AuthResult.make(AuthResult.Status.OFFLINE)
	for uid in _server.get_sections():
		if _server.get_value(uid, "email", "") == email:
			var by_google: bool = _server.get_value(uid, "provider", "") == "google"
			return AuthResult.make(AuthResult.Status.EMAIL_IN_USE_GOOGLE if by_google else AuthResult.Status.EMAIL_IN_USE)
	var new_uid := _create("email", email, "")
	_server.set_value(new_uid, "password_sha256", password.sha256_text())
	_save()
	return _start_session(new_uid)


func sign_in_email(email: String, password: String) -> AuthResult:
	await _wait()
	email = AuthRules.clean_email(email)
	if offline or email.contains("+offline"):
		return AuthResult.make(AuthResult.Status.OFFLINE)
	var uid := _find("email", email)
	if uid.is_empty():
		if not _find("google", email).is_empty():
			return AuthResult.make(AuthResult.Status.EMAIL_IN_USE_GOOGLE)
		return AuthResult.make(AuthResult.Status.WRONG_LOGIN)
	if _server.get_value(uid, "password_sha256", "") != password.sha256_text():
		return AuthResult.make(AuthResult.Status.WRONG_LOGIN)
	return _start_session(uid)


func send_password_reset(email: String) -> AuthResult:
	await _wait()
	if offline or email.contains("+offline"):
		return AuthResult.make(AuthResult.Status.OFFLINE)
	return AuthResult.make(AuthResult.Status.OK)


func sign_in_guest() -> AuthResult:
	await _wait()
	return _start_session(_create("guest", "", ""))


func link_google() -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if google_cancels:
		return AuthResult.make(AuthResult.Status.CANCELLED)
	if not _find("google", config.mock_google_email).is_empty():
		return AuthResult.make(AuthResult.Status.EMAIL_IN_USE_GOOGLE)
	_server.set_value(store.uid, "provider", "google")
	_server.set_value(store.uid, "email", config.mock_google_email)
	_server.set_value(store.uid, "name", config.mock_google_name)
	_save()
	return _start_session(store.uid)


func save_profile(profile: PlayerProfile) -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if not store.signed_in():
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	_server.set_value(store.uid, "nickname", profile.nickname)
	_server.set_value(store.uid, "character_id", profile.character_id)
	_save()
	return _result_for(store.uid)


func check_username(username: String) -> AuthResult:
	await _wait_short()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	var name := username.to_lower()
	if name in config.reserved_usernames:
		return AuthResult.make(AuthResult.Status.USERNAME_TAKEN)
	for uid in _server.get_sections():
		if uid != store.uid and String(_server.get_value(uid, "username", "")) == name:
			return AuthResult.make(AuthResult.Status.USERNAME_TAKEN)
	return AuthResult.make(AuthResult.Status.OK)


func save_username(username: String) -> AuthResult:
	var check: AuthResult = await check_username(username)
	if not check.ok():
		return check
	if not store.signed_in():
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	_server.set_value(store.uid, "username", username.to_lower())
	_save()
	return _result_for(store.uid)


func send_feedback(_category: String, _message: String, _meta: Dictionary = {},
		_screenshot: PackedByteArray = PackedByteArray()) -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if not store.signed_in():
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	return AuthResult.make(AuthResult.Status.OK)


func record_donation(_product_id: String, _order_id: String, _purchase_token: String,
		_amount_idr: int) -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if not store.signed_in():
		return AuthResult.make(AuthResult.Status.NO_SESSION)
	return AuthResult.make(AuthResult.Status.OK)


func sign_out() -> void:
	store.clear_session()


func delete_account() -> AuthResult:
	await _wait()
	if offline:
		return AuthResult.make(AuthResult.Status.OFFLINE)
	if _server.has_section(store.uid):
		_server.erase_section(store.uid)
		_save()
	store.clear_session()
	return AuthResult.make(AuthResult.Status.OK)


## Forgets every pretend account (dev reset).
func reset_server() -> void:
	_server = ConfigFile.new()
	if FileAccess.file_exists(_server_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_server_path))


func _wait() -> void:
	if config.mock_delay_seconds > 0.0:
		await _tree.create_timer(config.mock_delay_seconds).timeout


## A quicker wait for the live username check.
func _wait_short() -> void:
	if config.mock_delay_seconds > 0.0:
		await _tree.create_timer(config.mock_delay_seconds * 0.4).timeout


func _find(provider: String, email: String) -> String:
	for uid in _server.get_sections():
		if _server.get_value(uid, "provider", "") == provider and _server.get_value(uid, "email", "") == email:
			return uid
	return ""


func _create(provider: String, email: String, display_name: String) -> String:
	var uid := "%s-%d-%d" % [provider, Time.get_unix_time_from_system(), randi() % 100000]
	_server.set_value(uid, "provider", provider)
	_server.set_value(uid, "email", email)
	_server.set_value(uid, "name", display_name)
	# Like the real database's trigger: every new account gets a unique
	# @username made from its name.
	_server.set_value(uid, "username", _free_username(display_name, email))
	_save()
	return uid


func _free_username(display_name: String, email: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var taken := PackedStringArray()
	for other in _server.get_sections():
		taken.append(String(_server.get_value(other, "username", "")))
	var candidate := ""
	for attempt in 50:
		candidate = AuthRules.suggest_username(display_name, email, attempt, rng,
				config.username_min, config.username_max, config.blocked_words, config.reserved_usernames)
		if not candidate in taken:
			break
	return candidate


func _start_session(uid: String) -> AuthResult:
	store.set_session(uid, String(_server.get_value(uid, "provider", "")))
	return _result_for(uid)


func _result_for(uid: String) -> AuthResult:
	var r := AuthResult.make(AuthResult.Status.OK)
	r.uid = uid
	r.provider = String(_server.get_value(uid, "provider", ""))
	r.email = String(_server.get_value(uid, "email", ""))
	r.display_name = String(_server.get_value(uid, "name", ""))
	r.username = String(_server.get_value(uid, "username", ""))
	r.profile = PlayerProfile.from_dict({
		"nickname": _server.get_value(uid, "nickname", ""),
		"character_id": _server.get_value(uid, "character_id", ""),
	})
	return r


func _save() -> void:
	var err := _server.save(_server_path)
	if err != OK:
		push_error("MockAuthService: could not save %s (%s)" % [_server_path, error_string(err)])
