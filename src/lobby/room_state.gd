## One room as the lobby shows it: the code, who is in it, and the host's
## settings. Plain data, no nodes. Filled from a server snapshot
## ([method from_snapshot]) or built by [MockRoomService].
##
## Example:
##   var room := RoomState.new("7K3Q", 5)
##   room.players.append(RoomState.Player.make("me", "Dimas", 0, true))
##   room.host_id = "me"
class_name RoomState
extends RefCounted

enum Mode { RANDOM, HOST_PICKS }
enum Privacy { PRIVATE, PUBLIC }
## OPEN: the lobby. PLAYING: a match is on. CLOSED: gone.
enum Status { OPEN, PLAYING, CLOSED }

## The server's room id ("" for a room on this phone only).
var id: String = ""
var code: String = ""
var status: Status = Status.OPEN
var host_id: String = ""
var players: Array[Player] = []
var rounds: int = 5
var mode: Mode = Mode.RANDOM
var privacy: Privacy = Privacy.PRIVATE
var max_players: int = 8
## Goes up with every change on the server; an older answer is ignored.
var version: int = 0
## The match being played ("" in the lobby).
var match_id: String = ""


func _init(p_code: String = "", p_rounds: int = 5) -> void:
	code = p_code
	rounds = p_rounds


func host() -> Player:
	for p in players:
		if p.is_host:
			return p
	return null


func find(player_id: String) -> Player:
	for p in players:
		if p.id == player_id:
			return p
	return null


## A room from the database's room_snapshot() answer
## ({room: {...}, players: [...], me, in_room}). Null when unreadable.
static func from_snapshot(snapshot: Variant) -> RoomState:
	if not snapshot is Dictionary or not snapshot.get("room") is Dictionary:
		return null
	var r: Dictionary = snapshot.room
	var room := RoomState.new(_text(r.get("code")), int(r.get("rounds", 5)))
	room.id = _text(r.get("id"))
	room.host_id = _text(r.get("host_id"))
	room.status = status_from_text(_text(r.get("status")))
	room.mode = Mode.HOST_PICKS if r.get("mode") == "host" else Mode.RANDOM
	room.privacy = Privacy.PUBLIC if r.get("privacy") == "public" else Privacy.PRIVATE
	room.max_players = int(r.get("max_players", 8))
	room.version = int(r.get("version", 0))
	room.match_id = _text(r.get("match_id"))
	var list: Variant = snapshot.get("players")
	if list is Array:
		for row: Variant in list:
			if row is Dictionary:
				var p := Player.make(_text(row.get("user_id")), _text(row.get("nickname")),
						int(row.get("color_index", 0)), row.get("is_host") == true)
				p.ready = row.get("ready") == true or p.is_host
				p.username = _text(row.get("username"))
				room.players.append(p)
	return room


static func status_from_text(s: String) -> Status:
	match s:
		"playing":
			return Status.PLAYING
		"closed":
			return Status.CLOSED
	return Status.OPEN


## The database's word for [param m].
static func mode_text(m: Mode) -> String:
	return "host" if m == Mode.HOST_PICKS else "random"


static func _text(v: Variant) -> String:
	return "" if v == null else str(v)


## One person in the room.
class Player:
	extends RefCounted

	## The account id (a uuid), or a made-up id for a bot.
	var id: String = ""
	var nickname: String = ""
	## The @username, for players with an account ("" for bots).
	var username: String = ""
	## Index into [constant PlayUi.AVATAR_COLORS].
	var color_index: int = 0
	var is_host: bool = false
	## The host counts as ready: starting the game is their "ready".
	var ready: bool = false

	static func make(p_id: String, p_nickname: String, p_color: int, p_host: bool = false) -> Player:
		var p := Player.new()
		p.id = p_id
		p.nickname = p_nickname
		p.color_index = p_color
		p.is_host = p_host
		p.ready = p_host
		return p
