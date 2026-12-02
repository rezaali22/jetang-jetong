## A room on this phone only: after it opens, bots from
## [member LobbyConfig.mock_bot_names] join one by one and press "Siap!"
## after a short wait, so the whole lobby can be tried without a server.
## No data leaves the phone.
##
## Example:
##   var service := MockRoomService.new(config, get_tree(), rng)
##   var room := service.create_room("Dimas")   # bots start arriving
class_name MockRoomService
extends RoomService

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


func create_room(host_nickname: String) -> RoomState:
	_generation += 1
	var i := clampi(config.default_round_index, 0, config.round_options.size() - 1)
	_room = RoomState.new(LobbyRules.make_code(_rng, config.code_alphabet, config.code_length), config.round_options[i])
	_room.players.append(RoomState.Player.make(_take_id(), host_nickname, 0, true))
	_schedule_bots(_generation)
	return _room


func room() -> RoomState:
	return _room


func leave() -> void:
	_generation += 1
	_room = null


func set_rounds(rounds: int) -> void:
	if _room:
		_room.rounds = rounds
		changed.emit()


func set_mode(mode: RoomState.Mode) -> void:
	if _room:
		_room.mode = mode
		changed.emit()


func start() -> bool:
	return _room != null and LobbyRules.can_start(_room, config.min_players)


func is_mock() -> bool:
	return true


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


func _schedule_bots(generation: int) -> void:
	var names := Array(config.mock_bot_names)
	var host := _room.host()
	names.erase(host.nickname if host else "")
	# Shuffle with our rng so a seeded run is repeatable.
	for i in range(names.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = names[i]
		names[i] = names[j]
		names[j] = tmp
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
