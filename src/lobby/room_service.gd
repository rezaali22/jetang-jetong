## Where rooms live. The lobby talks only to this interface; today the one
## implementation is [MockRoomService] (bots on this phone). A real server
## implementation replaces it without changing the lobby screen.
##
## Example:
##   var service: RoomService = MockRoomService.new(config, get_tree(), rng)
##   service.changed.connect(_refresh)
##   var room := service.create_room("Dimas")
class_name RoomService
extends RefCounted

## The room changed (someone joined, left, got ready, a setting moved).
signal changed


## Opens a room hosted by [param host_nickname] and returns it.
func create_room(_host_nickname: String) -> RoomState:
	push_warning("RoomService: no room server yet")
	return null


## The room this service holds, or null.
func room() -> RoomState:
	return null


## The host leaves; the room closes.
func leave() -> void:
	pass


func set_rounds(_rounds: int) -> void:
	pass


func set_mode(_mode: RoomState.Mode) -> void:
	pass


## Starts the game when [method LobbyRules.can_start] allows it. Returns
## false when it does not.
func start() -> bool:
	return false


## True for a stand-in with no network behind it (the lobby says so).
func is_mock() -> bool:
	return false
