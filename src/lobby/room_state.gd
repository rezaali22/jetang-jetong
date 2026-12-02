## One room as the lobby shows it: the code, who is in it, and the host's
## settings. Plain data, no nodes.
##
## Example:
##   var room := RoomState.new("7K3Q", 5)
##   room.players.append(RoomState.Player.make(1, "Dimas", 0, true))
class_name RoomState
extends RefCounted

enum Mode { RANDOM, HOST_PICKS }
enum Privacy { PRIVATE, PUBLIC }

var code: String = ""
var players: Array[Player] = []
var rounds: int = 5
var mode: Mode = Mode.RANDOM
var privacy: Privacy = Privacy.PRIVATE


func _init(p_code: String = "", p_rounds: int = 5) -> void:
	code = p_code
	rounds = p_rounds


func host() -> Player:
	for p in players:
		if p.is_host:
			return p
	return null


func find(id: int) -> Player:
	for p in players:
		if p.id == id:
			return p
	return null


## One person in the room.
class Player:
	extends RefCounted

	var id: int = 0
	var nickname: String = ""
	## Index into [constant PlayUi.AVATAR_COLORS].
	var color_index: int = 0
	var is_host: bool = false
	## The host counts as ready: starting the game is their "ready".
	var ready: bool = false

	static func make(p_id: int, p_nickname: String, p_color: int, p_host: bool = false) -> Player:
		var p := Player.new()
		p.id = p_id
		p.nickname = p_nickname
		p.color_index = p_color
		p.is_host = p_host
		p.ready = p_host
		return p
