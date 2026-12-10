## The MELEDAK round as pure data: the grid, the players, dynamite, blasts,
## crates breaking, items, falling pillars, the score and the clock. No
## nodes and no drawing; screens read the fields and play effects from the
## signals. Rules and numbers are the approved prototype's ([MeledakConfig]).
##
## It only moves in fixed steps ([method step], [member MeledakConfig.ticks_per_second]),
## and every random choice (crates, items, bots, respawn spots) comes from
## one [RandomNumberGenerator] seeded per round, so the same seed and the
## same inputs give the same round on every device (for online play later).
##
## Players are indices 0..n-1 (index 0 is P1). Humans are driven by a
## [MeledakInput] each; bots by [MeledakBot].
##
## Example:
##   var state := MeledakArenaState.new(cfg, seed, [true, false, false])
##   state.exploded.connect(func(cells, owner, center): print(cells.size()))
##   var inputs := [MeledakInput.new(), null, null]
##   for i in 60:
##       state.step(inputs)
class_name MeledakArenaState
extends RefCounted

## The 3-2-1 (walking allowed), the round, then done.
enum Phase { WARMUP, PLAY, DONE }
enum Tile { EMPTY = 0, WALL = 1, PILLAR = 2, CRATE = 3 }
enum Item { FIRE, BOMB, SHOE }

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
## The prototype counts any key under this as "nothing there".
const FAR := 99.0

## The phase changed (WARMUP -> PLAY at GO!, PLAY -> DONE at TIME UP!).
signal phase_changed(phase: Phase)
## Dynamite placed.
signal bomb_placed(bomb: Bomb)
## A stick went off: [param cells] are its [Cell]s (centre first), [param owner] the player index.
signal exploded(cells: Array, owner: int, center: Vector2i)
## A crate starts breaking at (c, r) after [param delay] (the fire reaching it).
signal crate_hit(cell: Vector2i, delay: float)
## A crate finished breaking (now empty).
signal crate_broken(cell: Vector2i)
## A player was caught. [param killer] is the dynamite's owner, -1 for a pillar.
signal player_killed(victim: int, killer: int)
signal player_respawned(index: int)
## A score changed (kills, self-kills).
signal score_changed(index: int, score: int)
signal item_spawned(item: ItemDrop)
signal item_picked(index: int, item: ItemDrop)
signal item_burnt(item: ItemDrop)
## A caught player lost one power-up, dropped as [param item].
signal item_dropped(index: int, item: ItemDrop)
signal sudden_death_started
signal pillar_falling(cell: Vector2i)
signal pillar_landed(cell: Vector2i)


## A player in the arena.
class Player:
	var index: int
	var is_bot: bool
	## Tile it stands on (or leaves) and the tile it walks to.
	var cell: Vector2i
	var target: Vector2i
	## Position in tiles (tile centres are at +0.5).
	var pos: Vector2
	var moving := false
	var dir := Vector2i.DOWN
	var facing := Vector2i.DOWN
	var speed: float
	var max_bombs: int
	var blast_range: int
	var alive := true
	## Seconds since caught (while not alive).
	var dead_time := 0.0
	## Can't be caught while above 0.
	var invulnerable := 0.0
	var score := 0
	var deaths := 0
	var kills := 0
	## Bot pause left.
	var wait := 0.0
	## Distance walked (drives the run cycle).
	var walked := 0.0

	func _init(i: int, bot: bool, spawn: Vector2i, cfg: MeledakConfig) -> void:
		index = i
		is_bot = bot
		cell = spawn
		target = spawn
		pos = Vector2(spawn) + Vector2(0.5, 0.5)
		speed = cfg.base_speed
		max_bombs = cfg.base_bombs
		blast_range = cfg.base_range

	## The tile under the player's middle.
	func tile() -> Vector2i:
		return Vector2i(floori(pos.x), floori(pos.y))


## A stick of dynamite.
class Bomb:
	var cell: Vector2i
	var owner: int
	var fuse: float
	var fuse_total: float
	var blast_range: int

	func _init(c: Vector2i, o: int, f: float, r: int) -> void:
		cell = c
		owner = o
		fuse = f
		fuse_total = f
		blast_range = r


## One tile of a blast. [member dist] is tiles from the centre (fire
## reaches it dist * spread later); [member end] marks the arm's last tile.
class Cell:
	var cell: Vector2i
	var dist: int
	var dir: Vector2i
	var end: bool

	func _init(c: Vector2i, d: int, dr: Vector2i, e: bool) -> void:
		cell = c
		dist = d
		dir = dr
		end = e


## A blast in progress.
class Blast:
	var cells: Array = []
	var owner: int
	var age := 0.0


## A power-up on the floor.
class ItemDrop:
	var cell: Vector2i
	var kind: Item
	## Seconds since it appeared (negative: not there yet).
	var age := 0.0
	## Fire can't burn it while above 0.
	var fireproof := 0.0


class Breaking:
	var cell: Vector2i
	var age := 0.0
	var done := false


class Falling:
	var cell: Vector2i
	var age := 0.0


var config: MeledakConfig
var rng := RandomNumberGenerator.new()
var phase := Phase.WARMUP
## Seconds left in the round (counts during PLAY only).
var time_left: float
## Seconds into the warm-up.
var warmup_time := 0.0
## Ticks stepped since the start.
var tick := 0
var cols: int
var rows: int
## [enum Tile] per cell, row-major.
var grid := PackedByteArray()
var players: Array = []
var bombs: Array = []
var blasts: Array = []
var items: Array = []
var breaking: Array = []
var falling: Array = []
var sudden_death := false
## The pillar drop order (outer rings spiralling in), and how far along it is.
var pillar_order: Array[Vector2i] = []
var pillar_next := 0
var _pillar_clock := 0.0
var hitstop := 0.0
var bot_difficulty := 1
var _bot: MeledakBot
## Bumped whenever something that changes the danger map or where feet can
## go happens (dynamite placed or gone, a tile changing, a pillar starting
## to fall); with [member tick] it keys the cached maps, so bots deciding on
## the same tick share them.
var _danger_rev := 0
var _danger_key := Vector2i(-1, -1)
var _danger_cache := {}
var _walk_key := Vector2i(-1, -1)
var _walk := PackedByteArray()
var _crate_key := Vector2i(-1, -1)
var _crate_near := PackedByteArray()


## [param seed] decides the crates and every later random choice.
## [param humans]: true for each player index driven by input (the rest are
## bots); defaults to P1 human, the rest bots.
func _init(p_config: MeledakConfig, seed: int, humans: Array = [true]) -> void:
	config = p_config
	rng.seed = seed
	cols = config.cols
	rows = config.rows
	time_left = config.round_seconds
	bot_difficulty = config.default_bot_difficulty
	_generate()
	pillar_order = _spiral()
	for i in mini(config.player_count, config.spawns.size()):
		var human: bool = i < humans.size() and humans[i]
		players.append(Player.new(i, not human, Vector2i(config.spawns[i]), config))
	_bot = MeledakBot.new(self)
	if config.warmup_seconds <= 0.0:
		_set_phase(Phase.PLAY)


# --- Queries -----------------------------------------------------------------


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows


func tile_at(c: Vector2i) -> Tile:
	return grid[c.y * cols + c.x] as Tile if in_bounds(c) else Tile.WALL


func set_tile(c: Vector2i, t: Tile) -> void:
	if in_bounds(c):
		grid[c.y * cols + c.x] = t
		_danger_rev += 1


## Wall or pillar: stops fire and feet.
func is_solid(c: Vector2i) -> bool:
	var t := tile_at(c)
	return t == Tile.WALL or t == Tile.PILLAR


## Feet can go there: empty and no dynamite.
func walkable(c: Vector2i) -> bool:
	return tile_at(c) == Tile.EMPTY and bomb_at(c) == null


func bomb_at(c: Vector2i) -> Bomb:
	for b: Bomb in bombs:
		if b.cell == c:
			return b
	return null


func item_at(c: Vector2i) -> ItemDrop:
	for it: ItemDrop in items:
		if it.cell == c:
			return it
	return null


func bombs_of(index: int) -> int:
	var n := 0
	for b: Bomb in bombs:
		if b.owner == index:
			n += 1
	return n


func player(index: int) -> Player:
	return players[index]


## A key for (c, r) in dictionaries.
func key(c: Vector2i) -> int:
	return c.x + c.y * cols


## The tiles a blast of [param reach] at [param at] covers (centre first;
## an arm stops at a wall or pillar, and at the first crate, which it covers).
func blast_tiles(at: Vector2i, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [at]
	for d in DIRS:
		for k in range(1, reach + 1):
			var c := at + d * k
			if is_solid(c):
				break
			out.append(c)
			if tile_at(c) == Tile.CRATE:
				break
	return out


## [method MeledakBot.danger_map] for now, cached for the rest of the tick.
func danger() -> Dictionary:
	var k := Vector2i(tick, _danger_rev)
	if k != _danger_key:
		_danger_key = k
		_danger_cache = MeledakBot.danger_map(self)
	return _danger_cache


## [method walkable] for every tile at once, by [method key]: 1 where feet
## can go now. Cached for the rest of the tick (bots search it a lot).
func walk_mask() -> PackedByteArray:
	var k := Vector2i(tick, _danger_rev)
	if k != _walk_key:
		_walk_key = k
		_walk.resize(cols * rows)
		for i in grid.size():
			_walk[i] = 1 if grid[i] == Tile.EMPTY else 0
		for b: Bomb in bombs:
			_walk[key(b.cell)] = 0
	return _walk


## By [method key]: 1 on every tile with a crate next to it (up, down, left
## or right). Cached for the rest of the tick.
func crate_mask() -> PackedByteArray:
	var k := Vector2i(tick, _danger_rev)
	if k != _crate_key:
		_crate_key = k
		_crate_near.resize(cols * rows)
		_crate_near.fill(0)
		for r in rows:
			for c in cols:
				if grid[r * cols + c] != Tile.CRATE:
					continue
				for d in DIRS:
					var n := Vector2i(c, r) + d
					if in_bounds(n):
						_crate_near[key(n)] = 1
	return _crate_near


## Ranking: score high to low, then fewer deaths. Returns player indices.
func ranking() -> Array[int]:
	var order: Array[int] = []
	for p: Player in players:
		order.append(p.index)
	order.sort_custom(func(a: int, b: int) -> bool:
		var pa: Player = players[a]
		var pb: Player = players[b]
		if pa.score != pb.score:
			return pa.score > pb.score
		if pa.deaths != pb.deaths:
			return pa.deaths < pb.deaths
		return a < b)
	return order


## True when the top two can't be told apart (same score and deaths).
func is_draw() -> bool:
	var r := ranking()
	if r.size() < 2:
		return false
	var a: Player = players[r[0]]
	var b: Player = players[r[1]]
	return a.score == b.score and a.deaths == b.deaths


# --- Actions -------------------------------------------------------------------


## Player [param index] drops dynamite where it stands. Only in PLAY, on an
## empty tile without dynamite, within its limit. Returns whether it did.
func place_bomb(index: int) -> bool:
	var p: Player = players[index]
	if phase != Phase.PLAY or not p.alive:
		return false
	var c := p.tile()
	if tile_at(c) != Tile.EMPTY or bomb_at(c) != null:
		return false
	if bombs_of(index) >= p.max_bombs:
		return false
	var b := Bomb.new(c, index, config.fuse_seconds, p.blast_range)
	bombs.append(b)
	_danger_rev += 1
	bomb_placed.emit(b)
	return true


# --- The tick ------------------------------------------------------------------


## One fixed logic step. [param inputs][i] is the [MeledakInput] of human
## player i (null or missing for bots).
func step(inputs: Array) -> void:
	var dt := config.tick_seconds()
	tick += 1
	for i in inputs.size():
		var inp: MeledakInput = inputs[i]
		if inp:
			inp.age(dt)
	if phase == Phase.DONE:
		return
	if hitstop > 0.0:
		hitstop -= dt
		return
	if phase == Phase.WARMUP:
		warmup_time += dt
		if warmup_time >= config.warmup_seconds:
			_set_phase(Phase.PLAY)
	elif phase == Phase.PLAY:
		time_left -= dt
		if time_left <= 0.0:
			time_left = 0.0
			_set_phase(Phase.DONE)
			return
		if time_left <= config.sudden_death_seconds and not sudden_death:
			sudden_death = true
			sudden_death_started.emit()
		if sudden_death:
			_pillar_clock += dt
			while _pillar_clock >= config.pillar_interval_seconds and pillar_next < pillar_order.size():
				_pillar_clock -= config.pillar_interval_seconds
				var f := Falling.new()
				f.cell = pillar_order[pillar_next]
				pillar_next += 1
				falling.append(f)
				_danger_rev += 1
				pillar_falling.emit(f.cell)
	for i in inputs.size():
		var inp: MeledakInput = inputs[i]
		if inp and inp.drop:
			inp.drop = false
			if i < players.size() and not (players[i] as Player).is_bot:
				place_bomb(i)
	_step_bombs(dt)
	_step_blasts(dt)
	_step_breaking(dt)
	_step_falling(dt)
	for it: ItemDrop in items:
		it.age += dt
		it.fireproof -= dt
	for p: Player in players:
		var inp: MeledakInput = inputs[p.index] if p.index < inputs.size() else null
		_step_player(p, inp, dt)


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(p)


func _step_bombs(dt: float) -> void:
	for b: Bomb in bombs.duplicate():
		if not bombs.has(b):
			continue
		b.fuse -= dt
		if b.fuse <= 0.0:
			_explode(b)


func _explode(b: Bomb) -> void:
	bombs.erase(b)
	_danger_rev += 1
	var cells: Array = [Cell.new(b.cell, 0, Vector2i.ZERO, true)]
	for d in DIRS:
		for k in range(1, b.blast_range + 1):
			var c := b.cell + d * k
			var t := tile_at(c)
			if t == Tile.WALL or t == Tile.PILLAR:
				break
			if t == Tile.CRATE:
				cells.append(Cell.new(c, k, d, true))
				_hit_crate(c, k * config.spread_seconds_per_tile)
				break
			var other := bomb_at(c)
			if other and other.fuse > config.chain_seconds:
				other.fuse = config.chain_seconds
			var it := item_at(c)
			if it and it.fireproof <= 0.0:
				items.erase(it)
				item_burnt.emit(it)
			var beyond := c + d
			cells.append(Cell.new(c, k, d, k == b.blast_range or is_solid(beyond)))
	var blast := Blast.new()
	blast.cells = cells
	blast.owner = b.owner
	blasts.append(blast)
	exploded.emit(cells, b.owner, b.cell)


func _hit_crate(c: Vector2i, delay: float) -> void:
	set_tile(c, Tile.EMPTY)
	var br := Breaking.new()
	br.cell = c
	br.age = -delay
	breaking.append(br)
	crate_hit.emit(c, delay)


func _step_blasts(dt: float) -> void:
	for blast: Blast in blasts.duplicate():
		blast.age += dt
		for cl: Cell in blast.cells:
			var local := blast.age - cl.dist * config.spread_seconds_per_tile
			if local < 0.0 or local > config.lethal_seconds:
				continue
			for p: Player in players:
				if p.alive and p.tile() == cl.cell:
					kill(p.index, blast.owner)
		if blast.age > config.blast_seconds:
			blasts.erase(blast)


func _step_breaking(dt: float) -> void:
	for br: Breaking in breaking.duplicate():
		br.age += dt
		if br.age >= config.crate_break_seconds and not br.done:
			br.done = true
			crate_broken.emit(br.cell)
			if rng.randf() < config.item_drop_chance:
				var it := ItemDrop.new()
				it.cell = br.cell
				it.kind = rng.randi_range(0, 2) as Item
				it.fireproof = config.item_fireproof_seconds
				items.append(it)
				item_spawned.emit(it)
		if br.done:
			breaking.erase(br)


func _step_falling(dt: float) -> void:
	for f: Falling in falling.duplicate():
		f.age += dt
		if f.age < config.pillar_fall_seconds:
			continue
		falling.erase(f)
		_danger_rev += 1
		set_tile(f.cell, Tile.PILLAR)
		var b := bomb_at(f.cell)
		if b:
			bombs.erase(b)
		var it := item_at(f.cell)
		if it:
			items.erase(it)
			item_burnt.emit(it)
		for p: Player in players:
			if p.alive and p.tile() == f.cell:
				p.invulnerable = 0.0
				kill(p.index, -1)
		pillar_landed.emit(f.cell)


## Catches player [param victim]. [param killer]: the dynamite's owner, or -1
## (a pillar: no points to anyone). Ignored while it blinks after respawning.
func kill(victim: int, killer: int) -> void:
	var v: Player = players[victim]
	if not v.alive or v.invulnerable > 0.0:
		return
	v.alive = false
	v.dead_time = 0.0
	v.deaths += 1
	v.moving = false
	v.target = v.cell
	hitstop = config.hitstop_seconds
	if killer >= 0 and killer != victim:
		var k: Player = players[killer]
		k.score += config.kill_points
		k.kills += 1
		score_changed.emit(killer, k.score)
	elif killer == victim and v.score > 0:
		v.score = maxi(0, v.score - config.self_kill_penalty)
		score_changed.emit(victim, v.score)
	player_killed.emit(victim, killer)
	_drop_power_up(v)


## A caught player loses one power-up it has (picked at random), dropped
## on a free tile nearby.
func _drop_power_up(v: Player) -> void:
	var have: Array[Item] = []
	if v.blast_range > config.base_range:
		have.append(Item.FIRE)
	if v.max_bombs > config.base_bombs:
		have.append(Item.BOMB)
	if v.speed > config.base_speed + 0.01:
		have.append(Item.SHOE)
	if have.is_empty():
		return
	var kind: Item = have[rng.randi_range(0, have.size() - 1)]
	match kind:
		Item.FIRE:
			v.blast_range -= 1
		Item.BOMB:
			v.max_bombs -= 1
		Item.SHOE:
			v.speed = maxf(config.base_speed, v.speed - config.speed_step)
	var at := v.tile()
	var near: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP,
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	var free: Array[Vector2i] = []
	for o in near:
		var c := at + o
		if tile_at(c) == Tile.EMPTY and bomb_at(c) == null and item_at(c) == null:
			free.append(c)
	if free.is_empty():
		return
	var it := ItemDrop.new()
	it.cell = free[rng.randi_range(0, mini(3, free.size()) - 1)]
	it.kind = kind
	it.age = -0.25
	it.fireproof = config.dropped_item_fireproof_seconds
	items.append(it)
	item_dropped.emit(v.index, it)


## Back in the arena: a free, safe spawn far from the others (a human
## prefers rows the HUD doesn't cover); anywhere free when all spawns are taken.
func respawn(index: int) -> void:
	var p: Player = players[index]
	var danger := danger()
	var cand: Array[Vector2i] = []
	for s in config.spawns:
		var c := Vector2i(s)
		if walkable(c) and not danger.has(key(c)):
			cand.append(c)
	if cand.is_empty():
		for r in range(1, rows - 1):
			for c in range(1, cols - 1):
				var t := Vector2i(c, r)
				if walkable(t) and not danger.has(key(t)):
					cand.append(t)
	if cand.is_empty():
		return
	if not p.is_bot:
		var low := cand.filter(func(c: Vector2i) -> bool: return c.y >= config.human_min_respawn_row)
		if not low.is_empty():
			cand.assign(low)
	# How far each candidate is from the nearest other player, worked out
	# once (when the spawns are taken there can be hundreds to sort).
	var far := {}
	for c in cand:
		var best := FAR
		for q: Player in players:
			if q != p and q.alive:
				best = minf(best, absf(q.pos.x - c.x) + absf(q.pos.y - c.y))
		far[c] = best
	cand.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] > far[b])
	var at: Vector2i = cand[rng.randi_range(0, mini(3, cand.size()) - 1)]
	p.cell = at
	p.target = at
	p.pos = Vector2(at) + Vector2(0.5, 0.5)
	p.moving = false
	p.alive = true
	p.dead_time = 0.0
	p.invulnerable = config.respawn_invulnerable_seconds
	player_respawned.emit(index)


func _step_player(p: Player, inp: MeledakInput, dt: float) -> void:
	if not p.alive:
		p.dead_time += dt
		if p.dead_time >= config.respawn_seconds:
			respawn(p.index)
		return
	if p.invulnerable > 0.0:
		p.invulnerable -= dt
	# A pillar landed on the tile ahead: turn back.
	if p.moving and tile_at(p.target) != Tile.EMPTY:
		var t := p.target
		p.target = p.cell
		p.cell = t
	var dist := p.speed * dt
	for k in 3:
		if dist <= 0.0:
			break
		if not p.moving:
			var d: Vector2i
			if p.is_bot:
				d = _bot.decide(p, dt)
			else:
				d = inp.wanted(config.turn_buffer_seconds) if inp else Vector2i.ZERO
			if d == Vector2i.ZERO:
				break
			p.facing = d
			if not walkable(p.cell + d):
				break
			p.target = p.cell + d
			p.moving = true
			p.dir = d
			if inp and inp.held == Vector2i.ZERO and inp.buffered == d:
				inp.buffered = Vector2i.ZERO
		if not p.is_bot and inp and inp.held == -p.dir and p.moving:
			var t2 := p.target
			p.target = p.cell
			p.cell = t2
			p.dir = inp.held
			p.facing = inp.held
		var goal := Vector2(p.target) + Vector2(0.5, 0.5)
		var delta := goal - p.pos
		var left := absf(delta.x) + absf(delta.y)
		if left <= dist:
			p.pos = goal
			p.cell = p.target
			p.moving = false
			dist -= left
			p.walked += left
			if p.is_bot:
				_bot.arrived(p)
		else:
			p.pos += Vector2(signf(delta.x), signf(delta.y)) * dist
			p.walked += dist
			dist = 0.0
	var it := item_at(p.tile())
	if it and it.age > config.item_pickup_delay:
		items.erase(it)
		match it.kind:
			Item.FIRE:
				p.blast_range = mini(config.max_range, p.blast_range + 1)
			Item.BOMB:
				p.max_bombs = mini(config.max_bombs, p.max_bombs + 1)
			Item.SHOE:
				p.speed = minf(config.max_speed, p.speed + config.speed_step)
		item_picked.emit(p.index, it)


# --- Layout ----------------------------------------------------------------------


## Walls round the edge, pillars on even/even, crates mirrored four ways
## from the top-left quarter; the middle row and column and the tiles near
## a spawn stay empty.
func _generate() -> void:
	grid.resize(cols * rows)
	for r in rows:
		for c in cols:
			var t := Tile.EMPTY
			if r == 0 or c == 0 or r == rows - 1 or c == cols - 1:
				t = Tile.WALL
			elif c % 2 == 0 and r % 2 == 0:
				t = Tile.PILLAR
			grid[r * cols + c] = t
	var mid_r := rows / 2
	var mid_c := cols / 2
	for r in range(1, mid_r + 1):
		for c in range(1, mid_c + 1):
			if tile_at(Vector2i(c, r)) != Tile.EMPTY or r == mid_r or c == mid_c:
				continue
			if rng.randf() >= config.crate_chance:
				continue
			for m: Vector2i in [Vector2i(c, r), Vector2i(cols - 1 - c, r), Vector2i(c, rows - 1 - r), Vector2i(cols - 1 - c, rows - 1 - r)]:
				if tile_at(m) == Tile.EMPTY and not _near_spawn(m):
					set_tile(m, Tile.CRATE)


func _near_spawn(c: Vector2i) -> bool:
	for s in config.spawns:
		if absi(int(s.x) - c.x) + absi(int(s.y) - c.y) <= config.spawn_clear_radius:
			return true
	return false


## The outer rings of the play area, clockwise from the top-left, ring by
## ring inwards; pillars already there are skipped.
func _spiral() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in range(1, config.sudden_death_rings + 1):
		var c0 := k
		var c1 := cols - 1 - k
		var r0 := k
		var r1 := rows - 1 - k
		if c0 > c1 or r0 > r1:
			break
		for c in range(c0, c1 + 1):
			out.append(Vector2i(c, r0))
		for r in range(r0 + 1, r1 + 1):
			out.append(Vector2i(c1, r))
		for c in range(c1 - 1, c0 - 1, -1):
			out.append(Vector2i(c, r1))
		for r in range(r1 - 1, r0, -1):
			out.append(Vector2i(c0, r))
	var kept: Array[Vector2i] = []
	for c in out:
		if tile_at(c) != Tile.PILLAR:
			kept.append(c)
	return kept
