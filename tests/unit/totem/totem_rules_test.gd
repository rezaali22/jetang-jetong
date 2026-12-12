## TotemRules: the colour order every seat unloads (never more than three of
## a colour in a row, the same order from the same seed) and the ranking
## (finishers by time, then fewest containers left, then fewest misses,
## exact ties share a place). From the prototype's makeColors() and standings().
extends GdUnitTestSuite

const BLOCKS := 50
const MAX_RUN := 3
const SEEDS := 200


func _rng(n: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	return rng


# --- Colours --------------------------------------------------------------------

func test_make_colors_gives_one_colour_per_container() -> void:
	# Arrange
	var rng := _rng(1)

	# Act
	var colors := TotemRules.make_colors(rng, BLOCKS, MAX_RUN)

	# Assert
	assert_int(colors.size()).is_equal(BLOCKS)
	for c in colors:
		assert_int(c).is_between(0, TotemRules.LANES - 1)


func test_make_colors_never_runs_one_colour_past_the_limit() -> void:
	# Arrange
	var longest := 0

	# Act
	for n in SEEDS:
		longest = maxi(longest, TotemRules.longest_run(TotemRules.make_colors(_rng(n), BLOCKS, MAX_RUN)))

	# Assert
	assert_int(longest).is_less_equal(MAX_RUN)


func test_make_colors_with_a_limit_of_one_never_repeats_a_neighbour() -> void:
	# Arrange
	var longest := 0

	# Act
	for n in SEEDS:
		longest = maxi(longest, TotemRules.longest_run(TotemRules.make_colors(_rng(n), BLOCKS, 1)))

	# Assert
	assert_int(longest).is_equal(1)


func test_make_colors_same_seed_gives_the_same_order() -> void:
	# Arrange
	var a := _rng(42)
	var b := _rng(42)

	# Act
	var first := TotemRules.make_colors(a, BLOCKS, MAX_RUN)
	var second := TotemRules.make_colors(b, BLOCKS, MAX_RUN)

	# Assert
	assert_bool(first == second).is_true()


func test_longest_run_counts_the_longest_stretch() -> void:
	# Arrange: two reds, three blues, one green.
	var colors := PackedByteArray([0, 0, 1, 1, 1, 2])

	# Act
	var run := TotemRules.longest_run(colors)

	# Assert
	assert_int(run).is_equal(3)


# --- Ranking --------------------------------------------------------------------
# Each result is Vector3i(finish ms or -1, containers left, misses).

func test_ranks_put_a_finisher_above_any_seat_that_did_not_finish() -> void:
	# Arrange: an unfinished seat with no misses, a slow finisher with many.
	var results: Array[Vector3i] = [Vector3i(-1, 1, 0), Vector3i(29000, 0, 9)]

	# Act
	var r := TotemRules.ranks(results)

	# Assert
	assert_int(r[0]).is_equal(2)
	assert_int(r[1]).is_equal(1)


func test_ranks_order_finishers_by_time_not_misses() -> void:
	# Arrange
	var results: Array[Vector3i] = [Vector3i(15000, 0, 0), Vector3i(12000, 0, 9)]

	# Act
	var r := TotemRules.ranks(results)

	# Assert
	assert_int(r[0]).is_equal(2)
	assert_int(r[1]).is_equal(1)


func test_ranks_order_unfinished_by_containers_left_then_misses() -> void:
	# Arrange
	var results: Array[Vector3i] = [Vector3i(-1, 10, 0), Vector3i(-1, 5, 8), Vector3i(-1, 5, 2)]

	# Act
	var r := TotemRules.ranks(results)

	# Assert
	assert_int(r[0]).is_equal(3)
	assert_int(r[1]).is_equal(2)
	assert_int(r[2]).is_equal(1)


func test_ranks_share_a_place_on_an_exact_tie_and_skip_the_next() -> void:
	# Arrange
	var results: Array[Vector3i] = [Vector3i(-1, 5, 2), Vector3i(-1, 5, 2), Vector3i(-1, 9, 0)]

	# Act
	var r := TotemRules.ranks(results)

	# Assert
	assert_int(r[0]).is_equal(1)
	assert_int(r[1]).is_equal(1)
	assert_int(r[2]).is_equal(3)


func test_ranks_part_the_same_finish_time_by_fewer_misses() -> void:
	# Arrange: the prototype's cmp falls through to misses on equal times.
	var results: Array[Vector3i] = [Vector3i(14000, 0, 3), Vector3i(14000, 0, 1)]

	# Act
	var r := TotemRules.ranks(results)

	# Assert
	assert_int(r[0]).is_equal(2)
	assert_int(r[1]).is_equal(1)
