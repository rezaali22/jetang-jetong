## The CEKIH round's authority: it deals the questions, decides right and
## wrong, keeps the scores and the clock, and runs the bots. Screens only
## send presses ([method press]) and draw what it announces through its
## signals, which carry the spec's events (round_start, question, result,
## tick, round_end). Today it runs on the phone for Main Sendiri and Lawan
## Bot; an online server takes its place behind the same events later.
## Implements "Spesifikasi Implementasi CEKIH" (2026-12-08): State machine
## ronde, Jaringan dan input, Bot, Kasus khusus.
##
## Plain logic (no nodes): the owner calls [method advance] every frame;
## time is server time in ms, moved only by [method advance], so tests can
## step it exactly.
##
## States (Phase), and what moves them:
##   IDLE      -> COUNTDOWN  start()
##   COUNTDOWN -> PLAY       countdown over: round_started, first question
##   PLAY: a question is open. A right press opens the claim window; when it
##         closes the fastest claim scores (result CORRECT), the circle
##         shows for the reveal time, then the next question is dealt.
##         A wrong press scores at once (result WRONG); the question stays.
##   PLAY      -> DONE       time is up, from any point (a pending claim is
##                           still scored): round_ended, presses ignored.
##
## Example:
##   var server := CekihServer.for_match(cfg, bots, bot_setup, rng)
##   server.question_dealt.connect(_on_question)
##   server.result.connect(_on_result)
##   server.start()
##   server.advance(delta)                              # every frame
##   server.press(1, question_id, lane, reaction_ms)    # the player's press
class_name CekihServer
extends RefCounted

enum Phase { IDLE, COUNTDOWN, PLAY, DONE }
enum Kind { HUMAN, BOT }
enum Mark { CORRECT, WRONG }

## The 3-2-1 begins: [param count_from] steps of [param step_ms] each.
signal countdown_started(count_from: int, step_ms: float)
## round_start: who plays (Array of [CekihServer.Participant]) and when.
signal round_started(participants: Array, start_at_ms: float)
## question: the new cards (Array of [CekihRules.Card]), never the answer.
signal question_dealt(question_id: int, cards: Array, dealt_at_ms: float)
## result: [param slot] pressed [param lane]; [param score] is their score now.
signal result(type: Mark, lane: int, slot: int, score: int, question_id: int)
## tick: time left, every [member CekihConfig.tick_ms].
signal ticked(time_left_ms: float)
## round_end: final scores and right/wrong counts (Array of Participant).
signal round_ended(participants: Array)

## A long frame (the app was in the background) counts as this much at most.
const MAX_STEP := 0.1


## One player in the round, a person or a bot. Owned by the server: screens
## read it, never change it.
class Participant:
	extends RefCounted

	## 1..8: the score board's place and the player's colour.
	var slot: int
	var kind: Kind
	## "P1".."P8" or "BOT 1".."BOT 7".
	var label: String
	## For bots: their number (1 for "BOT 1"); 0 for people.
	var bot_number: int = 0
	## For bots: the difficulty index (see [method CekihConfig.level_of]).
	var bot_level: int = 0
	var score: int = 0
	var correct: int = 0
	var wrong: int = 0
	## False once the player dropped out: the board keeps their last score.
	var connected: bool = true

	static func human(p_slot: int) -> Participant:
		var p := Participant.new()
		p.slot = p_slot
		p.kind = Kind.HUMAN
		p.label = "P%d" % p_slot
		return p

	static func bot(p_slot: int, number: int, level: int) -> Participant:
		var p := Participant.new()
		p.slot = p_slot
		p.kind = Kind.BOT
		p.label = "BOT %d" % number
		p.bot_number = number
		p.bot_level = level
		return p

	func is_bot() -> bool:
		return kind == Kind.BOT


var config: CekihConfig
var phase: Phase = Phase.IDLE
## Everyone in the round, by slot. Fixed before the round starts.
var participants: Array[Participant] = []
## Server time in ms.
var now_ms: float = 0.0

var _rng: RandomNumberGenerator
var _question: CekihRules.Question
var _next_id: int = 1
var _count_end: float = 0.0
var _end_at: float = INF
var _next_tick: float = INF
## True once the open question was won: right presses are ignored until the
## next deal, wrong ones still count.
var _answered: bool = false
var _reveal_until: float = INF
var _claim_until: float = INF
## Right presses waiting for the claim window: Vector2(slot, reaction ms).
var _claims: Array[Vector2] = []
## When each participant's bot presses next (INF: no press planned).
var _bot_at: PackedFloat64Array = PackedFloat64Array()


## [param p_participants] is who plays, fixed for the round (nobody joins
## mid-game). [param rng] is injectable for tests.
func _init(p_config: CekihConfig, p_participants: Array[Participant], rng: RandomNumberGenerator = null) -> void:
	config = p_config
	participants = p_participants
	_rng = rng if rng else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	_bot_at.resize(participants.size())
	_bot_at.fill(INF)


## The usual field: the player as P1, plus [member CekihConfig.bot_count]
## bots at the Lawan Bot difficulty when [param bot_setup] is set (null for
## Main Sendiri).
static func for_match(p_config: CekihConfig, bots: BotConfig, bot_setup: BotMatchSetup,
		rng: RandomNumberGenerator = null) -> CekihServer:
	if bot_setup == null:
		return with_field(p_config, 1, 0, 0, rng)
	return with_field(p_config, 1, p_config.bot_count, p_config.level_of(bots, bot_setup.difficulty), rng)


## [param humans] people (P1, P2, ...) then [param bot_count] bots (BOT 1,
## BOT 2, ...) at difficulty index [param bot_level], in slot order, up to
## [member CekihConfig.max_players] in all.
static func with_field(p_config: CekihConfig, humans: int, bot_count: int, bot_level: int,
		rng: RandomNumberGenerator = null) -> CekihServer:
	var field: Array[Participant] = []
	for i in humans:
		if field.size() < p_config.max_players:
			field.append(Participant.human(field.size() + 1))
	for n in bot_count:
		if field.size() < p_config.max_players:
			field.append(Participant.bot(field.size() + 1, n + 1, bot_level))
	return CekihServer.new(p_config, field, rng)


## Starts (or restarts) the round at the 3-2-1. Scores start at 0.
func start() -> void:
	for p in participants:
		p.score = 0
		p.correct = 0
		p.wrong = 0
	_question = null
	_answered = false
	_claims.clear()
	_claim_until = INF
	_reveal_until = INF
	_end_at = INF
	_next_tick = INF
	_bot_at.fill(INF)
	phase = Phase.COUNTDOWN
	var step_ms := config.count_step_seconds * 1000.0
	_count_end = now_ms + config.countdown_from * step_ms
	countdown_started.emit(config.countdown_from, step_ms)
	if config.countdown_from <= 0:
		_begin_play()


## Moves server time on by [param delta] seconds and runs everything that
## falls due on the way, in time order.
func advance(delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.DONE:
		return
	var target := now_ms + clampf(delta, 0.0, MAX_STEP) * 1000.0
	if phase == Phase.COUNTDOWN:
		if target < _count_end:
			now_ms = target
			return
		now_ms = _count_end
		_begin_play()
	while phase == Phase.PLAY:
		now_ms = minf(target, _next_event())
		_run_due()
		if now_ms >= target:
			break
	now_ms = maxf(now_ms, target)


## A press: [param slot] chose [param lane] on question [param question_id],
## [param reaction_ms] after the cards showed on their screen. Returns false
## when it is ignored (not playing, an old question, a dropped player, a
## right press after the question was won).
func press(slot: int, question_id: int, lane: int, reaction_ms: float) -> bool:
	if phase != Phase.PLAY or _question == null or question_id != _question.id:
		return false
	if lane < 0 or lane >= CekihRules.LANES:
		return false
	var p := participant(slot)
	if p == null or not p.connected:
		return false
	if lane != _question.answer:
		p.score = CekihRules.add_score(p.score, config.points_wrong, config.score_min)
		p.wrong += 1
		result.emit(Mark.WRONG, lane, slot, p.score, question_id)
		return true
	if _answered:
		return false
	for c in _claims:
		if int(c.x) == slot:
			return false
	_claims.append(Vector2(slot, _checked_reaction(reaction_ms)))
	if _claim_until == INF:
		_claim_until = now_ms + config.claim_window_ms
	if config.claim_window_ms <= 0:
		_resolve_claims()
	return true


## The player in [param slot] dropped out: their presses stop counting, their
## board stays with the last score, and they cannot come back this round.
func drop(slot: int) -> void:
	var p := participant(slot)
	if p == null:
		return
	p.connected = false
	_bot_at[participants.find(p)] = INF


## The participant in [param slot], or null.
func participant(slot: int) -> Participant:
	for p in participants:
		if p.slot == slot:
			return p
	return null


## Ms of play left (the whole round before it starts, 0 after).
func time_left_ms() -> float:
	match phase:
		Phase.PLAY:
			return maxf(0.0, _end_at - now_ms)
		Phase.DONE:
			return 0.0
	return config.round_seconds * 1000.0


## The id of the open question (0 before the first deal).
func question_id() -> int:
	return _question.id if _question else 0


func _begin_play() -> void:
	phase = Phase.PLAY
	var round_ms := config.round_seconds * 1000.0
	_end_at = now_ms + round_ms
	_next_tick = now_ms + config.tick_ms
	round_started.emit(participants, now_ms)
	ticked.emit(round_ms)
	_deal()


## Cards won so far this round, by anyone.
func cards_won() -> int:
	var n := 0
	for p in participants:
		n += p.correct
	return n


func _next_event() -> float:
	var t := minf(_end_at, minf(_claim_until, minf(_reveal_until, _next_tick)))
	for at in _bot_at:
		t = minf(t, at)
	return t


func _run_due() -> void:
	if now_ms >= _end_at:
		_finish()
		return
	if now_ms >= _claim_until:
		_resolve_claims()
	if now_ms >= _reveal_until:
		_reveal_until = INF
		if config.card_limit > 0 and cards_won() >= config.card_limit:
			_finish()
			return
		_deal()
	for i in _bot_at.size():
		if _bot_at[i] <= now_ms:
			_bot_at[i] = INF
			_bot_press(i)
	if now_ms >= _next_tick:
		ticked.emit(time_left_ms())
		_next_tick += config.tick_ms


func _deal() -> void:
	_question = CekihRules.deal(_rng, _next_id, _question, now_ms)
	_next_id += 1
	_answered = false
	_claims.clear()
	_claim_until = INF
	question_dealt.emit(_question.id, _question.cards, now_ms)
	for i in participants.size():
		if participants[i].is_bot() and participants[i].connected:
			_plan_bot(i)


## Scores the fastest right press in the claim window (ties: the first in).
func _resolve_claims() -> void:
	_claim_until = INF
	if _claims.is_empty():
		return
	var best := _claims[0]
	for c in _claims:
		if c.y < best.y:
			best = c
	_claims.clear()
	var p := participant(int(best.x))
	p.score = CekihRules.add_score(p.score, config.points_correct, config.score_min)
	p.correct += 1
	_answered = true
	_bot_at.fill(INF)
	result.emit(Mark.CORRECT, _question.answer, p.slot, p.score, _question.id)
	_reveal_until = now_ms + config.correct_reveal_seconds * 1000.0


func _finish() -> void:
	# A right press that came in before the end still scores.
	if not _claims.is_empty():
		_resolve_claims()
	phase = Phase.DONE
	_reveal_until = INF
	_bot_at.fill(INF)
	ticked.emit(0.0)
	round_ended.emit(participants)


## The reaction time to judge by: never below the minimum, never longer than
## the server saw, never shorter than the server saw minus the allowed lag.
func _checked_reaction(reported: float) -> float:
	var seen := now_ms - _question.dealt_at_ms
	var lo := maxf(config.min_reaction_ms, seen - config.max_lag_ms)
	return clampf(reported, lo, maxf(lo, seen))


func _plan_bot(i: int) -> void:
	var level := participants[i].bot_level
	var spread := config.bot_reaction_spread
	var wait := config.bot_mean_ms(level) * (1.0 + _rng.randf_range(-spread, spread))
	_bot_at[i] = now_ms + maxf(config.bot_min_reaction_ms, wait)


func _bot_press(i: int) -> void:
	var p := participants[i]
	var lane := _question.answer
	if _rng.randf() < config.bot_mistake(p.bot_level):
		lane = (lane + _rng.randi_range(1, CekihRules.LANES - 1)) % CekihRules.LANES
	press(p.slot, _question.id, lane, now_ms - _question.dealt_at_ms)
	if lane != _question.answer and phase == Phase.PLAY:
		_plan_bot(i)
