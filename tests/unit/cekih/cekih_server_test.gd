## CekihServer: the round's authority. Countdown, scoring, the claim window,
## reaction-time checks, old questions, the clock, drop-outs and bots.
## "Spesifikasi Implementasi CEKIH" (2026-12-08): State machine ronde,
## Jaringan dan input, Bot, Kasus khusus, Checklist uji.
extends GdUnitTestSuite

const SEED := 42
const COUNTDOWN_MS := 3000.0
const ROUND_MS := 30000.0
const CLAIM_MS := 80.0
const REVEAL_MS := 300.0
const TICK_MS := 250.0
const MIN_REACTION_MS := 100.0
const MAX_LAG_MS := 300.0
const BOT_MIN_MS := 250.0
const POINTS_CORRECT := 10
const POINTS_WRONG := -5
const CARD_LIMIT := 30
const SANTAI := 0
const SEDANG := 1
const JAGO := 2


## Everything the server announced, in order.
class Log:
	extends RefCounted

	## {id, answer, at}
	var questions: Array[Dictionary] = []
	## {type, lane, slot, score, id}
	var results: Array[Dictionary] = []
	var ticks: PackedFloat32Array = PackedFloat32Array()
	var rounds_started: int = 0
	var rounds_ended: int = 0

	func watch(s: CekihServer) -> void:
		s.question_dealt.connect(_on_question)
		s.result.connect(_on_result)
		s.ticked.connect(_on_tick)
		s.round_started.connect(_on_round_started)
		s.round_ended.connect(_on_round_ended)

	func last() -> Dictionary:
		return questions[-1]

	func _on_question(id: int, cards: Array, at: float) -> void:
		var typed: Array[CekihRules.Card] = []
		typed.assign(cards)
		questions.append({"id": id, "answer": CekihRules.answer_of(typed), "at": at})

	func _on_result(type: int, lane: int, slot: int, score: int, id: int) -> void:
		results.append({"type": type, "lane": lane, "slot": slot, "score": score, "id": id})

	func _on_tick(time_left_ms: float) -> void:
		ticks.append(time_left_ms)

	func _on_round_started(_participants: Array, _at: float) -> void:
		rounds_started += 1

	func _on_round_ended(_participants: Array) -> void:
		rounds_ended += 1


## The spec's values, set here so the tests do not read the .tres.
func _config() -> CekihConfig:
	var c := CekihConfig.new()
	c.round_seconds = ROUND_MS / 1000.0
	c.countdown_from = 3
	c.count_step_seconds = COUNTDOWN_MS / 3000.0
	c.max_players = 8
	c.points_correct = POINTS_CORRECT
	c.points_wrong = POINTS_WRONG
	c.score_min = 0
	c.correct_reveal_seconds = REVEAL_MS / 1000.0
	c.card_limit = CARD_LIMIT
	c.tick_ms = int(TICK_MS)
	c.claim_window_ms = int(CLAIM_MS)
	c.min_reaction_ms = int(MIN_REACTION_MS)
	c.max_lag_ms = int(MAX_LAG_MS)
	c.bot_count = 1
	c.bot_reaction_ms = PackedFloat32Array([1200.0, 800.0, 500.0])
	c.bot_mistake_chance = PackedFloat32Array([0.15, 0.08, 0.03])
	c.bot_reaction_spread = 0.2
	c.bot_min_reaction_ms = int(BOT_MIN_MS)
	return c


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	return rng


## A round past its 3-2-1, first question open, watched by [param events].
func _start(events: Log, humans: int, bots: int = 0, level: int = 0, cfg: CekihConfig = null) -> CekihServer:
	var s := CekihServer.with_field(cfg if cfg else _config(), humans, bots, level, _rng())
	events.watch(s)
	s.start()
	_step_to(s, COUNTDOWN_MS)
	return s


## Moves server time to [param t] ms in frame-sized steps.
func _step_to(s: CekihServer, t: float) -> void:
	var guard := 0
	while s.now_ms < t - 0.001 and guard < 100000:
		s.advance(minf(CekihServer.MAX_STEP, (t - s.now_ms) / 1000.0))
		guard += 1


func _wrong_lane(events: Log) -> int:
	return (int(events.last()["answer"]) + 1) % CekihRules.LANES


## [param slot] wins the open question, then the next one is dealt.
func _win(s: CekihServer, events: Log, slot: int) -> void:
	var q := events.last()
	var at: float = q["at"]
	_step_to(s, at + 300.0)
	s.press(slot, q["id"], q["answer"], 300.0)
	_step_to(s, at + 300.0 + CLAIM_MS + REVEAL_MS + 1.0)


# --- Round flow -------------------------------------------------------------

func test_countdown_ends_then_first_question_is_dealt() -> void:
	# Arrange
	var events := Log.new()
	var s := CekihServer.with_field(_config(), 1, 0, 0, _rng())
	events.watch(s)

	# Act
	s.start()
	_step_to(s, COUNTDOWN_MS - 1.0)
	var during := s.phase
	var dealt_during := events.questions.size()
	_step_to(s, COUNTDOWN_MS)

	# Assert
	assert_int(during).is_equal(CekihServer.Phase.COUNTDOWN)
	assert_int(dealt_during).is_zero()
	assert_int(s.phase).is_equal(CekihServer.Phase.PLAY)
	assert_int(events.rounds_started).is_equal(1)
	assert_int(events.questions.size()).is_equal(1)


func test_play_time_ticks_every_tick_ms() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)

	# Act
	_step_to(s, COUNTDOWN_MS + 4.0 * TICK_MS)

	# Assert
	assert_array(Array(events.ticks)).contains_exactly([30000.0, 29750.0, 29500.0, 29250.0, 29000.0])


func test_round_ends_after_round_seconds() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)

	# Act
	_step_to(s, COUNTDOWN_MS + ROUND_MS - 1.0)
	var before := s.phase
	_step_to(s, COUNTDOWN_MS + ROUND_MS + 1.0)

	# Assert
	assert_int(before).is_equal(CekihServer.Phase.PLAY)
	assert_int(s.phase).is_equal(CekihServer.Phase.DONE)
	assert_int(events.rounds_ended).is_equal(1)
	assert_float(events.ticks[-1]).is_equal(0.0)


func test_round_ends_after_the_last_card_of_the_limit_is_won() -> void:
	# Arrange
	var events := Log.new()
	var cfg := _config()
	cfg.card_limit = 3
	var s := _start(events, 1, 0, 0, cfg)

	# Act
	_win(s, events, 1)
	_win(s, events, 1)
	var after_two := s.phase
	_win(s, events, 1)

	# Assert: no 4th card; the round is over long before its 30 s.
	assert_int(after_two).is_equal(CekihServer.Phase.PLAY)
	assert_int(s.phase).is_equal(CekihServer.Phase.DONE)
	assert_int(events.rounds_ended).is_equal(1)
	assert_int(events.questions.size()).is_equal(3)
	assert_int(s.participant(1).correct).is_equal(3)


func test_wrong_presses_do_not_use_up_the_card_limit() -> void:
	# Arrange
	var events := Log.new()
	var cfg := _config()
	cfg.card_limit = 1
	var s := _start(events, 1, 0, 0, cfg)
	var q := events.last()
	_step_to(s, float(q["at"]) + 200.0)

	# Act: a wrong press is not a card answered.
	s.press(1, q["id"], _wrong_lane(events), 200.0)
	_step_to(s, float(q["at"]) + 200.0 + CLAIM_MS + REVEAL_MS + 1.0)

	# Assert
	assert_int(s.phase).is_equal(CekihServer.Phase.PLAY)


func test_card_limit_zero_means_only_the_timer_ends_the_round() -> void:
	# Arrange
	var events := Log.new()
	var cfg := _config()
	cfg.card_limit = 0
	var s := _start(events, 1, 0, 0, cfg)

	# Act
	for i in 5:
		_win(s, events, 1)

	# Assert
	assert_int(s.phase).is_equal(CekihServer.Phase.PLAY)
	assert_int(events.questions.size()).is_equal(6)


func test_press_after_the_round_ended_is_ignored() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_step_to(s, COUNTDOWN_MS + ROUND_MS + 1.0)

	# Act
	var taken := s.press(1, s.question_id(), events.last()["answer"], 300.0)

	# Assert
	assert_bool(taken).is_false()
	assert_array(events.results).is_empty()


func test_start_again_resets_scores_to_zero() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_win(s, events, 1)

	# Act
	s.start()

	# Assert
	assert_int(s.participant(1).score).is_zero()
	assert_int(s.participant(1).correct).is_zero()


# --- Scoring ----------------------------------------------------------------

func test_right_press_scores_ten_when_the_claim_window_closes() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	var q := events.last()
	var at: float = q["at"]
	_step_to(s, at + 300.0)

	# Act
	var taken := s.press(1, q["id"], q["answer"], 300.0)
	var results_in_window := events.results.size()
	_step_to(s, at + 300.0 + CLAIM_MS + 1.0)

	# Assert
	assert_bool(taken).is_true()
	assert_int(results_in_window).is_zero()
	assert_int(events.results.size()).is_equal(1)
	assert_int(events.results[0]["type"]).is_equal(CekihServer.Mark.CORRECT)
	assert_int(events.results[0]["score"]).is_equal(POINTS_CORRECT)
	assert_int(s.participant(1).correct).is_equal(1)


func test_wrong_press_takes_five_and_keeps_the_question() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	_win(s, events, 1)
	var q := events.last()

	# Act
	s.press(1, q["id"], _wrong_lane(events), 300.0)

	# Assert
	assert_int(events.results[-1]["type"]).is_equal(CekihServer.Mark.WRONG)
	assert_int(s.participant(1).score).is_equal(POINTS_CORRECT + POINTS_WRONG)
	assert_int(s.participant(1).wrong).is_equal(1)
	assert_int(s.question_id()).is_equal(q["id"])


func test_wrong_press_at_zero_stays_zero() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)

	# Act
	s.press(1, events.last()["id"], _wrong_lane(events), 300.0)

	# Assert
	assert_int(events.results[0]["score"]).is_zero()
	assert_int(s.participant(1).wrong).is_equal(1)


func test_player_can_answer_again_after_a_wrong_press() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	var q := events.last()
	var at: float = q["at"]
	_step_to(s, at + 300.0)
	s.press(1, q["id"], _wrong_lane(events), 300.0)

	# Act
	_step_to(s, at + 500.0)
	s.press(1, q["id"], q["answer"], 500.0)
	_step_to(s, at + 500.0 + CLAIM_MS + 1.0)

	# Assert: 0 - 5 stays 0, then + 10.
	assert_int(events.results.size()).is_equal(2)
	assert_int(events.results[1]["type"]).is_equal(CekihServer.Mark.CORRECT)
	assert_int(s.participant(1).score).is_equal(POINTS_CORRECT)


func test_next_question_is_dealt_when_the_reveal_ends() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	var q := events.last()
	var at: float = q["at"]
	var won_at := at + 300.0 + CLAIM_MS
	_step_to(s, at + 300.0)
	s.press(1, q["id"], q["answer"], 300.0)

	# Act
	_step_to(s, won_at + REVEAL_MS - 1.0)
	var during_reveal := events.questions.size()
	_step_to(s, won_at + REVEAL_MS + 1.0)

	# Assert
	assert_int(during_reveal).is_equal(1)
	assert_int(events.questions.size()).is_equal(2)
	assert_int(events.last()["id"]).is_not_equal(q["id"])


func test_press_for_an_old_question_is_ignored() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)
	var old := events.last()
	_win(s, events, 1)

	# Act
	var taken := s.press(2, old["id"], old["answer"], 300.0)

	# Assert
	assert_bool(taken).is_false()
	assert_int(s.participant(2).score).is_zero()
	assert_int(events.results.size()).is_equal(1)


# --- Who wins: claim window and reaction checks ------------------------------

func test_faster_reaction_wins_although_it_arrived_later() -> void:
	# Arrange: P2 (fast link) reacts in 440 ms, P1 (slow link) in 400 ms and
	# arrives 20 ms after P2, inside the claim window.
	var events := Log.new()
	var s := _start(events, 2)
	var q := events.last()
	var at: float = q["at"]

	# Act
	_step_to(s, at + 455.0)
	s.press(2, q["id"], q["answer"], 440.0)
	_step_to(s, at + 475.0)
	s.press(1, q["id"], q["answer"], 400.0)
	_step_to(s, at + 455.0 + CLAIM_MS + 1.0)

	# Assert
	assert_int(events.results.size()).is_equal(1)
	assert_int(events.results[0]["slot"]).is_equal(1)
	assert_int(s.participant(2).score).is_zero()


func test_right_press_after_the_claim_window_closed_is_ignored() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)
	var q := events.last()
	var at: float = q["at"]
	_step_to(s, at + 455.0)
	s.press(2, q["id"], q["answer"], 440.0)
	_step_to(s, at + 455.0 + CLAIM_MS + 1.0)

	# Act
	var taken := s.press(1, q["id"], q["answer"], 100.0)

	# Assert
	assert_bool(taken).is_false()
	assert_int(events.results.size()).is_equal(1)
	assert_int(events.results[0]["slot"]).is_equal(2)


func test_wrong_press_after_someone_won_still_counts() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)
	var q := events.last()
	var at: float = q["at"]
	_step_to(s, at + 300.0)
	s.press(1, q["id"], q["answer"], 300.0)
	_step_to(s, at + 300.0 + CLAIM_MS + 1.0)

	# Act: during the reveal.
	var right_taken := s.press(2, q["id"], q["answer"], 400.0)
	var wrong_taken := s.press(2, q["id"], _wrong_lane(events), 400.0)

	# Assert
	assert_bool(right_taken).is_false()
	assert_bool(wrong_taken).is_true()
	assert_int(events.results[-1]["type"]).is_equal(CekihServer.Mark.WRONG)
	assert_int(s.participant(2).wrong).is_equal(1)


func test_reaction_below_the_minimum_counts_as_the_minimum() -> void:
	# Arrange: both claims count as 100 ms, so the first in (P2) wins. Taken
	# at face value P1's 20 ms would have won.
	var events := Log.new()
	var s := _start(events, 2)
	var q := events.last()
	var at: float = q["at"]

	# Act
	_step_to(s, at + 150.0)
	s.press(2, q["id"], q["answer"], 90.0)
	_step_to(s, at + 160.0)
	s.press(1, q["id"], q["answer"], 20.0)
	_step_to(s, at + 150.0 + CLAIM_MS + 1.0)

	# Assert
	assert_int(events.results[0]["slot"]).is_equal(2)


func test_reaction_faster_than_the_lag_allows_is_raised() -> void:
	# Arrange: P1 claims 100 ms but the server saw 1000 ms, so it counts as
	# 1000 - 300 = 700. P2's 650 at 990 ms seen counts as 690 and wins.
	var events := Log.new()
	var s := _start(events, 2)
	var q := events.last()
	var at: float = q["at"]

	# Act
	_step_to(s, at + 990.0)
	s.press(2, q["id"], q["answer"], 650.0)
	_step_to(s, at + 1000.0)
	s.press(1, q["id"], q["answer"], 100.0)
	_step_to(s, at + 990.0 + CLAIM_MS + 1.0)

	# Assert
	assert_int(events.results[0]["slot"]).is_equal(2)


func test_reaction_longer_than_the_server_saw_is_cut() -> void:
	# Arrange: P1 reports 5000 ms at 500 ms seen: it counts as 500 and beats
	# P2's 505.
	var events := Log.new()
	var s := _start(events, 2)
	var q := events.last()
	var at: float = q["at"]

	# Act
	_step_to(s, at + 500.0)
	s.press(1, q["id"], q["answer"], 5000.0)
	_step_to(s, at + 510.0)
	s.press(2, q["id"], q["answer"], 505.0)
	_step_to(s, at + 500.0 + CLAIM_MS + 1.0)

	# Assert
	assert_int(events.results[0]["slot"]).is_equal(1)


func test_claim_open_when_time_runs_out_still_scores_without_a_new_deal() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 1)
	var q := events.last()
	var end_at := COUNTDOWN_MS + ROUND_MS
	_step_to(s, end_at - 50.0)

	# Act
	s.press(1, q["id"], q["answer"], end_at - 50.0 - float(q["at"]))
	_step_to(s, end_at + 200.0)

	# Assert
	assert_int(s.participant(1).score).is_equal(POINTS_CORRECT)
	assert_int(events.questions.size()).is_equal(1)
	assert_int(s.phase).is_equal(CekihServer.Phase.DONE)


func test_dropped_player_presses_are_ignored_and_score_is_kept() -> void:
	# Arrange
	var events := Log.new()
	var s := _start(events, 2)
	_win(s, events, 2)

	# Act
	s.drop(2)
	var taken := s.press(2, events.last()["id"], events.last()["answer"], 300.0)

	# Assert
	assert_bool(taken).is_false()
	assert_bool(s.participant(2).connected).is_false()
	assert_int(s.participant(2).score).is_equal(POINTS_CORRECT)


# --- Bots ---------------------------------------------------------------------

func test_bot_never_reacts_faster_than_its_minimum() -> void:
	# Arrange: a bot that would press after 100 ms, no spread, no mistakes,
	# no claim window so the result comes at the press.
	var cfg := _config()
	cfg.bot_reaction_ms = PackedFloat32Array([100.0, 100.0, 100.0])
	cfg.bot_reaction_spread = 0.0
	cfg.bot_mistake_chance = PackedFloat32Array([0.0, 0.0, 0.0])
	cfg.claim_window_ms = 0
	var events := Log.new()
	var s := _start(events, 0, 1, JAGO, cfg)
	var at: float = events.last()["at"]

	# Act
	_step_to(s, at + BOT_MIN_MS - 1.0)
	var before := events.results.size()
	_step_to(s, at + BOT_MIN_MS + 1.0)

	# Assert
	assert_int(before).is_zero()
	assert_int(events.results.size()).is_equal(1)
	assert_int(events.results[0]["type"]).is_equal(CekihServer.Mark.CORRECT)


func test_bot_that_always_errs_never_scores() -> void:
	# Arrange
	var cfg := _config()
	cfg.bot_mistake_chance = PackedFloat32Array([1.0, 1.0, 1.0])
	var events := Log.new()
	var s := _start(events, 0, 1, JAGO, cfg)

	# Act
	_step_to(s, COUNTDOWN_MS + ROUND_MS + 1.0)

	# Assert
	var bot := s.participant(1)
	assert_int(bot.correct).is_zero()
	assert_int(bot.wrong).is_greater(0)
	assert_int(bot.score).is_zero()


func test_harder_bot_levels_score_more_alone() -> void:
	# Arrange
	var scores: Array[int] = []

	# Act
	for level in [SANTAI, SEDANG, JAGO]:
		var events := Log.new()
		var s := _start(events, 0, 1, level)
		_step_to(s, COUNTDOWN_MS + ROUND_MS + 1.0)
		scores.append(s.participant(1).score)

	# Assert
	assert_int(scores[0]).is_greater(0)
	assert_int(scores[1]).is_greater(scores[0])
	assert_int(scores[2]).is_greater(scores[1])


func test_bot_stops_once_someone_else_wins_the_question() -> void:
	# Arrange: a bot that always presses wrong at 500 ms, inside the reveal
	# after the player wins at 300 ms. Its press must be called off.
	var cfg := _config()
	cfg.bot_reaction_spread = 0.0
	cfg.bot_mistake_chance = PackedFloat32Array([1.0, 1.0, 1.0])
	var events := Log.new()
	var s := _start(events, 1, 1, JAGO, cfg)
	var q := events.last()
	var at: float = q["at"]
	_step_to(s, at + 300.0)

	# Act
	s.press(1, q["id"], q["answer"], 300.0)
	_step_to(s, at + 300.0 + CLAIM_MS + REVEAL_MS - 1.0)

	# Assert: only the player's result, nothing from the bot.
	assert_int(events.results.size()).is_equal(1)
	assert_int(events.results[0]["slot"]).is_equal(1)


# --- The field ----------------------------------------------------------------

func test_field_is_capped_at_max_players() -> void:
	# Act
	var s := CekihServer.with_field(_config(), 4, 7, SEDANG, _rng())

	# Assert
	assert_int(s.participants.size()).is_equal(8)
	assert_str(s.participant(1).label).is_equal("P1")
	assert_str(s.participant(4).label).is_equal("P4")
	assert_str(s.participant(5).label).is_equal("BOT 1")
	assert_str(s.participant(8).label).is_equal("BOT 4")
	assert_bool(s.participant(8).is_bot()).is_true()


func test_match_without_bot_setup_is_the_player_alone() -> void:
	# Act
	var s := CekihServer.for_match(_config(), null, null, _rng())

	# Assert
	assert_int(s.participants.size()).is_equal(1)
	assert_str(s.participant(1).label).is_equal("P1")
	assert_bool(s.participant(1).is_bot()).is_false()
