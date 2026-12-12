## The TOTEM round's authority: every seat unloads the same 50-container
## totem from the bottom by pressing the bottom container's colour. Right:
## the container goes and the totem drops a level. Wrong: the seat's buttons
## lock for [member TotemConfig.stun_seconds]. The last container records the
## seat's finish time. The round ends when the time is up, or once everyone
## has finished and [member TotemConfig.finish_gag_seconds] has passed.
## Ranking: finishers by time, then fewest containers left, then fewest
## misses; exactly equal results share a place ([TotemRules]).
## From the prototype's local host (artifact "Totem – Jetang Jetong").
##
## Plain logic (no nodes): the owner calls [method advance] every frame;
## time is round time in ms, moved only by [method advance], so tests can
## step it exactly. Screens only send presses ([method press]) and draw what
## the signals announce.
##
## States:
##   IDLE -> COUNTDOWN (start) -> PLAY (countdown over) -> DONE (time up, or
##   everyone finished plus the gag); presses count only in PLAY.
##
## Example:
##   var server := TotemServer.for_match(cfg, bots, bot_setup, rng)
##   server.hit.connect(_on_hit)
##   server.start()
##   server.advance(delta)          # every frame
##   server.press(1, color)         # the player's press
class_name TotemServer
extends RefCounted

enum Phase { IDLE, COUNTDOWN, PLAY, DONE }
enum Kind { HUMAN, BOT }

## The 3-2-1 begins: [param count_from] steps of [param step_ms] each.
signal countdown_started(count_from: int, step_ms: float)
## Play begins (Array of [TotemServer.Seat]).
signal round_started(seats: Array)
## [param slot] pressed the right [param color]; [param left] containers remain.
signal hit(slot: int, color: int, left: int)
## [param slot] pressed a wrong [param color] and is locked until [param until_ms].
signal missed(slot: int, color: int, until_ms: float)
## [param slot] cleared its totem at [param finish_ms] into play.
signal finished(slot: int, finish_ms: float)
## The round is over: the seats ranked (Array of [TotemServer.Seat], best first).
signal round_ended(standings: Array)

## A long frame (the app was in the background) counts as this much at most.
const MAX_STEP := 0.1


## One seat in the round, a person or a bot. Owned by the server: screens
## read it, never change it.
class Seat:
	extends RefCounted

	## 1..8: the seat's lane, from the left, and its colour.
	var slot: int
	var kind: Kind
	## "P1" or "BOT P2" (the prototype's names).
	var label: String
	## For bots: the difficulty index (see [method TotemConfig.level_of]).
	var bot_level: int = 0
	## Containers unloaded so far (the bottom one is colors[cleared]).
	var cleared: int = 0
	var misses: int = 0
	## Round ms until which presses are ignored after a miss.
	var stun_until: float = -INF
	## Round ms of the last counted press (for the chord window).
	var last_press: float = -INF
	## Round ms the totem was cleared, or -1.
	var finish_ms: float = -1.0
	## 1 = winner; set when the round ends.
	var rank: int = 0

	static func human(p_slot: int) -> Seat:
		var s := Seat.new()
		s.slot = p_slot
		s.kind = Kind.HUMAN
		s.label = "P%d" % p_slot
		return s

	static func bot(p_slot: int, level: int) -> Seat:
		var s := Seat.new()
		s.slot = p_slot
		s.kind = Kind.BOT
		s.label = "BOT P%d" % p_slot
		s.bot_level = level
		return s

	func is_bot() -> bool:
		return kind == Kind.BOT

	func is_finished() -> bool:
		return finish_ms >= 0.0

	## The result [TotemRules.compare] ranks by.
	func result(total: int) -> Vector3i:
		return Vector3i(int(round(finish_ms)) if is_finished() else -1, total - cleared, misses)


var config: TotemConfig
var phase: Phase = Phase.IDLE
## Everyone in the round, by slot. Fixed before the round starts.
var seats: Array[Seat] = []
## The colour order, bottom first, the same for every seat.
var colors: PackedByteArray
## Round time in ms: 0 when play starts, negative during the countdown.
var now_ms: float = 0.0
## The seed the colours and the backdrop come from.
var round_seed: int = 0

var _rng: RandomNumberGenerator
## When each seat's bot presses next (INF: not a bot, or done).
var _bot_at: PackedFloat64Array = PackedFloat64Array()
var _end_at: float = INF


## [param p_seats] is who plays, fixed for the round. [param rng] is
## injectable for tests; it also picks the colours.
func _init(p_config: TotemConfig, p_seats: Array[Seat], rng: RandomNumberGenerator = null) -> void:
	config = p_config
	seats = p_seats
	_rng = rng if rng else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	round_seed = _rng.randi()
	_bot_at.resize(seats.size())
	_bot_at.fill(INF)


## A single-device field, the player as P1. Lawan Bot ([param bot_setup]
## set): [member TotemConfig.bot_count] bots (one) at the picked difficulty.
## Main Sendiri (null): the player alone, plus any bots in
## [member TotemConfig.simulation_levels] (none by default).
static func for_match(p_config: TotemConfig, bots: BotConfig, bot_setup: BotMatchSetup,
		rng: RandomNumberGenerator = null) -> TotemServer:
	var levels := PackedInt32Array()
	if bot_setup == null:
		levels = p_config.simulation_levels
	else:
		var level := p_config.level_of(bots, bot_setup.difficulty)
		for i in p_config.bot_count:
			levels.append(level)
	return with_field(p_config, 1, levels, rng)


## [param humans] people (P1, P2, ...) then one bot per entry of
## [param bot_levels] (difficulty indices), up to
## [member TotemConfig.max_players] in all.
static func with_field(p_config: TotemConfig, humans: int, bot_levels: PackedInt32Array,
		rng: RandomNumberGenerator = null) -> TotemServer:
	var field: Array[Seat] = []
	for i in humans:
		if field.size() < p_config.max_players:
			field.append(Seat.human(field.size() + 1))
	for level in bot_levels:
		if field.size() < p_config.max_players:
			field.append(Seat.bot(field.size() + 1, level))
	return TotemServer.new(p_config, field, rng)


## Starts (or restarts) the round at the 3-2-1, with a new colour order.
func start() -> void:
	colors = TotemRules.make_colors(_rng, config.totem_blocks, config.max_color_run)
	for s in seats:
		s.cleared = 0
		s.misses = 0
		s.stun_until = -INF
		s.last_press = -INF
		s.finish_ms = -1.0
		s.rank = 0
	_bot_at.fill(INF)
	_end_at = INF
	phase = Phase.COUNTDOWN
	var step_ms := config.count_step_seconds * 1000.0
	now_ms = -config.countdown_from * step_ms
	countdown_started.emit(config.countdown_from, step_ms)
	if config.countdown_from <= 0:
		_begin_play()


## Moves round time on by [param delta] seconds and runs the bots' presses
## that fall due on the way, in time order.
func advance(delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.DONE:
		return
	var target := now_ms + clampf(delta, 0.0, MAX_STEP) * 1000.0
	if phase == Phase.COUNTDOWN:
		if target < 0.0:
			now_ms = target
			return
		now_ms = 0.0
		_begin_play()
	while phase == Phase.PLAY:
		var next := _end_at
		var who := -1
		for i in _bot_at.size():
			if _bot_at[i] < next:
				next = _bot_at[i]
				who = i
		if next > target:
			now_ms = target
			break
		now_ms = next
		if who < 0:
			_finish()
		else:
			_bot_press(who)


## A press by [param slot] of lane [param color] (0 red, 1 blue, 2 green)
## at the current round time. Returns true when it counted, right or wrong;
## false when ignored (not playing, finished, locked, or inside the chord
## window of the seat's last press).
func press(slot: int, color: int) -> bool:
	var s := seat(slot)
	if s == null or phase != Phase.PLAY or color < 0 or color >= TotemRules.LANES:
		return false
	return _press(s, color)


## The seat in [param slot], or null.
func seat(slot: int) -> Seat:
	for s in seats:
		if s.slot == slot:
			return s
	return null


## Ms of play left (the whole round before it starts, 0 after).
func time_left_ms() -> float:
	match phase:
		Phase.PLAY:
			return maxf(0.0, config.round_seconds * 1000.0 - now_ms)
		Phase.DONE:
			return maxf(0.0, config.round_seconds * 1000.0 - minf(now_ms, config.round_seconds * 1000.0))
	return config.round_seconds * 1000.0


## The colour seat [param s] must press now, or -1 once it is done.
func bottom_color(s: Seat) -> int:
	return colors[s.cleared] if s.cleared < colors.size() else -1


## Containers seat [param s] still has to unload.
func left_of(s: Seat) -> int:
	return colors.size() - s.cleared


## The seats ranked, best first (equal results keep slot order).
func standings() -> Array[Seat]:
	var results: Array[Vector3i] = []
	for s in seats:
		results.append(s.result(colors.size()))
	var r := TotemRules.ranks(results)
	for i in seats.size():
		seats[i].rank = r[i]
	var out: Array[Seat] = []
	out.assign(seats)
	out.sort_custom(func(a: Seat, b: Seat) -> bool: return a.rank < b.rank or (a.rank == b.rank and a.slot < b.slot))
	return out


func _begin_play() -> void:
	phase = Phase.PLAY
	_end_at = config.round_seconds * 1000.0
	for i in seats.size():
		if seats[i].is_bot():
			_bot_at[i] = _gap(seats[i])
	round_started.emit(seats)


func _press(s: Seat, color: int) -> bool:
	var tm := now_ms
	if s.is_finished() or tm < s.stun_until or tm >= config.round_seconds * 1000.0:
		return false
	if tm - s.last_press < config.chord_window_ms:
		return false
	s.last_press = tm
	if color == colors[s.cleared]:
		s.cleared += 1
		hit.emit(s.slot, color, left_of(s))
		if s.cleared >= colors.size():
			s.finish_ms = roundf(tm)
			finished.emit(s.slot, s.finish_ms)
			_bot_at[seats.find(s)] = INF
			_check_all_done()
	else:
		s.misses += 1
		s.stun_until = tm + config.stun_seconds * 1000.0
		missed.emit(s.slot, color, s.stun_until)
	return true


## Everyone done: the round runs on for the finish gag, then ends.
func _check_all_done() -> void:
	for s in seats:
		if not s.is_finished():
			return
	_end_at = minf(_end_at, now_ms + config.finish_gag_seconds * 1000.0)


func _bot_press(i: int) -> void:
	var s := seats[i]
	var tm := now_ms
	if tm < s.stun_until:
		_bot_at[i] = s.stun_until + _gap(s) * 0.5
		return
	var right := bottom_color(s)
	var c := right
	if _rng.randf() < config.miss_of(s.bot_level):
		c = (right + _rng.randi_range(1, TotemRules.LANES - 1)) % TotemRules.LANES
	# The chord window never holds a bot back: its gaps are far longer.
	s.last_press = -INF
	_press(s, c)
	if s.is_finished():
		_bot_at[i] = INF
	elif s.stun_until > tm:
		_bot_at[i] = s.stun_until + _gap(s) * 0.5
	else:
		_bot_at[i] = tm + _gap(s)


## Ms until a bot's next press: 1 / its rate, ± the jitter.
func _gap(s: Seat) -> float:
	var j := config.bot_jitter
	return 1000.0 / config.rate_of(s.bot_level) * (1.0 + _rng.randf_range(-j, j))


func _finish() -> void:
	phase = Phase.DONE
	now_ms = minf(now_ms, _end_at)
	_bot_at.fill(INF)
	round_ended.emit(standings())
