## A room on this phone only, for offline UI work and screenshots. No data
## leaves the phone.
##
## Made by the player: bots from [member LobbyConfig.mock_bot_names] join
## one by one and press "Siap!" after a short wait.
## Joined with any code: a bot hosts, two bots are already in, and once the
## player is ready the bot host starts a pretend match and ends it again.
##
## Example:
##   var service := MockRoomService.new(config, get_tree(), rng)
##   await service.create_room("Dimas")   # bots start arriving
class_name MockRoomService
extends RoomService

const ME := "me"

var config: LobbyConfig
var _tree: SceneTree
var _rng: RandomNumberGenerator
var _room: RoomState
var _next_id: int = 1
## Bumped when the room closes, so timers from it do nothing.
var _generation: int = 0


func _init(p_config: LobbyConfig, tree: SceneTree, rng: RandomNumberGenerator) -> void:
	config = p_config
	_tree = tree
	_rng = rng


func create_room(nickname: String) -> RoomResult:
	_open_room()
	_room.players.append(RoomState.Player.make(ME, nickname, 0, true))
	_room.host_id = ME
	_schedule_bots(_generation, nickname)
	return RoomResult.make(RoomResult.Status.OK)


## Any code of the right length opens a bot-hosted room with the player as
## a guest; anything else is "not found".
func join_room(code: String, nickname: String) -> RoomResult:
	var clean := code.strip_edges().replace(" ", "").to_upper()
	if clean.length() != config.code_length:
		return RoomResult.make(RoomResult.Status.NOT_FOUND)
	_open_room()
	_room.code = clean
	var names := _shuffled_names(nickname)
	var host := RoomState.Player.make(_take_id(), String(names[0]), 1, true)
	_room.host_id = host.id
	_room.players.append(host)
	for i in range(1, mini(3, names.size())):
		var bot := RoomState.Player.make(_take_id(), String(names[i]), LobbyRules.free_color(_room, PlayUi.AVATAR_COLORS.size()))
		bot.ready = true
		_room.players.append(bot)
	_room.players.append(RoomState.Player.make(ME, nickname, LobbyRules.free_color(_room, PlayUi.AVATAR_COLORS.size())))
	return RoomResult.make(RoomResult.Status.OK)


func room() -> RoomState:
	return _room


func my_id() -> String:
	return ME


func leave() -> void:
	_generation += 1
	_room = null


func set_rounds(rounds: int) -> RoomResult:
	if _room == null or not is_host():
		return RoomResult.make(RoomResult.Status.NOT_HOST)
	_room.rounds = rounds
	changed.emit()
	return RoomResult.make(RoomResult.Status.OK)


func set_mode(mode: RoomState.Mode) -> RoomResult:
	if _room == null or not is_host():
		return RoomResult.make(RoomResult.Status.NOT_HOST)
	_room.mode = mode
	changed.emit()
	return RoomResult.make(RoomResult.Status.OK)


func set_ready(on: bool) -> RoomResult:
	var me := _room.find(ME) if _room else null
	if me == null or me.is_host:
		return RoomResult.make(RoomResult.Status.FAILED)
	me.ready = on
	changed.emit()
	if on and LobbyRules.can_start(_room, config.min_players):
		var generation := _generation
		_after(config.mock_host_start_seconds, generation, func() -> void:
			if _room.status == RoomState.Status.OPEN and LobbyRules.can_start(_room, config.min_players):
				_set_playing(true)
				_after(config.mock_match_seconds, generation, _set_playing.bind(false)))
	return RoomResult.make(RoomResult.Status.OK)


func start() -> RoomResult:
	if _room == null or not is_host():
		return RoomResult.make(RoomResult.Status.NOT_HOST)
	if not LobbyRules.can_start(_room, config.min_players):
		return RoomResult.make(RoomResult.Status.NOT_READY)
	_set_playing(true)
	return RoomResult.make(RoomResult.Status.OK)


func end_match() -> RoomResult:
	if _room == null or not is_host():
		return RoomResult.make(RoomResult.Status.NOT_HOST)
	_set_playing(false)
	return RoomResult.make(RoomResult.Status.OK)


func is_mock() -> bool:
	return true


func _open_room() -> void:
	_generation += 1
	var i := clampi(config.default_round_index, 0, config.round_options.size() - 1)
	_room = RoomState.new(LobbyRules.make_code(_rng, config.code_alphabet, config.code_length), config.round_options[i])
	_room.max_players = config.max_players


## A match starts or ends; after one, the guests are not ready any more.
func _set_playing(on: bool) -> void:
	_room.status = RoomState.Status.PLAYING if on else RoomState.Status.OPEN
	if not on:
		for p in _room.players:
			p.ready = p.is_host or p.id != ME
	changed.emit()


func _take_id() -> String:
	_next_id += 1
	return "bot-%d" % (_next_id - 1)


## The bot names without the player's own, shuffled with our rng so a
## seeded run is repeatable.
func _shuffled_names(nickname: String) -> Array:
	var names := Array(config.mock_bot_names)
	names.erase(nickname)
	for i in range(names.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = names[i]
		names[i] = names[j]
		names[j] = tmp
	return names


func _schedule_bots(generation: int, nickname: String) -> void:
	var names := _shuffled_names(nickname)
	var count := mini(config.mock_bot_count, mini(names.size(), config.max_players - 1))
	var at := 0.0
	for n in count:
		at += _rng.randf_range(config.mock_join_seconds.x, config.mock_join_seconds.y)
		var ready_after := _rng.randf_range(config.mock_ready_seconds.x, config.mock_ready_seconds.y)
		if n == count - 1:
			ready_after = config.mock_slow_ready_seconds
		_after(at, generation, _bot_joins.bind(String(names[n]), ready_after, generation))


func _bot_joins(bot_name: String, ready_after: float, generation: int) -> void:
	if _room.players.size() >= config.max_players:
		return
	var p := RoomState.Player.make(_take_id(), bot_name, LobbyRules.free_color(_room, PlayUi.AVATAR_COLORS.size()))
	_room.players.append(p)
	changed.emit()
	_after(ready_after, generation, func() -> void:
		p.ready = true
		changed.emit())


## Calls [param action] after [param seconds] unless the room has closed
## (or a new one opened) since.
func _after(seconds: float, generation: int, action: Callable) -> void:
	_tree.create_timer(seconds).timeout.connect(func() -> void:
		if generation == _generation and _room != null:
			action.call())
