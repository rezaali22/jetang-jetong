## The lobby's rules as pure functions, so they can be unit tested.
##
## Example:
##   if LobbyRules.can_start(room, config.min_players):
##       start_button.disabled = false
class_name LobbyRules
extends RefCounted


## A room code of [param length] letters from [param alphabet].
static func make_code(rng: RandomNumberGenerator, alphabet: String, length: int) -> String:
	var out := ""
	for i in length:
		out += alphabet[rng.randi_range(0, alphabet.length() - 1)]
	return out


## Players other than the host who have not pressed "Siap!".
static func waiting_count(room: RoomState) -> int:
	var n := 0
	for p in room.players:
		if not p.is_host and not p.ready:
			n += 1
	return n


## True when there are enough players and every guest is ready.
static func can_start(room: RoomState, min_players: int) -> bool:
	return room.players.size() >= min_players and waiting_count(room) == 0


## The "±N menit" estimate for [param rounds] rounds.
static func minutes_estimate(rounds: int, minutes_per_round: float) -> int:
	return maxi(1, roundi(float(rounds) * minutes_per_round))


## The lowest avatar colour no one in [param room] has yet (wraps around
## when all [param palette_size] are taken).
static func free_color(room: RoomState, palette_size: int) -> int:
	var used := {}
	for p in room.players:
		used[p.color_index] = true
	for i in palette_size:
		if not used.has(i):
			return i
	return room.players.size() % palette_size
