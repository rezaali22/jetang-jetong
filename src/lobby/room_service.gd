## Where rooms live. The lobby talks only to this interface. Two
## implementations: [SupabaseRoomService] (real rooms shared between
## accounts) and [MockRoomService] (bots on this phone, for offline UI work
## and screenshots).
##
## Calls that reach a server are awaited and answer a [RoomResult]. Once a
## room is made or joined, the service keeps it up to date by itself and
## emits [signal changed]; [signal closed] says the player is out of it.
##
## Example:
##   var service: RoomService = SupabaseRoomService.new(config, auth, get_tree())
##   service.changed.connect(_refresh)
##   var r: RoomResult = await service.create_room("Dimas")
##   if r.ok(): open_lobby()
class_name RoomService
extends RefCounted

## The room changed (someone joined, left, got ready, a setting moved, the
## match started or ended).
signal changed
## The player is no longer in the room: it closed, they were removed, or the
## connection stayed down. [param reason] says which (CLOSED, NOT_FOUND,
## OFFLINE).
signal closed(reason: RoomResult.Status)


## Opens a room hosted by the player. OK leaves it in [method room].
func create_room(_nickname: String) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## Joins the room with [param code] (case and spaces ignored).
func join_room(_code: String, _nickname: String) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## The room this service holds, or null.
func room() -> RoomState:
	return null


## The player's own id in [method room].
func my_id() -> String:
	return ""


## True when the player hosts [method room].
func is_host() -> bool:
	var r := room()
	return r != null and r.host_id == my_id()


## Leaves the room (a host's room passes to the next player, or closes).
## Not waited for: the lobby closes at once.
func leave() -> void:
	pass


func set_rounds(_rounds: int) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


func set_mode(_mode: RoomState.Mode) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## A guest's "Siap!" / "Batal siap".
func set_ready(_on: bool) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## The host's "Mulai main!", allowed by [method LobbyRules.can_start].
func start() -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## The host takes everyone back to the lobby after a match.
func end_match() -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## True when [method invite] reaches real accounts.
func can_invite_accounts() -> bool:
	return false


## Invites the account with this @username to the room. OK data is
## {nickname, username, in_room}.
func invite(_username: String) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## Invites waiting for the player. OK data is an Array of
## {id, room_id, code, from_nickname, from_username, created_at}.
func fetch_invites() -> RoomResult:
	return RoomResult.make(RoomResult.Status.OK, [])


## Accepts (joins that room; OK leaves it in [method room]) or declines.
func respond_invite(_invite_id: String, _accept: bool) -> RoomResult:
	return RoomResult.make(RoomResult.Status.FAILED)


## True for a stand-in with no network behind it (the lobby says so).
func is_mock() -> bool:
	return false
