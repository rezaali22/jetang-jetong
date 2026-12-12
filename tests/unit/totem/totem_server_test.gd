## TotemServer: the round's authority. Countdown, right and wrong presses,
## the stun, the chord window, finishing, the end of the round (time up, or
## everyone finished plus the gag), the fields for Lawan Bot and Main
## Sendiri, the bots, and the standings. From the prototype's local host
## (artifact "Totem – Jetang Jetong", rules.gd tuning).
extends GdUnitTestSuite

const SEED := 42
const COUNT_MS := 3000.0
const ROUND_MS := 30000.0
const BLOCKS := 50
const STUN_MS := 500.0
const CHORD_MS := 22
const GAG_MS := 1500.0
## Far enough apart that the chord window never drops a press.
const PRESS_GAP_MS := 30.0
const SANTAI := 0
const SEDANG := 1
const JAGO := 2


## Everything the server announced, in order.
class Log:
	extends RefCounted

	## {slot, color, left}
	var hits: Array[Dictionary] = []
	## {slot, until}
	var misses: Array[Dictionary] = []
	## {slot, ms}
	var finishes: Array[Dictionary] = []
	var rounds_started: int = 0
	var rounds_ended: int = 0
	## The seats ranked, as round_ended gave them.
	var standings: Array = []

	func watch(s: TotemServer) -> void:
		s.hit.connect(_on_hit)
		s.missed.connect(_on_missed)
		s.finished.connect(_on_finished)
		s.round_started.connect(_on_round_started)
		s.round_ended.connect(_on_round_ended)

	func _on_hit(slot: int, color: int, left: int) -> void:
		hits.append({"slot": slot, "color": color, "left": left})

	func _on_missed(slot: int, _color: int, until_ms: float) -> void:
		misses.append({"slot": slot, "until": until_ms})

	func _on_finished(slot: int, finish_ms: float) -> void:
		finishes.append({"slot": slot, "ms": finish_ms})

	func _on_round_started(_seats: Array) -> void:
		rounds_started += 1

	func _on_round_ended(ranked: Array) -> void:
		rounds_ended += 1
		standings = ranked


## The prototype's values, set here so the tests do not read the .tres.
func _config() -> TotemConfig:
	var c := TotemConfig.new()
	c.round_seconds = ROUND_MS / 1000.0
	c.totem_blocks = BLOCKS
	c.max_color_run = 3
	c.countdown_from = 3
	c.count_step_seconds = COUNT_MS / 3000.0
	c.max_players = 8
	c.stun_seconds = STUN_MS / 1000.0
	c.chord_window_ms = CHORD_MS
	c.finish_gag_seconds = GAG_MS / 1000.0
	c.bot_count = 1
	c.bot_rate = PackedFloat32Array([2.2, 3.2, 4.5])
	c.bot_miss = PackedFloat32Array([0.15, 0.08, 0.03])
	c.bot_jitter = 0.3
	c.simulation_levels = PackedInt32Array()
	return c


## Bots that press exactly every 500 ms and never miss (levels all alike).
func _steady_config(miss: float = 0.0) -> TotemConfig:
	var c := _config()
	c.bot_rate = PackedFloat32Array([2.0, 2.0, 2.0])
	c.bot_miss = PackedFloat32Array([miss, miss, miss])
	c.bot_jitter = 0.0
	return c


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	return rng


## A round with [param humans] people and bots at [param bot_levels],
## started and past its 3-2-1, watched by [param events].
func _start(events: Log, humans: int, bot_levels: PackedInt32Array = PackedInt32Array(), cfg: TotemConfig = null) -> TotemServer:
	var s := TotemServer.with_field(cfg if cfg else _config(), humans, bot_levels, _rng())
	events.watch(s)
	s.start()
	_step_to(s, 0.0)
	return s


## Moves round time to [param t] ms in frame-sized steps (a hair past it, so
## a rounding error cannot leave the round a hair short of play at t = 0).
func _step_to(s: TotemServer, t: float) -> void:
	var guard := 0
	while s.now_ms < t - 0.001 and guard < 100000 and s.phase != TotemServer.Phase.DONE:
		s.advance(minf(TotemServer.MAX_STEP, (t - s.now_ms) / 1000.0 + 0.000001))
		guard += 1


## [param slot] presses its bottom colour [param count] times, a press every
## [constant PRESS_GAP_MS].
func _press_right(s: TotemServer, slot: int, count: int) -> void:
	for i in count:
		s.press(slot, s.bottom_color(s.seat(slot)))
		_step_to(s, s.now_ms + PRESS_GAP_MS)


func _wrong_of(s: TotemServer, slot: int) -> int:
	return (s.bottom_color(s.seat(slot)) + 1) % TotemRules.LANES


# --- Round flow ---------------------------------------------------------------

func test_countdown_ends_then_play_starts_with_full_time() -> void:
	# Arrange
	var events := Log.new()
	var s := TotemServer.with_field(_config(), 1, PackedInt32Array(), _rng())
	events.watch(s)

	# Act
	s.start()
	_step_to(s, -1.0)
	var during := s.phase
	_step_to(s, 0.0)

	# Assert
	assert_int(during).is_equal(TotemServer.Phase.COUNTDOWN)
	assert_int(s.phase).is_equal(TotemServer.Phase.PLAY)
	assert_int(events.rounds_started).is_equal(1)
	assert_float(s.time_left_ms()).is_equal_approx(ROUND_MS, 1.0)


func test_press_during_countdown_is_ignored() -> void:
	# Arrange
	var s := TotemServer.with_field(_config(), 1, PackedInt32Array(), _rng())
	s.start()
	_step_to(s, -500.0)

	# Act
	var counted := s.press(1, s.bottom_color(s.seat(1)))

	# Assert
	assert_bool(counted).is_false()
	assert_int(s.seat(1).cleared).is_equal(0)


func test_every_seat_gets_the_same_colour_order() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)

	# Act
	var first := s.bottom_color(s.seat(1))
	var second := s.bottom_color(s.seat(2))

	# Assert
	assert_int(first).is_equal(second)
	assert_int(s.colors.size()).is_equal(BLOCKS)


# --- Presses -------------------------------------------------------------------

func test_right_colour_unloads_the_bottom_container() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)

	# Act
	var counted := s.press(1, s.bottom_color(s.seat(1)))

	# Assert
	assert_bool(counted).is_true()
	assert_int(s.seat(1).cleared).is_equal(1)
	assert_int(events.hits.size()).is_equal(1)
	assert_int(events.hits[0]["left"]).is_equal(BLOCKS - 1)


func test_wrong_colour_counts_a_miss_and_keeps_the_totem() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)

	# Act
	var counted := s.press(1, _wrong_of(s, 1))

	# Assert
	assert_bool(counted).is_true()
	assert_int(s.seat(1).misses).is_equal(1)
	assert_int(s.seat(1).cleared).is_equal(0)
	assert_float(events.misses[0]["until"]).is_equal_approx(1000.0 + STUN_MS, 1.0)


func test_wrong_colour_locks_the_seat_until_the_stun_ends() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)
	s.press(1, _wrong_of(s, 1))

	# Act
	_step_to(s, 1000.0 + STUN_MS - 50.0)
	var locked := s.press(1, s.bottom_color(s.seat(1)))
	_step_to(s, 1000.0 + STUN_MS + 1.0)
	var free := s.press(1, s.bottom_color(s.seat(1)))

	# Assert
	assert_bool(locked).is_false()
	assert_bool(free).is_true()
	assert_int(s.seat(1).cleared).is_equal(1)


func test_second_press_inside_the_chord_window_is_dropped() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)
	s.press(1, s.bottom_color(s.seat(1)))

	# Act
	_step_to(s, 1000.0 + CHORD_MS - 12.0)
	var chord := s.press(1, s.bottom_color(s.seat(1)))
	_step_to(s, 1000.0 + CHORD_MS + 1.0)
	var later := s.press(1, s.bottom_color(s.seat(1)))

	# Assert
	assert_bool(chord).is_false()
	assert_bool(later).is_true()
	assert_int(s.seat(1).cleared).is_equal(2)


func test_presses_from_an_unknown_seat_or_lane_are_ignored() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)

	# Act
	var no_seat := s.press(5, 0)
	var no_lane := s.press(1, TotemRules.LANES)

	# Assert
	assert_bool(no_seat).is_false()
	assert_bool(no_lane).is_false()
	assert_int(s.seat(1).misses).is_equal(0)


# --- Finishing and the end -------------------------------------------------------

func test_last_container_records_the_finish_time() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)

	# Act
	_press_right(s, 1, BLOCKS - 1)
	var last_at := s.now_ms
	s.press(1, s.bottom_color(s.seat(1)))

	# Assert
	assert_bool(s.seat(1).is_finished()).is_true()
	assert_float(s.seat(1).finish_ms).is_equal_approx(roundf(last_at), 0.5)
	assert_int(events.finishes.size()).is_equal(1)
	assert_int(s.left_of(s.seat(1))).is_equal(0)


func test_presses_after_finishing_are_ignored() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)
	_step_to(s, 1000.0)
	_press_right(s, 1, BLOCKS)

	# Act
	var after := s.press(1, 0)

	# Assert
	assert_bool(after).is_false()
	assert_int(s.seat(1).misses).is_equal(0)


func test_round_ends_when_the_time_is_up() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)

	# Act
	_step_to(s, ROUND_MS - 10.0)
	var before := s.phase
	_step_to(s, ROUND_MS + 10.0)
	var late := s.press(1, s.bottom_color(s.seat(1)))

	# Assert
	assert_int(before).is_equal(TotemServer.Phase.PLAY)
	assert_int(s.phase).is_equal(TotemServer.Phase.DONE)
	assert_int(events.rounds_ended).is_equal(1)
	assert_bool(late).is_false()
	assert_float(s.time_left_ms()).is_equal_approx(0.0, 0.5)


func test_round_runs_on_for_the_gag_once_everyone_has_finished() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, 1000.0)
	_press_right(s, 1, BLOCKS)
	var done_at: float = events.finishes[0]["ms"]

	# Act
	_step_to(s, done_at + GAG_MS - 20.0)
	var during_gag := s.phase
	_step_to(s, done_at + GAG_MS + 20.0)

	# Assert
	assert_int(during_gag).is_equal(TotemServer.Phase.PLAY)
	assert_int(s.phase).is_equal(TotemServer.Phase.DONE)
	assert_int(events.rounds_ended).is_equal(1)


func test_round_does_not_end_early_while_someone_is_still_unloading() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)
	_step_to(s, 1000.0)
	_press_right(s, 1, BLOCKS)

	# Act
	_step_to(s, s.now_ms + GAG_MS + 500.0)

	# Assert
	assert_int(s.phase).is_equal(TotemServer.Phase.PLAY)


# --- Standings -------------------------------------------------------------------

func test_standings_put_the_finisher_first_and_rank_the_rest_by_containers_left() -> void:
	# Arrange: P2 finishes, P1 unloads 10, P3 unloads 20.
	var events := Log.new()
	var s := _start(events, 3)
	_step_to(s, 1000.0)
	_press_right(s, 2, BLOCKS)
	_press_right(s, 1, 10)
	_press_right(s, 3, 20)

	# Act
	_step_to(s, ROUND_MS + 1.0)

	# Assert
	assert_int(events.rounds_ended).is_equal(1)
	var order: Array[int] = []
	for seat: TotemServer.Seat in events.standings:
		order.append(seat.slot)
	assert_array(order).contains_exactly([2, 3, 1])
	assert_int((events.standings[0] as TotemServer.Seat).rank).is_equal(1)


func test_standings_share_first_place_on_an_exact_tie() -> void:
	# Arrange: neither presses at all.
	var events := Log.new()
	var s := _start(events, 2)

	# Act
	_step_to(s, ROUND_MS + 1.0)

	# Assert
	assert_int((events.standings[0] as TotemServer.Seat).rank).is_equal(1)
	assert_int((events.standings[1] as TotemServer.Seat).rank).is_equal(1)


# --- Fields ---------------------------------------------------------------------

func test_main_sendiri_is_the_player_alone() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var s := TotemServer.for_match(cfg, BotConfig.new(), null, _rng())

	# Assert
	assert_int(s.seats.size()).is_equal(1)
	assert_bool(s.seats[0].is_bot()).is_false()
	assert_str(s.seats[0].label).is_equal("P1")


func test_main_sendiri_adds_the_simulation_bots_when_set() -> void:
	# Arrange
	var cfg := _config()
	cfg.simulation_levels = PackedInt32Array([JAGO, SANTAI])

	# Act
	var s := TotemServer.for_match(cfg, BotConfig.new(), null, _rng())

	# Assert
	assert_int(s.seats.size()).is_equal(3)
	assert_int(s.seats[1].bot_level).is_equal(JAGO)
	assert_int(s.seats[2].bot_level).is_equal(SANTAI)


func test_lawan_bot_plays_one_bot_at_the_picked_level() -> void:
	# Arrange
	var bots := BotConfig.new()
	var setup := BotMatchSetup.new()
	setup.difficulty = "jago"

	# Act
	var s := TotemServer.for_match(_config(), bots, setup, _rng())

	# Assert
	assert_int(s.seats.size()).is_equal(2)
	assert_str(s.seats[0].label).is_equal("P1")
	assert_bool(s.seats[1].is_bot()).is_true()
	assert_int(s.seats[1].bot_level).is_equal(JAGO)
	assert_str(s.seats[1].label).is_equal("BOT P2")


func test_field_never_grows_past_max_players() -> void:
	# Arrange
	var levels := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])

	# Act
	var s := TotemServer.with_field(_config(), 2, levels, _rng())

	# Assert
	assert_int(s.seats.size()).is_equal(8)
	assert_int(s.seats[7].slot).is_equal(8)


# --- Bots -----------------------------------------------------------------------

func test_steady_bot_unloads_a_container_every_gap_and_finishes() -> void:
	# Arrange: 2 presses a second, no jitter, no misses: the 50th at 25 s.
	var events := Log.new()
	var s := _start(events, 1, PackedInt32Array([SEDANG]), _steady_config())

	# Act
	_step_to(s, ROUND_MS - 1.0)

	# Assert
	var bot := s.seat(2)
	assert_bool(bot.is_finished()).is_true()
	assert_float(bot.finish_ms).is_equal_approx(BLOCKS * 500.0, 0.5)
	assert_int(bot.misses).is_equal(0)


func test_bot_that_always_misses_waits_out_each_stun() -> void:
	# Arrange: every press wrong; the next comes after the stun plus half a gap
	# (500 + 250 ms), so presses land at 500, 1250, ... 29750: 40 in all.
	var events := Log.new()
	var s := _start(events, 1, PackedInt32Array([SEDANG]), _steady_config(1.0))

	# Act
	_step_to(s, ROUND_MS + 1.0)

	# Assert
	var bot := s.seat(2)
	assert_int(bot.cleared).is_equal(0)
	assert_int(bot.misses).is_equal(40)


func test_faster_bots_unload_more_than_slower_ones() -> void:
	# Arrange: no misses, so only the rate parts them.
	var cfg := _config()
	cfg.bot_miss = PackedFloat32Array([0.0, 0.0, 0.0])
	var events := Log.new()
	var s := _start(events, 0, PackedInt32Array([SANTAI, JAGO]), cfg)

	# Act
	_step_to(s, 10000.0)

	# Assert: about 2.2 vs 4.5 presses a second.
	assert_int(s.seat(1).cleared).is_between(15, 30)
	assert_int(s.seat(2).cleared).is_between(35, BLOCKS)
	assert_int(s.seat(2).cleared).is_greater(s.seat(1).cleared)
