## The answer to one room call (make, join, ready, invite, ...): a status,
## and for OK the call's data (usually a room snapshot). Server errors come
## back as words raised by the database functions
## (supabase/migrations/20261203050000_rooms_and_scores.sql) and are
## turned into a [enum Status] by [method status_from_code].
##
## Example:
##   var r: RoomResult = await service.join_room("7K3Q", "Dimas")
##   if not r.ok():
##       toast.show_message(tr(r.message_key()))
class_name RoomResult
extends RefCounted

enum Status {
	OK,
	## No connection at all.
	OFFLINE,
	## Not signed in, or the session ran out and could not be renewed.
	NO_SESSION,
	NOT_FOUND,
	FULL,
	STARTED,
	CLOSED,
	NOT_HOST,
	NOT_READY,
	TOO_FEW,
	USER_NOT_FOUND,
	INVITE_SELF,
	RATE_LIMITED,
	## The server has no room tables/functions yet: the rooms migration
	## has not been run on this Supabase project.
	NOT_DEPLOYED,
	FAILED,
}

## PostgREST / Postgres codes for "that function or table does not exist".
const MISSING_CODES: PackedStringArray = ["PGRST202", "PGRST205", "42883", "42P01"]

## Database error word -> status. Anything else is FAILED.
const CODES := {
	"not_signed_in": Status.NO_SESSION,
	# The account signed in on another device (DeviceGuard signs out here).
	"session_replaced": Status.NO_SESSION,
	"room_not_found": Status.NOT_FOUND,
	"invite_not_found": Status.NOT_FOUND,
	"room_full": Status.FULL,
	"room_started": Status.STARTED,
	"room_closed": Status.CLOSED,
	"not_host": Status.NOT_HOST,
	"not_ready": Status.NOT_READY,
	"too_few_players": Status.TOO_FEW,
	"user_not_found": Status.USER_NOT_FOUND,
	"invite_self": Status.INVITE_SELF,
	"rate_limited": Status.RATE_LIMITED,
}

## Status -> player-facing message key (assets/data/menu_strings.csv).
const MESSAGE_KEYS := {
	Status.OFFLINE: "UI_ROOM_ERR_OFFLINE",
	Status.NO_SESSION: "UI_ROOM_ERR_SESSION",
	Status.NOT_FOUND: "UI_ROOM_ERR_NOT_FOUND",
	Status.FULL: "UI_ROOM_ERR_FULL",
	Status.STARTED: "UI_ROOM_ERR_STARTED",
	Status.CLOSED: "UI_LOBBY_CLOSED",
	Status.NOT_HOST: "UI_ROOM_ERR_NOT_HOST",
	Status.NOT_READY: "UI_ROOM_ERR_NOT_READY",
	Status.TOO_FEW: "UI_ROOM_ERR_TOO_FEW",
	Status.USER_NOT_FOUND: "UI_ROOM_ERR_USER_NOT_FOUND",
	Status.INVITE_SELF: "UI_ROOM_ERR_INVITE_SELF",
	Status.RATE_LIMITED: "UI_ROOM_ERR_RATE",
	Status.NOT_DEPLOYED: "UI_ROOM_ERR_NOT_DEPLOYED",
	Status.FAILED: "UI_ROOM_ERR_FAILED",
}

var status: Status = Status.OK
## The call's answer when OK (a snapshot Dictionary, an Array of invites,
## the invitee's name...), else null.
var data: Variant = null


static func make(p_status: Status, p_data: Variant = null) -> RoomResult:
	var r := RoomResult.new()
	r.status = p_status
	r.data = p_data
	return r


func ok() -> bool:
	return status == Status.OK


## The translation key that explains a failure ("" for OK).
func message_key() -> String:
	return String(MESSAGE_KEYS.get(status, "UI_ROOM_ERR_FAILED")) if status != Status.OK else ""


## The status for a database error word such as "room_full".
static func status_from_code(code: String) -> Status:
	return CODES.get(code.strip_edges(), Status.FAILED)


## Reads the error word out of a PostgREST error body
## ({"code": "P0001", "message": "room_full", ...}).
static func status_from_reply(data: Variant, text: String = "") -> Status:
	if data is Dictionary and str(data.get("code", "")) in MISSING_CODES:
		return Status.NOT_DEPLOYED
	if data is Dictionary and data.get("message") is String:
		return status_from_code(data.message)
	for code: String in CODES:
		if text.contains(code):
			return CODES[code]
	return Status.FAILED
