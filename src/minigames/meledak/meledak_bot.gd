## How MELEDAK bots choose, from the approved prototype's danger(), bfs() and
## botDir(): flee when standing where fire will come, drop dynamite when an
## opponent is in line or a crate is next to it (only with a way out), else
## walk to an item, an opponent or a crate, and now and then stand still.
## Never steps onto a tile that will be burning when it gets there.
## Bots play only in Lawan Bot; the level picked there sets
## [member MeledakArenaState.bot_difficulty].
##
## Every random choice uses the state's [RandomNumberGenerator], so bots
## play the same for the same seed. Difficulty: [member MeledakArenaState.bot_difficulty]
## picks from the arrays in [MeledakConfig].
##
## Example:
##   var bot := MeledakBot.new(state)
##   var dir := bot.decide(state.player(3), state.config.tick_seconds())
class_name MeledakBot
extends RefCounted

## The state, held weakly: the state owns its bot, and a strong link back
## would be a reference cycle (never freed).
var state: MeledakArenaState:
	get:
		return _state_ref.get_ref() as MeledakArenaState

var _state_ref: WeakRef


func _init(p_state: MeledakArenaState) -> void:
	_state_ref = weakref(p_state)


## Which way [param p] should step now (zero: stay). May drop dynamite.
func decide(p: MeledakArenaState.Player, dt: float) -> Vector2i:
	var cfg := state.config
	var diff := state.bot_difficulty
	var danger := state.danger()
	var here := state.key(p.cell)
	if danger.has(here) and danger[here] <= MeledakConfig.pick(cfg.bot_notice_seconds, diff, MeledakArenaState.FAR):
		p.wait = 0.0
		return bfs(p, danger, func(c: Vector2i, _n: int) -> bool: return not danger.has(state.key(c)), cfg.bot_flee_steps)
	if p.wait > 0.0:
		p.wait -= dt
		return Vector2i.ZERO
	if state.phase == MeledakArenaState.Phase.PLAY and state.bombs_of(p.index) < p.max_bombs:
		var want := (_enemy_in_line(p) and state.rng.randf() < MeledakConfig.pick(cfg.bot_enemy_bomb_chance, diff, 0.75)) \
			or (_crate_next_to(p.cell) and state.rng.randf() < MeledakConfig.pick(cfg.bot_crate_bomb_chance, diff, 0.55))
		if want:
			var with_bomb := danger_map(state, p.cell, cfg.fuse_seconds, p.blast_range)
			var escape := bfs(p, with_bomb, func(c: Vector2i, _n: int) -> bool: return not with_bomb.has(state.key(c)), cfg.bot_escape_steps)
			if escape != Vector2i.ZERO and state.place_bomb(p.index):
				return escape
	var hunt := state.rng.randf() < MeledakConfig.pick(cfg.bot_hunt_chance, diff, 0.5)
	# The search looks at every tile it reaches: what it wants is marked on
	# tile masks first, so each look is a lookup (same answers, same dice).
	var s := state
	var cols := s.cols
	var items := _item_mask()
	var foes := _foe_mask(p) if hunt else PackedByteArray()
	var crates := s.crate_mask()
	var rng := s.rng
	var item_steps := cfg.bot_item_steps
	var d := bfs(p, danger, func(c: Vector2i, n: int) -> bool:
		var k := c.x + c.y * cols
		if danger.has(k):
			return false
		if items[k] == 1 and n <= item_steps:
			return true
		if hunt and foes[k] == 1:
			return true
		return crates[k] == 1 and rng.randf() < 0.3, cfg.bot_search_steps)
	if d != Vector2i.ZERO:
		return d
	if state.rng.randf() < MeledakConfig.pick(cfg.bot_idle_chance, diff, 0.3):
		p.wait = state.rng.randf_range(cfg.bot_idle_min_seconds, cfg.bot_idle_max_seconds)
		return Vector2i.ZERO
	var ok: Array[Vector2i] = []
	for dir in MeledakArenaState.DIRS:
		var c := p.cell + dir
		if state.walkable(c) and not danger.has(state.key(c)):
			ok.append(dir)
	return ok[state.rng.randi_range(0, ok.size() - 1)] if not ok.is_empty() else Vector2i.ZERO


## The bot reached a tile: its reaction delay before the next decision.
func arrived(p: MeledakArenaState.Player) -> void:
	var r := MeledakConfig.pick(state.config.bot_reaction_seconds, state.bot_difficulty, 0.0)
	if r > 0.0:
		p.wait = maxf(p.wait, r)


## When each tile will burn, in seconds from now (key -> seconds; 0 = burning
## now or a pillar about to land). Chains are followed: dynamite in an
## earlier blast goes off with it. With [param extra_at] (and
## [param extra_fuse], [param extra_range]) a stick not yet placed is counted.
static func danger_map(s: MeledakArenaState, extra_at: Vector2i = Vector2i(-1, -1),
		extra_fuse: float = 0.0, extra_range: int = 0) -> Dictionary:
	var list: Array = []
	for b: MeledakArenaState.Bomb in s.bombs:
		list.append([b.cell, b.fuse, b.blast_range])
	if extra_at.x >= 0:
		list.append([extra_at, extra_fuse, extra_range])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var covers: Array = []
	for e: Array in list:
		covers.append(s.blast_tiles(e[0], e[2]))
	for i in list.size():
		for j in range(i + 1, list.size()):
			if (covers[i] as Array).has(list[j][0]):
				list[j][1] = minf(list[j][1], list[i][1])
	var d := {}
	for i in list.size():
		var t: float = list[i][1]
		for c: Vector2i in covers[i]:
			var k := s.key(c)
			d[k] = minf(d.get(k, MeledakArenaState.FAR), t)
	var spread := s.config.spread_seconds_per_tile
	for blast: MeledakArenaState.Blast in s.blasts:
		for cl: MeledakArenaState.Cell in blast.cells:
			if blast.age - cl.dist * spread < s.config.lethal_seconds + 0.05:
				d[s.key(cl.cell)] = 0.0
	for f: MeledakArenaState.Falling in s.falling:
		d[s.key(f.cell)] = 0.0
	for c: Vector2i in s.upcoming_pillars(s.config.pillar_warning_count):
		d[s.key(c)] = 0.0
	return d


## Breadth-first from [param p]'s tile to the first tile where
## [param goal](cell, steps) is true, at most [param max_steps] away.
## Tiles that would be burning when the bot arrives are not entered.
## Returns the first step's direction (zero: none found).
@warning_ignore("integer_division")
func bfs(p: MeledakArenaState.Player, danger: Dictionary, goal: Callable, max_steps: int) -> Vector2i:
	var s := state
	var cols := s.cols
	var rows := s.rows
	var after := s.config.bot_arrive_margin_after
	var before := s.config.bot_arrive_margin_before
	var walk := s.walk_mask()
	var seen := PackedByteArray()
	seen.resize(walk.size())
	var start := s.key(p.cell)
	seen[start] = 1
	# The queue as parallel arrays: tile key, steps from the start, and the
	# index in DIRS of the first step taken to get there.
	var keys := PackedInt32Array([start])
	var steps := PackedInt32Array([0])
	var first := PackedInt32Array([-1])
	var head := 0
	while head < keys.size():
		var at := Vector2i(keys[head] % cols, keys[head] / cols)
		var n := steps[head]
		var f := first[head]
		head += 1
		if n > 0 and goal.call(at, n):
			return MeledakArenaState.DIRS[f]
		if n >= max_steps:
			continue
		var arrive := float(n + 1) / p.speed
		for di in 4:
			var c: Vector2i = at + MeledakArenaState.DIRS[di]
			if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows:
				continue
			var k := c.x + c.y * cols
			if seen[k] == 1 or walk[k] == 0:
				continue
			var t: float = danger.get(k, INF)
			if t < arrive + after and t > arrive - before:
				continue
			seen[k] = 1
			keys.append(k)
			steps.append(n + 1)
			first.append(di if n == 0 else f)
	return Vector2i.ZERO


func _enemy_in_line(p: MeledakArenaState.Player) -> bool:
	for d in MeledakArenaState.DIRS:
		for k in range(1, p.blast_range + 1):
			var c := p.cell + d * k
			if state.tile_at(c) != MeledakArenaState.Tile.EMPTY:
				break
			for q: MeledakArenaState.Player in state.players:
				if q != p and q.alive and q.invulnerable <= 0.0 and q.tile() == c:
					return true
			for g: MeledakArenaState.Ghost in state.ghosts:
				if g.active() and g.tile() == c:
					return true
	return false


func _crate_next_to(c: Vector2i) -> bool:
	for d in MeledakArenaState.DIRS:
		if state.tile_at(c + d) == MeledakArenaState.Tile.CRATE:
			return true
	return false


## 1 on every tile that has an item.
func _item_mask() -> PackedByteArray:
	var s := state
	var m := PackedByteArray()
	m.resize(s.cols * s.rows)
	for it: MeledakArenaState.ItemDrop in s.items:
		m[s.key(it.cell)] = 1
	return m


## 1 on every tile at most one step from an opponent of [param p] still in
## play (a ghost counts: the dev demo lets a bot play Main Sendiri as P1).
func _foe_mask(p: MeledakArenaState.Player) -> PackedByteArray:
	var s := state
	var m := PackedByteArray()
	m.resize(s.cols * s.rows)
	var at: Array[Vector2i] = []
	for q: MeledakArenaState.Player in s.players:
		if q != p and q.alive:
			at.append(q.tile())
	for g: MeledakArenaState.Ghost in s.ghosts:
		if g.alive:
			at.append(g.tile())
	for t in at:
		if s.in_bounds(t):
			m[s.key(t)] = 1
		for d in MeledakArenaState.DIRS:
			if s.in_bounds(t + d):
				m[s.key(t + d)] = 1
	return m
