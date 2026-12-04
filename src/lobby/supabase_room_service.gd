## Real rooms, shared between accounts, kept in Supabase
## (supabase/migrations/20261203050000_rooms_and_scores.sql). Every change
## is a database function call (create_room, join_room, set_ready, ...)
## that answers the room as it is now. While a room is open, this service
## asks for it again every [member LobbyConfig.poll_seconds] (room_poll);
## that same call tells the server the player is still here.
##
## Answers carry the room's version, so an older answer that arrives late
## never undoes a newer one.
##
## Example:
##   var auth := SupabaseAuthService.new(auth_config, store, get_tree())
##   var service := SupabaseRoomService.new(lobby_config, auth, get_tree())
##   var r: RoomResult = await service.join_room("7k3q", "Sari")
class_name SupabaseRoomService
extends RoomService

var config: LobbyConfig
var auth: SupabaseAuthService

var _tree: SceneTree
var _room: RoomState
var _me: String = ""
## Bumped whenever the room is left or replaced, so a running poll loop
## (and answers still on their way) for the old room stop.
var _generation: int = 0


func _init(p_config: LobbyConfig, p_auth: SupabaseAuthService, tree: SceneTree) -> void:
	config = p_config
	auth = p_auth
	_tree = tree
	_me = auth.store.uid


func create_room(_nickname: String) -> RoomResult:
	var i := clampi(config.default_round_index, 0, config.round_options.size() - 1)
	return await _enter(await _rpc("create_room", {"p_rounds": config.round_options[i], "p_mode": "random"}))


func join_room(code: String, _nickname: String) -> RoomResult:
	return await _enter(await _rpc("join_room", {"p_code": code}))


func room() -> RoomState:
	return _room


func my_id() -> String:
	return _me


func leave() -> void:
	if _room == null:
		return
	var id := _room.id
	_generation += 1
	_room = null
	# Not waited for: if it never arrives, the server drops the player
	# after a short silence anyway.
	_rpc("leave_room", {"p_room": id})


func set_rounds(rounds: int) -> RoomResult:
	return await _change("update_room", {"p_rounds": rounds, "p_mode": null})


func set_mode(mode: RoomState.Mode) -> RoomResult:
	return await _change("update_room", {"p_rounds": null, "p_mode": RoomState.mode_text(mode)})


func set_ready(on: bool) -> RoomResult:
	return await _change("set_ready", {"p_ready": on})


func start() -> RoomResult:
	return await _change("start_room", {})


func end_match() -> RoomResult:
	return await _change("end_match", {})


func can_invite_accounts() -> bool:
	return true


func invite(username: String) -> RoomResult:
	if _room == null:
		return RoomResult.make(RoomResult.Status.CLOSED)
	return await _rpc("invite_to_room", {"p_room": _room.id, "p_username": username})


func fetch_invites() -> RoomResult:
	var r := await _rpc("my_invites", {})
	if r.ok() and not r.data is Array:
		r.data = []
	return r


func respond_invite(invite_id: String, accept: bool) -> RoomResult:
	var r := await _rpc("respond_invite", {"p_invite": invite_id, "p_accept": accept})
	if not accept or not r.ok():
		return r
	return await _enter(r)


## Makes the answered snapshot the current room and starts the updates.
func _enter(r: RoomResult) -> RoomResult:
	if not r.ok():
		return r
	var next := RoomState.from_snapshot(r.data)
	if next == null:
		return RoomResult.make(RoomResult.Status.FAILED)
	_generation += 1
	_room = next
	_poll_loop(_generation)
	return r


## A change to the current room; its answer is applied at once.
func _change(fn: String, args: Dictionary) -> RoomResult:
	if _room == null:
		return RoomResult.make(RoomResult.Status.CLOSED)
	var generation := _generation
	var body := args.duplicate()
	body["p_room"] = _room.id
	var r := await _rpc(fn, body)
	if generation != _generation:
		return RoomResult.make(RoomResult.Status.CLOSED)
	if r.ok():
		_apply(r.data)
	elif r.status == RoomResult.Status.CLOSED:
		_lose(RoomResult.Status.CLOSED)
	return r


func _poll_loop(generation: int) -> void:
	var failures := 0
	while generation == _generation and _room != null:
		await _tree.create_timer(config.poll_seconds).timeout
		if generation != _generation or _room == null:
			return
		var r := await _rpc("room_poll", {"p_room": _room.id})
		if generation != _generation or _room == null:
			return
		if r.ok():
			failures = 0
			_apply(r.data)
		elif r.status == RoomResult.Status.NOT_FOUND or r.status == RoomResult.Status.NO_SESSION:
			_lose(RoomResult.Status.CLOSED)
		else:
			failures += 1
			if failures >= config.max_poll_failures:
				_lose(RoomResult.Status.OFFLINE)


## Takes a snapshot if it is not older than what the lobby shows.
func _apply(snapshot: Variant) -> void:
	if _room == null:
		return
	var next := RoomState.from_snapshot(snapshot)
	if next == null or next.id != _room.id:
		return
	if snapshot.get("in_room") == false or next.status == RoomState.Status.CLOSED:
		_lose(RoomResult.Status.CLOSED if next.status == RoomState.Status.CLOSED else RoomResult.Status.NOT_FOUND)
		return
	if next.version < _room.version:
		return
	var moved := next.version != _room.version
	_room = next
	if moved:
		changed.emit()


func _lose(reason: RoomResult.Status) -> void:
	if _room == null:
		return
	_generation += 1
	_room = null
	closed.emit(reason)


## Calls database function [param fn] as the player.
func _rpc(fn: String, args: Dictionary) -> RoomResult:
	var r: Dictionary = await auth.request(HTTPClient.METHOD_POST, "/rest/v1/rpc/%s" % fn, args)
	if r.has("status"):
		match r.status:
			AuthResult.Status.OFFLINE:
				return RoomResult.make(RoomResult.Status.OFFLINE)
			AuthResult.Status.NO_SESSION:
				return RoomResult.make(RoomResult.Status.NO_SESSION)
		return RoomResult.make(RoomResult.Status.FAILED)
	var reply: Dictionary = r.reply
	if SupabaseApi.ok(reply):
		return RoomResult.make(RoomResult.Status.OK, reply.data)
	var status := RoomResult.status_from_reply(reply.data, reply.text)
	if reply.text.contains("session_replaced"):
		# Another device has the account now: the guard signs out here.
		var guard := _tree.root.get_node_or_null(DeviceGuard.NODE_PATH) as DeviceGuard
		if guard:
			guard.check_now()
	if status == RoomResult.Status.NOT_DEPLOYED:
		push_error("Room call %s: not on the server. Run supabase/migrations/20261203050000_rooms_and_scores.sql in the Supabase SQL Editor (see supabase/README.md)." % fn)
	elif status == RoomResult.Status.FAILED:
		push_warning("Room call %s failed (%d): %s" % [fn, reply.code, reply.text])
	return RoomResult.make(status)
