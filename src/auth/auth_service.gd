## The account backend as the screens see it. Every call is a coroutine:
##   var r: AuthResult = await service.sign_in_google()
##
## This base class answers NOT_SUPPORTED to everything. Implementations:
## - [MockAuthService]: no network, for building and testing the screens.
## - [SupabaseAuthService]: Google through the JJGoogleSignIn Credential
##   Manager plugin on Android, accounts in Supabase, which verifies every
##   Google ID token itself; the phone's word is never enough.
## [AuthServices] picks one from auth_config.tres.
##
## "Sign up with Google" and "Sign in with Google" are the same call: the
## result's [member AuthResult.profile] is null for a new player.
class_name AuthService
extends RefCounted


## True when the screens should say the sign-in is fake.
func is_mock() -> bool:
	return false


## Whether this platform offers Sign in with Apple (iOS only).
func apple_available() -> bool:
	return OS.get_name() == "iOS"


## Picks up the session saved on this phone. NO_SESSION when there is none.
func restore_session() -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


func sign_in_google() -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## True when [method sign_in_google] continues in the browser (desktop), so
## the screen can say so and let the player give up waiting.
func uses_browser() -> bool:
	return false


## Stops a sign-in that is waiting on the player (browser); it answers CANCELLED.
func cancel_sign_in() -> void:
	pass


func sign_in_apple() -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


func sign_up_email(_email: String, _password: String) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


func sign_in_email(_email: String, _password: String) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Answers OK whether or not the address has an account, so the form cannot
## be used to find out who is registered.
func send_password_reset(_email: String) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Starts a guest account that lives on this phone only.
func sign_in_guest() -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Moves the current guest's progress onto a Google account.
func link_google() -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


func save_profile(_profile: PlayerProfile) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## OK when [param username] is free (or already this player's).
## USERNAME_TAKEN when someone else has it. Rules are checked first with
## [method AuthRules.validate_username].
func check_username(_username: String) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Claims [param username] for the signed-in player.
func save_username(_username: String) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Sends a "Kirim masukan" message as the signed-in player.
## [param meta] may hold app_version, platform, locale, device (Dictionary)
## and log (String). [param screenshot] is a JPEG to attach (empty for none).
## OK, OFFLINE, NO_SESSION, TOO_MANY (hourly limit) or FAILED.
func send_feedback(_category: String, _message: String, _meta: Dictionary = {},
		_screenshot: PackedByteArray = PackedByteArray()) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Records a Google Play donation (already paid and consumed) for the
## signed-in player. OK, OFFLINE, NO_SESSION or FAILED.
func record_donation(_product_id: String, _order_id: String, _purchase_token: String,
		_amount_idr: int) -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


func sign_out() -> void:
	pass


## Deletes the account and its data (required by Google Play and the
## App Store), then signs out.
func delete_account() -> AuthResult:
	return AuthResult.make(AuthResult.Status.NOT_SUPPORTED)


## Run after a Google sign-in (and on every launch). Where the display name
## comes from, in order:
##   1. the account's name in the database (the player renamed it, or it
##      was saved at an earlier sign-in);
##   2. the Google account's name, saved to the database right away.
## The phone's copy ([member AccountStore.nickname]) is only ever a copy of
## that answer, never a source. The @username is made by the database
## itself when the account is created (required and unique, see
## supabase/migrations), so it is only read here. Whatever could not be
## saved is tried again next launch.
func complete_profile(result: AuthResult, google_name: String, config: AuthConfig,
		store: AccountStore) -> AuthResult:
	if result == null or not result.ok():
		return result

	var nickname := result.profile.nickname if result.profile else ""
	if nickname.is_empty():
		if google_name.strip_edges().is_empty():
			# Neither the database nor Google answered with a name: nothing
			# to go on, so leave the account and the phone's copy as they are.
			return result
		nickname = AuthRules.nickname_from_google(google_name, config.nickname_min, config.nickname_max, config.blocked_words)
		if nickname.is_empty():
			# No usable Google name: no made-up one either; the player types
			# theirs (onboarding's name card, Kelola Akun).
			return result
		var saved: AuthResult = await save_profile(PlayerProfile.make(nickname, ""))
		if saved.ok():
			result.profile = PlayerProfile.make(nickname, "")
	if not nickname.is_empty() and store.nickname != nickname:
		store.nickname = nickname
		store.save()
	return result
