## What an [AuthService] call returns.
class_name AuthResult
extends RefCounted

enum Status {
	OK,
	## The player closed the account chooser. Not an error; say nothing loud.
	CANCELLED,
	OFFLINE,
	EMAIL_IN_USE,
	## The e-mail belongs to an account that signs in with Google.
	EMAIL_IN_USE_GOOGLE,
	## Wrong e-mail or password (never say which one).
	WRONG_LOGIN,
	## No session to restore.
	NO_SESSION,
	NOT_SUPPORTED,
	FAILED,
	## Another player already has that username.
	USERNAME_TAKEN,
	## The server's limit was hit (e.g. feedback per hour); try later.
	TOO_MANY,
}

var status: Status = Status.FAILED
var uid: String = ""
## "google", "apple", "email" or "guest".
var provider: String = ""
var email: String = ""
## Full name from Google or Apple, used to pre-fill the nickname.
var display_name: String = ""
## Null when the account has no profile yet (a new player).
var profile: PlayerProfile
## The unique @name, "" until the player picks one.
var username: String = ""


static func make(p_status: Status) -> AuthResult:
	var r := AuthResult.new()
	r.status = p_status
	return r


func ok() -> bool:
	return status == Status.OK


func is_guest() -> bool:
	return provider == "guest"


## Translation key of the message for a failed call ("" for OK and
## CANCELLED, which show no error).
static func error_key(p_status: Status) -> String:
	match p_status:
		Status.OK, Status.CANCELLED, Status.NO_SESSION:
			return ""
		Status.OFFLINE:
			return "AUTH_ERR_OFFLINE"
		Status.EMAIL_IN_USE:
			return "AUTH_ERR_EMAIL_IN_USE"
		Status.EMAIL_IN_USE_GOOGLE:
			return "AUTH_ERR_EMAIL_IN_USE_GOOGLE"
		Status.WRONG_LOGIN:
			return "AUTH_ERR_WRONG_LOGIN"
		Status.USERNAME_TAKEN:
			return "UI_ACC_ERR_USER_TAKEN"
	return "AUTH_ERR_UNKNOWN"
