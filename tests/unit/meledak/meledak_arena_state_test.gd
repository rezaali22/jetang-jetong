## MeledakArenaState: the layout, blasts, chain reactions, score, respawn,
## falling pillars and determinism. Rules from the approved MELEDAK prototype
## (artifact "Meledak – Jetang Jetong", 2026-12-10) via MeledakConfig.
extends GdUnitTestSuite

const SEED := 4242
## Steps far enough for a 2.2 s fuse plus a chain at 60 ticks/s.
const FUSE_TICKS := 140


## A config with no crates and no warm-up, so dynamite works at once and
## the board is only walls and pillars.
func _config(players: int = 2) -> MeledakConfig:
	var cfg := MeledakConfig.new()
	cfg.crate_chance = 0.0
	cfg.warmup_seconds = 0.0
	cfg.player_count = players
	return cfg


## A state whose players are all human-driven (they stand still unless moved).
func _state(cfg: MeledakConfig) -> MeledakArenaState:
	var humans := []
	for i in cfg.player_count:
		humans.append(true)
	return MeledakArenaState.new(cfg, SEED, humans)


func _put(s: MeledakArenaState, index: int, c: Vector2i) -> void:
	var p := s.player(index)
	p.cell = c
	p.target = c
	p.pos = Vector2(c) + Vector2(0.5, 0.5)
	p.moving = false


func _run(s: MeledakArenaState, ticks: int) -> void:
	for i in ticks:
		s.step([])


func _bomb(s: MeledakArenaState, c: Vector2i, owner: int, fuse: float, reach: int) -> void:
	s.bombs.append(MeledakArenaState.Bomb.new(c, owner, fuse, reach))


func test_layout_walls_pillars_and_mirrored_crates() -> void:
	# Arrange
	var cfg := MeledakConfig.new()

	# Act
	var s := MeledakArenaState.new(cfg, SEED)

	# Assert
	var bad := 0
	for r in s.rows:
		for c in s.cols:
			var t := s.tile_at(Vector2i(c, r))
			var edge := r == 0 or c == 0 or r == s.rows - 1 or c == s.cols - 1
			if edge and t != MeledakArenaState.Tile.WALL:
				bad += 1
			if not edge and c % 2 == 0 and r % 2 == 0 and t != MeledakArenaState.Tile.PILLAR:
				bad += 1
			var mirror := s.tile_at(Vector2i(s.cols - 1 - c, s.rows - 1 - r))
			if (t == MeledakArenaState.Tile.CRATE) != (mirror == MeledakArenaState.Tile.CRATE):
				bad += 1
			if (r == s.rows / 2 or c == s.cols / 2) and t == MeledakArenaState.Tile.CRATE:
				bad += 1
	assert_int(bad).is_zero()


func test_layout_spawns_have_clear_room() -> void:
	# Arrange
	var cfg := MeledakConfig.new()
	cfg.crate_chance = 1.0

	# Act
	var s := MeledakArenaState.new(cfg, SEED)

	# Assert
	var crates_near := 0
	for sp in cfg.spawns:
		for r in s.rows:
			for c in s.cols:
				var near := absi(c - int(sp.x)) + absi(r - int(sp.y)) <= cfg.spawn_clear_radius
				if near and s.tile_at(Vector2i(c, r)) == MeledakArenaState.Tile.CRATE:
					crates_near += 1
	assert_int(crates_near).is_zero()


func test_blast_reaches_range_and_stops_at_pillar() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(5, 15))
	_put(s, 1, Vector2i(21, 1))
	var got := []
	s.exploded.connect(func(cells: Array, _o: int, _c: Vector2i) -> void: got.append(cells))
	# (3,3): row 3 and column 3 are odd, so no pillar stops any arm.
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)

	# Act
	_run(s, 2)

	# Assert
	assert_int(got.size()).is_equal(1)
	assert_int((got[0] as Array).size()).is_equal(1 + 4 * 2)
	var cells := (got[0] as Array).map(func(cl: MeledakArenaState.Cell) -> Vector2i: return cl.cell)
	assert_bool(cells.has(Vector2i(5, 3))).is_true()
	assert_bool(cells.has(Vector2i(3, 1))).is_true()
	assert_bool(cells.has(Vector2i(6, 3))).is_false()


func test_blast_arm_stops_before_pillar_and_on_crate() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(5, 15))
	_put(s, 1, Vector2i(21, 1))
	# Row 2 is even: pillars at (2,2) and (4,2) block the side arms.
	s.set_tile(Vector2i(3, 4), MeledakArenaState.Tile.CRATE)
	var got := []
	s.exploded.connect(func(cells: Array, _o: int, _c: Vector2i) -> void: got.append(cells))
	_bomb(s, Vector2i(3, 2), 0, 0.01, 3)

	# Act
	_run(s, 2)

	# Assert
	var cells := (got[0] as Array).map(func(cl: MeledakArenaState.Cell) -> Vector2i: return cl.cell)
	assert_bool(cells.has(Vector2i(2, 2))).is_false()
	assert_bool(cells.has(Vector2i(4, 2))).is_false()
	assert_bool(cells.has(Vector2i(3, 4))).is_true()
	assert_bool(cells.has(Vector2i(3, 5))).is_false()
	assert_int(s.tile_at(Vector2i(3, 4))).is_equal(MeledakArenaState.Tile.EMPTY)


func test_crate_breaks_after_break_time() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(5, 15))
	_put(s, 1, Vector2i(21, 1))
	s.set_tile(Vector2i(5, 3), MeledakArenaState.Tile.CRATE)
	var broken := []
	s.crate_broken.connect(func(c: Vector2i) -> void: broken.append(c))
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)

	# Act
	_run(s, 2)
	var before := broken.size()
	_run(s, 20)

	# Assert
	assert_int(before).is_zero()
	assert_array(broken).contains_exactly([Vector2i(5, 3)])


func test_chain_reaction_sets_other_fuse_short() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(5, 15))
	_put(s, 1, Vector2i(21, 1))
	var centers := []
	s.exploded.connect(func(_cells: Array, _o: int, c: Vector2i) -> void: centers.append(c))
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)
	_bomb(s, Vector2i(5, 3), 1, 2.0, 2)

	# Act
	_run(s, 2)
	var chained_fuse: float = (s.bombs[0] as MeledakArenaState.Bomb).fuse
	_run(s, 8)

	# Assert
	assert_float(chained_fuse).is_less_equal(s.config.chain_seconds)
	assert_array(centers).contains_exactly([Vector2i(3, 3), Vector2i(5, 3)])


func test_kill_scores_for_the_owner() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(3, 5))
	_put(s, 1, Vector2i(3, 3))
	_bomb(s, Vector2i(3, 5), 0, 0.01, 2)

	# Act (P1 steps out first)
	_put(s, 0, Vector2i(9, 9))
	_run(s, 10)

	# Assert
	assert_bool(s.player(1).alive).is_false()
	assert_int(s.player(1).deaths).is_equal(1)
	assert_int(s.player(0).score).is_equal(1)


func test_chain_kill_counts_for_the_stick_that_burns() -> void:
	# Arrange: P2's stick at (5,3) is set off by P1's; P3 stands only in P2's reach.
	var s := _state(_config(3))
	_put(s, 0, Vector2i(9, 9))
	_put(s, 1, Vector2i(13, 13))
	_put(s, 2, Vector2i(7, 3))
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)
	_bomb(s, Vector2i(5, 3), 1, 2.0, 2)

	# Act
	_run(s, 30)

	# Assert
	assert_bool(s.player(2).alive).is_false()
	assert_int(s.player(1).score).is_equal(1)
	assert_int(s.player(0).score).is_zero()


func test_own_dynamite_costs_a_point_but_not_below_zero() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(3, 3))
	_put(s, 1, Vector2i(21, 15))
	s.player(0).score = 1

	# Act
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)
	_run(s, 10)
	var after_first := s.player(0).score
	_run(s, ceili((s.config.respawn_seconds + s.config.respawn_invulnerable_seconds) * 60) + 5)
	_put(s, 0, Vector2i(3, 3))
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)
	_run(s, 10)

	# Assert
	assert_int(after_first).is_zero()
	assert_int(s.player(0).score).is_zero()
	assert_int(s.player(0).deaths).is_equal(2)


func test_respawn_after_delay_then_invulnerable() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(9, 9))
	_put(s, 1, Vector2i(3, 3))
	_bomb(s, Vector2i(3, 3), 0, 0.01, 2)
	_run(s, 5)
	var dead := not s.player(1).alive

	# Act
	_run(s, ceili(s.config.respawn_seconds * 60) - 10)
	var still_dead := not s.player(1).alive
	_run(s, 15)

	# Assert
	assert_bool(dead).is_true()
	assert_bool(still_dead).is_true()
	assert_bool(s.player(1).alive).is_true()
	assert_float(s.player(1).invulnerable).is_greater(0.0)
	var at := s.player(1).tile()
	s.kill(1, 0)
	assert_bool(s.player(1).alive).is_true()
	assert_bool(s.walkable(at)).is_true()


func test_death_drops_one_power_up() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(9, 9))
	_put(s, 1, Vector2i(5, 5))
	s.player(1).blast_range = s.config.base_range + 1

	# Act
	s.kill(1, 0)

	# Assert
	assert_int(s.player(1).blast_range).is_equal(s.config.base_range)
	assert_int(s.items.size()).is_equal(1)
	assert_int((s.items[0] as MeledakArenaState.ItemDrop).kind).is_equal(MeledakArenaState.Item.FIRE)


func test_no_dynamite_during_warmup() -> void:
	# Arrange
	var cfg := _config()
	cfg.warmup_seconds = 3.0
	var s := _state(cfg)
	var inp := MeledakInput.new()

	# Act
	inp.drop = true
	s.step([inp])
	var during := s.bombs.size()
	_run(s, ceili(cfg.warmup_seconds * 60) + 1)
	inp.drop = true
	s.step([inp])

	# Assert
	assert_int(during).is_zero()
	assert_int(s.phase).is_equal(MeledakArenaState.Phase.PLAY)
	assert_int(s.bombs.size()).is_equal(1)


func test_falling_pillar_kills_without_points() -> void:
	# Arrange
	var s := _state(_config())
	_put(s, 0, Vector2i(9, 9))
	_put(s, 1, Vector2i(1, 1))
	s.player(1).invulnerable = 5.0
	var f := MeledakArenaState.Falling.new()
	f.cell = Vector2i(1, 1)
	s.falling.append(f)

	# Act
	_run(s, ceili(s.config.pillar_fall_seconds * 60) + 1)

	# Assert
	assert_bool(s.player(1).alive).is_false()
	assert_int(s.player(0).score).is_zero()
	assert_int(s.tile_at(Vector2i(1, 1))).is_equal(MeledakArenaState.Tile.PILLAR)


func test_shrink_spiral_covers_three_outer_rings_ring_by_ring() -> void:
	# Arrange
	var s := _state(_config())

	# Act
	var order := s.pillar_order

	# Assert: rings 1-3 minus the pillars already standing, each ring's end
	# marked, ring 1 first from its top-left corner.
	assert_int(s.ring_ends.size()).is_equal(3)
	assert_object(order[0]).is_equal(Vector2i(1, 1))
	assert_object(order[s.ring_ends[0]]).is_equal(Vector2i(3, 2))
	var perimeter1 := 2 * (s.cols - 2) + 2 * (s.rows - 4)
	assert_int(s.ring_ends[0]).is_equal(perimeter1)
	assert_int(s.ring_ends[2]).is_equal(order.size())
	assert_bool(order.has(Vector2i(2, 2))).is_false()


func test_arena_shrinks_one_ring_every_interval() -> void:
	# Arrange
	var cfg := _config()
	var s := _state(cfg)
	var every := ceili(cfg.shrink_every_seconds * 60)

	# Act: just before the first interval
	_run(s, every - 2)

	# Assert: whole arena, nothing falling
	assert_int(s.shrink_wave).is_zero()
	assert_int(s.pillar_next).is_zero()

	# Act: one interval in, plenty of time for ring 1 to close
	_run(s, every)

	# Assert: ring 1 closed, ring 2 untouched
	assert_int(s.shrink_wave).is_equal(1)
	assert_int(s.pillar_next).is_equal(s.ring_ends[0])
	assert_int(s.tile_at(Vector2i(1, 1))).is_equal(MeledakArenaState.Tile.PILLAR)
	assert_int(s.tile_at(Vector2i(3, 2))).is_not_equal(MeledakArenaState.Tile.PILLAR)
	assert_bool(s.upcoming_pillars(4).is_empty()).is_true()

	# Act: past the second interval
	_run(s, every)

	# Assert
	assert_int(s.shrink_wave).is_equal(2)
	assert_int(s.pillar_next).is_equal(s.ring_ends[1])


func test_shrink_waves_stop_at_the_ring_cap() -> void:
	# Arrange: 120 s round, a wave every 20 s, 3 rings
	var cfg := _config()
	cfg.shrink_every_seconds = 20.0
	var s := _state(cfg)

	# Act: 110 s of play
	_run(s, 110 * 60)

	# Assert
	assert_int(s.shrink_wave).is_equal(3)
	assert_int(s.pillar_next).is_equal(s.pillar_order.size())


func test_no_shrink_when_interval_is_zero() -> void:
	# Arrange
	var cfg := _config()
	cfg.shrink_every_seconds = 0.0
	var s := _state(cfg)

	# Act
	_run(s, 100 * 60)

	# Assert
	assert_int(s.shrink_wave).is_zero()
	assert_int(s.pillar_next).is_zero()


func test_respawn_avoids_the_closing_ring() -> void:
	# Arrange: wave 1 started, no pillar down yet
	var cfg := _config()
	var s := _state(cfg)
	s.time_left = cfg.round_seconds - cfg.shrink_every_seconds
	_run(s, 1)
	s.kill(0, -1)

	# Act
	s.respawn(0)

	# Assert: not on any ring 1 tile
	var at := s.player(0).cell
	assert_bool(s.pillar_order.slice(0, s.ring_ends[0]).has(at)).is_false()


func test_same_seed_same_round() -> void:
	# Arrange
	var cfg := MeledakConfig.new()
	cfg.warmup_seconds = 0.0
	var a := MeledakArenaState.new(cfg, SEED)
	var b := MeledakArenaState.new(cfg, SEED)

	# Act: 20 s of seven bots, P1 idle
	for i in 1200:
		a.step([MeledakInput.new()])
		b.step([MeledakInput.new()])

	# Assert
	assert_bool(a.grid == b.grid).is_true()
	for i in a.players.size():
		assert_object(a.player(i).pos).is_equal(b.player(i).pos)
		assert_int(a.player(i).score).is_equal(b.player(i).score)
		assert_int(a.player(i).deaths).is_equal(b.player(i).deaths)
