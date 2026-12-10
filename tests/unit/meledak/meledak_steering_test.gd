## MeledakArenaState steering help for human players: pushing into a wall
## slides toward the nearest open lane (a tie keeps the way the player was
## walking), and a turn pressed just past a crossing steps back into it.
## Board: no crates, so only walls and the pillars on even/even tiles; row 1
## is an open lane and (2, 2), (4, 2) are pillars.
extends GdUnitTestSuite

const SEED := 4242
## Enough ticks at 60/s and 4 tiles/s to walk three tiles.
const WALK_TICKS := 45


func _state(cfg: MeledakConfig = null) -> MeledakArenaState:
	if cfg == null:
		cfg = MeledakConfig.new()
	cfg.crate_chance = 0.0
	cfg.warmup_seconds = 0.0
	cfg.player_count = 1
	return MeledakArenaState.new(cfg, SEED, [true])


## Player 0 standing on [param c], having last walked [param dir].
func _stand(s: MeledakArenaState, c: Vector2i, dir: Vector2i) -> void:
	var p := s.player(0)
	p.cell = c
	p.target = c
	p.pos = Vector2(c) + Vector2(0.5, 0.5)
	p.moving = false
	p.dir = dir


func _hold(s: MeledakArenaState, dir: Vector2i, ticks: int) -> void:
	var inp := MeledakInput.new()
	inp.press_direction(dir)
	for i in ticks:
		s.step([inp])


func test_pushing_into_a_pillar_slides_on_the_way_it_was_walking() -> void:
	# Arrange: walked right onto (2, 1); the pillar (2, 2) is below.
	var s := _state()
	_stand(s, Vector2i(2, 1), Vector2i.RIGHT)

	# Act
	_hold(s, Vector2i.DOWN, WALK_TICKS)

	# Assert: it went one tile right and down the lane there.
	assert_int(s.player(0).cell.x).is_equal(3)
	assert_int(s.player(0).cell.y).is_greater(1)


func test_a_tie_with_no_sideways_walk_does_not_move() -> void:
	# Arrange: lanes open both left and right of the pillar, and the last
	# walk was down into it.
	var s := _state()
	_stand(s, Vector2i(2, 1), Vector2i.DOWN)

	# Act
	_hold(s, Vector2i.DOWN, WALK_TICKS)

	# Assert
	assert_that(s.player(0).cell).is_equal(Vector2i(2, 1))


func test_slides_to_the_only_open_side() -> void:
	# Arrange: a crate blocks the left, and the last walk was down.
	var s := _state()
	s.set_tile(Vector2i(1, 1), MeledakArenaState.Tile.CRATE)
	_stand(s, Vector2i(2, 1), Vector2i.DOWN)

	# Act
	_hold(s, Vector2i.DOWN, WALK_TICKS)

	# Assert
	assert_int(s.player(0).cell.x).is_equal(3)
	assert_int(s.player(0).cell.y).is_greater(1)


func test_no_slide_when_the_assist_is_off() -> void:
	# Arrange
	var cfg := MeledakConfig.new()
	cfg.lane_assist_tiles = 0
	var s := _state(cfg)
	_stand(s, Vector2i(2, 1), Vector2i.RIGHT)

	# Act
	_hold(s, Vector2i.DOWN, WALK_TICKS)

	# Assert
	assert_that(s.player(0).cell).is_equal(Vector2i(2, 1))


func test_a_turn_pressed_just_past_a_crossing_steps_back_into_it() -> void:
	# Arrange: 0.2 tiles past the crossing (3, 1), walking right toward
	# (4, 1), which has a pillar below it.
	var s := _state()
	var p := s.player(0)
	p.cell = Vector2i(3, 1)
	p.target = Vector2i(4, 1)
	p.pos = Vector2(3.7, 1.5)
	p.moving = true
	p.dir = Vector2i.RIGHT

	# Act
	_hold(s, Vector2i.DOWN, WALK_TICKS)

	# Assert: back to column 3 and down its lane.
	assert_int(p.cell.x).is_equal(3)
	assert_int(p.cell.y).is_greater(1)


func test_a_turn_pressed_well_past_a_crossing_takes_the_next_one() -> void:
	# Arrange: half a tile past (3, 1), beyond the late-turn window.
	var s := _state()
	var p := s.player(0)
	p.cell = Vector2i(3, 1)
	p.target = Vector2i(4, 1)
	p.pos = Vector2(4.0, 1.5)
	p.moving = true
	p.dir = Vector2i.RIGHT

	# Act
	_hold(s, Vector2i.DOWN, WALK_TICKS)

	# Assert: it kept going right past the pillar into column 5.
	assert_int(p.cell.x).is_equal(5)
	assert_int(p.cell.y).is_greater(1)
