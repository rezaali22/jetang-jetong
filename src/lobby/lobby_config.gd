## Room rules and the mock room's bots. Values live in
## res://assets/data/lobby_config.tres so they can be tuned without
## touching code. Player-facing text is in res://assets/data/menu_strings.csv.
class_name LobbyConfig
extends Resource

@export_group("Room")
@export_range(2, 16) var max_players: int = 8
## Fewest players (host included) before "Mulai main!" can be pressed.
@export_range(1, 16) var min_players: int = 2
## Round counts the host can pick.
@export var round_options: PackedInt32Array = PackedInt32Array([3, 5, 7, 9])
## Index into [member round_options] for a new room.
@export var default_round_index: int = 1
## Used for the "±10 menit" estimate: rounds x this, rounded.
@export var minutes_per_round: float = 2.0
## Room code letters; 0/O and 1/I are left out so codes read aloud cleanly.
@export var code_alphabet: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
@export_range(3, 8) var code_length: int = 4

@export_group("Online rooms")
## Seconds between lobby updates from the server. Each one also tells the
## server the player is still here (it drops players silent for
## game_rules.room_stale_seconds, 45 by default).
@export_range(0.5, 10.0) var poll_seconds: float = 1.5
## Failed updates in a row before the lobby gives up ("koneksi terputus").
@export_range(1, 100) var max_poll_failures: int = 20
## Seconds between checks for invites while the menu is open.
@export_range(2.0, 60.0) var invite_poll_seconds: float = 6.0

@export_group("Mock room")
## Bots that join a mock room, in order (the names are picked at random).
@export var mock_bot_names: PackedStringArray = PackedStringArray(["Sari", "Budi", "Ucok", "Rara", "Joko", "Intan", "Asep", "Neng"])
@export_range(0, 7) var mock_bot_count: int = 3
## Seconds between one bot joining and the next (min, max).
@export var mock_join_seconds: Vector2 = Vector2(0.6, 1.4)
## Seconds from joining to pressing "Siap!" (min, max).
@export var mock_ready_seconds: Vector2 = Vector2(0.8, 2.0)
## The last bot to join takes this long to get ready, so the host sees
## the "waiting" state before "Mulai main!" lights up.
@export var mock_slow_ready_seconds: float = 6.0
## Joining a mock room by code: the bot host starts this long after
## everyone is ready, and ends the pretend match after
## [member mock_match_seconds].
@export var mock_host_start_seconds: float = 2.5
@export var mock_match_seconds: float = 5.0
