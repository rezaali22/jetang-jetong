## How Main Sendiri's ghosts choose where to walk, decided at each tile:
## sometimes step out of fire that is coming ([member MeledakConfig.ghost_dodge_chance]),
## else, with the ghost's own [member MeledakArenaState.Ghost.chase] chance,
## take the shortest way to a player that can be caught, else wander on
## without turning back (only at a dead end). Ghosts never drop dynamite
## and never walk into fire burning now or a pillar coming down.
##
## Every random choice uses the state's [RandomNumberGenerator], so ghosts
## move the same for the same seed.
##
## Example:
##   var brain := MeledakGhostBrain.new(state)
##   var dir := brain.decide(state.ghost(0))
class_name MeledakGhostBrain
extends RefCounted

## The state, held weakly: the state owns its brain, and a strong link back
## would be a reference cycle (never freed).
var state: MeledakArenaState:
	get:
		return _state_ref.get_ref() as MeledakArenaState

var _state_ref: WeakRef


func _init(p_state: MeledakArenaState) -> void:
	_state_ref = weakref(p_state)


## Which way ghost [param g] steps next (zero: stay).
func decide(g: MeledakArenaState.Ghost) -> Vector2i:
	var s := state
	var cfg := s.config
	var danger := s.danger()
	var here := s.key(g.cell)
	if danger.has(here) and s.rng.randf() < cfg.ghost_dodge_chance:
		var out := bfs(g.cell, danger, func(k: int) -> bool: return not danger.has(k), cfg.ghost_chase_steps)
		if out != Vector2i.ZERO:
			return out
	if s.rng.randf() < g.chase:
		var prey := _prey_mask()
		var to := bfs(g.cell, danger, func(k: int) -> bool: return prey[k] == 1, cfg.ghost_chase_steps)
		if to != Vector2i.ZERO:
			return to
	var open: Array[Vector2i] = []
	for d in MeledakArenaState.DIRS:
		if _can_enter(g.cell + d, danger):
			open.append(d)
	if open.is_empty():
		return Vector2i.ZERO
	var ahead := open.filter(func(d: Vector2i) -> bool: return d != -g.dir)
	if ahead.is_empty():
		return open[0]
	return ahead[s.rng.randi_range(0, ahead.size() - 1)]


## Breadth-first from [param from] to the nearest tile whose key passes
## [param goal], at most [param max_steps] away, round fire burning now.
## Returns the first step's direction (zero: none found).
@warning_ignore("integer_division")
func bfs(from: Vector2i, danger: Dictionary, goal: Callable, max_steps: int) -> Vector2i:
	var s := state
	var cols := s.cols
	var walk := s.walk_mask()
	var seen := PackedByteArray()
	seen.resize(walk.size())
	var start := s.key(from)
	seen[start] = 1
	var keys := PackedInt32Array([start])
	var steps := PackedInt32Array([0])
	var first := PackedInt32Array([-1])
	var head := 0
	while head < keys.size():
		var k0 := keys[head]
		var n := steps[head]
		var f := first[head]
		head += 1
		if n > 0 and goal.call(k0):
			return MeledakArenaState.DIRS[f]
		if n >= max_steps:
			continue
		var at := Vector2i(k0 % cols, k0 / cols)
		for di in 4:
			var c: Vector2i = at + MeledakArenaState.DIRS[di]
			if not s.in_bounds(c):
				continue
			var k := s.key(c)
			if seen[k] == 1 or walk[k] == 0 or danger.get(k, INF) <= 0.0:
				continue
			seen[k] = 1
			keys.append(k)
			steps.append(n + 1)
			first.append(di if n == 0 else f)
	return Vector2i.ZERO


func _can_enter(c: Vector2i, danger: Dictionary) -> bool:
	return state.walkable(c) and danger.get(state.key(c), INF) > 0.0


## 1 on the tile of every player a ghost can catch (alive, not blinking).
func _prey_mask() -> PackedByteArray:
	var s := state
	var m := PackedByteArray()
	m.resize(s.cols * s.rows)
	for p: MeledakArenaState.Player in s.players:
		if p.alive and p.invulnerable <= 0.0 and s.in_bounds(p.tile()):
			m[s.key(p.tile())] = 1
	return m
