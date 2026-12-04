## What this phone remembers about the player between launches: the birth
## year from the age check, the nickname from onboarding, and the current
## session. Stored in the app's
## private folder (user://).
##
## The real service will keep its refresh token here too; on Android
## user:// is private to the app, but it is not encrypted.
##
## Example:
##   var store := AccountStore.new()          # user://account.cfg
##   store.load_from_disk()
##   if store.birth_year == 0: ...            # ask the age first
class_name AccountStore
extends RefCounted

const DEFAULT_PATH := "user://account.cfg"

var path: String
## 0 until the age check is answered.
var birth_year: int = 0
## A copy of the account's display name (from the database, else the
## Google name), for showing without a network. Never a source: sign-in and
## every launch overwrite it, and signing out clears it.
var nickname: String = ""
## Five digits shown as "ID pemain: JJ-xxxxx" while playing as a guest;
## made on first use.
var local_id: String = ""
## Empty when nobody is signed in.
var uid: String = ""
var provider: String = ""
## The signed-in e-mail, kept so the account screen works offline.
var email: String = ""
## Supabase session. The access token lives about an hour; the refresh
## token gets a new one. Private to the app on Android, not encrypted.
var access_token: String = ""
var refresh_token: String = ""
## Unix time (seconds) the access token stops working.
var expires_at: int = 0
## This install's own id, made on first use and kept across sign-outs. The
## server uses it to tell this device from the account's others (one device
## per account, see [DeviceGuard]).
var device_id: String = ""
## True while this device's claim on the account (made at sign-in) has not
## reached the server yet; the next check sends it.
var claim_pending: bool = false


## [param p_path] is injectable so tests can use a throwaway file.
func _init(p_path: String = DEFAULT_PATH) -> void:
	path = p_path


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	birth_year = int(cfg.get_value("age", "birth_year", 0))
	nickname = String(cfg.get_value("profile", "nickname", ""))
	local_id = String(cfg.get_value("profile", "local_id", ""))
	uid = String(cfg.get_value("session", "uid", ""))
	provider = String(cfg.get_value("session", "provider", ""))
	email = String(cfg.get_value("session", "email", ""))
	access_token = String(cfg.get_value("session", "access_token", ""))
	refresh_token = String(cfg.get_value("session", "refresh_token", ""))
	expires_at = int(cfg.get_value("session", "expires_at", 0))
	claim_pending = bool(cfg.get_value("session", "claim_pending", false))
	device_id = String(cfg.get_value("device", "id", ""))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("age", "birth_year", birth_year)
	if not nickname.is_empty():
		cfg.set_value("profile", "nickname", nickname)
	if not local_id.is_empty():
		cfg.set_value("profile", "local_id", local_id)
	if not uid.is_empty():
		cfg.set_value("session", "uid", uid)
		cfg.set_value("session", "provider", provider)
		if not email.is_empty():
			cfg.set_value("session", "email", email)
		if not refresh_token.is_empty():
			cfg.set_value("session", "access_token", access_token)
			cfg.set_value("session", "refresh_token", refresh_token)
			cfg.set_value("session", "expires_at", expires_at)
		if claim_pending:
			cfg.set_value("session", "claim_pending", true)
	if not device_id.is_empty():
		cfg.set_value("device", "id", device_id)
	var err := cfg.save(path)
	if err != OK:
		push_error("AccountStore: could not save %s (%s)" % [path, error_string(err)])


## The player ID shown on the account screen: from the account when
## signed in, else this phone's own number (made and saved on first call).
func player_id() -> String:
	if signed_in():
		return "JJ-%05d" % (absi(uid.hash()) % 100000)
	if local_id.is_empty():
		local_id = "%05d" % randi_range(10000, 99999)
		save()
	return "JJ-%s" % local_id


## [member device_id], made (and saved) the first time it is asked for.
func ensure_device_id() -> String:
	if device_id.is_empty():
		device_id = Crypto.new().generate_random_bytes(16).hex_encode()
		save()
	return device_id


## Forgets the profile made on this phone (name and ID) but keeps the age
## answer, so the next launch asks only for a new name.
func forget_profile() -> void:
	nickname = ""
	local_id = ""
	save()


## True once the age and the nickname are both answered.
func onboarded() -> bool:
	return birth_year > 0 and not nickname.is_empty()


func signed_in() -> bool:
	return not uid.is_empty()


func set_session(p_uid: String, p_provider: String) -> void:
	uid = p_uid
	provider = p_provider
	save()


## Keeps a Supabase session (from sign-in or a refresh) on this phone.
func set_tokens(p_access: String, p_refresh: String, p_expires_at: int, p_email: String = "") -> void:
	access_token = p_access
	refresh_token = p_refresh
	expires_at = p_expires_at
	if not p_email.is_empty():
		email = p_email
	save()


## Signs out on this phone. The name goes too: it belongs to the account
## (it is only a copy of the account's name) and comes back at sign-in.
func clear_session() -> void:
	nickname = ""
	uid = ""
	provider = ""
	email = ""
	access_token = ""
	refresh_token = ""
	expires_at = 0
	claim_pending = false
	save()


## Forgets everything, the age answer included (dev reset only: players
## cannot redo the age check from the game).
func reset_all() -> void:
	birth_year = 0
	nickname = ""
	local_id = ""
	uid = ""
	provider = ""
	email = ""
	access_token = ""
	refresh_token = ""
	expires_at = 0
	claim_pending = false
	device_id = ""
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
