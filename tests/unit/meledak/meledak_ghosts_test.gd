## MELEDAK's two modes: Main Sendiri (P1 alone against ghosts that never
## drop dynamite; a ghost blown up scores for P1 and comes back, a ghost's
## touch catches P1) and Lawan Bot (the same ghosts plus one bot at the
## picked level).
extends GdUnitTestSuite

const SEED := 4242


## No crates, no warm-up, ghosts that stand still unless a test wants them
## to walk, so every tile is where the test put it.
func _config() -> MeledakConfig:
	var cfg := MeledakConfig.new()
	cfg.crate_chance = 0.0
	cfg.solo_crate_chance = 0.0
	cfg.warmup_seconds = 0.0
	cfg.ghost_speed = 0.0
	return cfg


func _solo(cfg: MeledakConfig, ghosts: int = 1) -> MeledakArenaState:
	return MeledakArenaState.new(cfg, SEED, [true], ghosts, 1)


func _put(s: MeledakArenaState, c: Vector2i) -> void:
	var p := s.player(0)
	p.cell = c
	p.target = c
	p.pos = Vector2(c) + Vector2(0.5, 0.5)
	p.moving = false


func _run(s: MeledakArenaState, ticks: int) -> void:
	for i in ticks:
		s.step([])


func test_solo_round_has_only_p1_and_the_ghosts() -> void:
	# Arrange
	var cfg := MeledakConfig.new()

	# Act
	var s := MeledakArenaState.new(cfg, SEED, [true], cfg.solo_ghost_count, 1)

	# Assert
	assert_int(s.players.size()).is_equal(1)
	assert_bool(s.player(0).is_bot).is_false()
	assert_int(s.ghosts.size()).is_equal(cfg.solo_ghost_count)
	assert_bool(s.is_solo()).is_true()
	for g: MeledakArenaState.Ghost in s.ghosts:
		assert_vector(Vector2(g.cell)).is_equal(cfg.ghost_spawns[g.index % cfg.ghost_spawns.size()])
		assert_int(s.tile_at(g.cell)).is_equal(MeledakArenaState.Tile.EMPTY)


func test_field_without_ghosts_has_bots_and_no_ghosts() -> void:
	# Arrange
	var cfg := MeledakConfig.new()

	# Act
	var s := MeledakArenaState.new(cfg, SEED)

	# Assert
	assert_int(s.players.size()).is_equal(cfg.player_count)
	assert_bool(s.player(1).is_bot).is_true()
	assert_bool(s.is_solo()).is_false()


func test_main_sendiri_mode_is_p1_alone_with_the_ghosts() -> void:
	# Arrange
	var cfg := MeledakConfig.new()

	# Act
	var s := MeledakArenaState.for_mode(cfg, SEED, -1)

	# Assert
	assert_int(s.players.size()).is_equal(1)
	assert_bool(s.player(0).is_bot).is_false()
	assert_int(s.ghosts.size()).is_equal(cfg.solo_ghost_count)
	assert_bool(s.is_solo()).is_true()


func test_lawan_bot_mode_has_the_ghosts_and_one_bot_at_the_picked_level() -> void:
	# Arrange
	var cfg := MeledakConfig.new()
	var level := 2

	# Act
	var s := MeledakArenaState.for_mode(cfg, SEED, level)

	# Assert
	assert_int(s.players.size()).is_equal(1 + cfg.bot_count)
	assert_int(cfg.bot_count).is_equal(1)
	assert_bool(s.player(0).is_bot).is_false()
	assert_bool(s.player(1).is_bot).is_true()
	assert_int(s.bot_difficulty).is_equal(level)
	assert_int(s.ghosts.size()).is_equal(cfg.solo_ghost_count)
	assert_bool(s.is_solo()).is_false()


func test_bots_beside_ghosts_never_start_on_a_ghost_spawn() -> void:
	# Arrange
	var cfg := MeledakConfig.new()
	cfg.bot_count = 3

	# Act
	var s := MeledakArenaState.for_mode(cfg, SEED, 1)

	# Assert
	assert_int(s.players.size()).is_equal(4)
	assert_vector(Vector2(s.player(0).cell)).is_equal(cfg.spawns[0])
	for i in range(1, s.players.size()):
		assert_bool(cfg.ghost_spawns.has(Vector2(s.player(i).cell))).is_false()


func test_blast_on_ghost_scores_for_the_owner() -> void:
	# Arrange
	var s := _solo(_config())
	_put(s, Vector2i(9, 9))
	s.ghost(0).place(Vector2i(3, 3))
	var hits: Array = []
	s.ghost_killed.connect(func(g: int, k: int) -> void: hits.append([g, k]))
	s.bombs.append(MeledakArenaState.Bomb.new(Vector2i(3, 5), 0, 0.01, 2))

	# Act
	_run(s, 10)

	# Assert
	assert_bool(s.ghost(0).alive).is_false()
	assert_int(s.player(0).score).is_equal(s.config.ghost_points)
	assert_int(s.player(0).kills).is_equal(1)
	assert_array(hits).is_equal([[0, 0]])


func test_ghost_touch_catches_player_and_costs_a_point() -> void:
	# Arrange
	var s := _solo(_config())
	_put(s, Vector2i(5, 5))
	s.player(0).score = 2
	s.ghost(0).place(Vector2i(5, 5))
	var killers: Array = []
	s.player_killed.connect(func(_v: int, k: int) -> void: killers.append(k))

	# Act
	_run(s, 1)

	# Assert
	assert_bool(s.player(0).alive).is_false()
	assert_int(s.player(0).score).is_equal(2 - s.config.ghost_catch_penalty)
	assert_array(killers).is_equal([MeledakArenaState.GHOST])


func test_ghost_touch_never_takes_score_below_zero() -> void:
	# Arrange
	var s := _solo(_config())
	_put(s, Vector2i(5, 5))
	s.ghost(0).place(Vector2i(5, 5))

	# Act
	_run(s, 1)

	# Assert
	assert_bool(s.player(0).alive).is_false()
	assert_int(s.player(0).score).is_zero()


func test_ghost_out_of_reach_does_not_catch() -> void:
	# Arrange
	var s := _solo(_config())
	_put(s, Vector2i(5, 5))
	s.ghost(0).place(Vector2i(6, 5))

	# Act
	_run(s, 5)

	# Assert
	assert_bool(s.player(0).alive).is_true()


func test_ghost_comes_back_after_delay_rising_and_harmless() -> void:
	# Arrange
	var s := _solo(_config())
	_put(s, Vector2i(11, 9))
	s.kill_ghost(0, 0)
	var wait := ceili(s.config.ghost_respawn_seconds * s.config.ticks_per_second)
	var hitstop := ceili(s.config.hitstop_seconds * s.config.ticks_per_second)

	# Act (the hit-stop freezes the clock for a few ticks first)
	_run(s, wait - 5)
	var still_gone := not s.ghost(0).alive
	_run(s, hitstop + 10)

	# Assert
	assert_bool(still_gone).is_true()
	assert_bool(s.ghost(0).alive).is_true()
	assert_float(s.ghost(0).rising).is_greater(0.0)
	_put(s, s.ghost(0).cell)
	_run(s, 1)
	assert_bool(s.player(0).alive).is_true()
	s.kill_ghost(0, 0)
	assert_bool(s.ghost(0).alive).is_true()


func test_ghosts_wait_out_the_warmup() -> void:
	# Arrange
	var cfg := _config()
	cfg.warmup_seconds = 3.0
	cfg.ghost_speed = 3.0
	var s := _solo(cfg)
	var start := s.ghost(0).pos
	_put(s, s.ghost(0).cell)

	# Act
	_run(s, 60)

	# Assert
	assert_vector(s.ghost(0).pos).is_equal(start)
	assert_bool(s.player(0).alive).is_true()


func test_chasing_ghost_catches_player_down_a_corridor() -> void:
	# Arrange: row 1 is open floor; this ghost always chases and never dodges.
	var cfg := _config()
	cfg.ghost_speed = 3.0
	cfg.ghost_chase_chance = PackedFloat32Array([1.0])
	cfg.ghost_dodge_chance = 0.0
	var s := _solo(cfg)
	s.ghost(0).place(Vector2i(1, 1))
	_put(s, Vector2i(5, 1))

	# Act: 4 tiles less the touch reach at 3 tiles a second is about 1.1 s.
	_run(s, 90)

	# Assert
	assert_int(s.player(0).deaths).is_equal(1)


func test_pillar_on_ghost_gives_no_points() -> void:
	# Arrange
	var s := _solo(_config())
	_put(s, Vector2i(11, 9))
	s.ghost(0).place(Vector2i(3, 3))
	var f := MeledakArenaState.Falling.new()
	f.cell = Vector2i(3, 3)
	s.falling.append(f)

	# Act
	_run(s, ceili(s.config.pillar_fall_seconds * s.config.ticks_per_second) + 2)

	# Assert
	assert_bool(s.ghost(0).alive).is_false()
	assert_int(s.player(0).score).is_zero()


func test_santai_bot_flees_late_and_sedang_at_once() -> void:
	# Arrange: a bot on a stick 2 s from going off, with nothing else to do
	# than idle; Santai notices only under 0.85 s, Sedang at once.
	var cfg := _config()
	cfg.bot_enemy_bomb_chance = PackedFloat32Array([0.0])
	cfg.bot_crate_bomb_chance = PackedFloat32Array([0.0])
	cfg.bot_hunt_chance = PackedFloat32Array([0.0])
	cfg.bot_idle_chance = PackedFloat32Array([1.0])
	cfg.bot_notice_seconds = PackedFloat32Array([0.85, 99.0])
	var dirs: Array[Vector2i] = []
	for level in 2:
		var s := MeledakArenaState.new(cfg, SEED, [true, false], 0, 2)
		s.bot_difficulty = level
		var bot := s.player(1)
		bot.cell = Vector2i(3, 3)
		bot.target = bot.cell
		bot.pos = Vector2(3.5, 3.5)
		s.bombs.append(MeledakArenaState.Bomb.new(Vector2i(3, 3), 0, 2.0, 2))

		# Act
		dirs.append(MeledakBot.new(s).decide(bot, cfg.tick_seconds()))

	# Assert
	assert_vector(Vector2(dirs[0])).is_equal(Vector2.ZERO)
	assert_vector(Vector2(dirs[1])).is_not_equal(Vector2.ZERO)
