## Where TOTEM's ships stand for 1 (Main Sendiri), 2 (Lawan Bot, or two
## players) and 3-8 seats (multiplayer): the local player's totem big in the
## middle, the others beside it, nothing off screen or overlapping.
extends GdUnitTestSuite

const SOLO_SCALE := 1.8
const DUEL_SCALE := 1.5
const HERO_SCALE := 1.5
const SIDE_MAX := 1.0
const GAP := 12.0


func _config() -> TotemConfig:
	var c := TotemConfig.new()
	c.solo_scale = SOLO_SCALE
	c.duel_scale = DUEL_SCALE
	c.hero_scale = HERO_SCALE
	c.side_max_scale = SIDE_MAX
	c.lane_gap = GAP
	return c


## Lanes as [left, right] spans, in seat order.
func _spans(l: TotemLayout) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in l.xs.size():
		out.append(Vector2(l.xs[i] - l.widths[i] * 0.5, l.xs[i] + l.widths[i] * 0.5))
	return out


func _assert_on_screen_and_apart(l: TotemLayout) -> void:
	var spans := _spans(l)
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for i in spans.size():
		assert_float(spans[i].x).is_greater_equal(0.0)
		assert_float(spans[i].y).is_less_equal(TotemLayout.W)
		if i > 0:
			assert_float(spans[i].x).is_greater_equal(spans[i - 1].y)


func test_solo_puts_the_one_totem_in_the_middle_at_the_solo_scale() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(1, 0, cfg)

	# Assert
	assert_int(l.xs.size()).is_equal(1)
	assert_float(l.xs[0]).is_equal(TotemLayout.W * 0.5)
	assert_float(l.scales[0]).is_equal(SOLO_SCALE)
	assert_int(l.hero).is_equal(-1)
	_assert_on_screen_and_apart(l)


func test_duel_puts_both_totems_side_by_side_the_same_size_local_on_the_left() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(2, 0, cfg)

	# Assert
	assert_float(l.scales[0]).is_equal(DUEL_SCALE)
	assert_float(l.scales[1]).is_equal(DUEL_SCALE)
	assert_float(l.xs[0]).is_less(TotemLayout.W * 0.5)
	assert_float(l.xs[1]).is_greater(TotemLayout.W * 0.5)
	assert_float(TotemLayout.W * 0.5 - l.xs[0]).is_equal_approx(l.xs[1] - TotemLayout.W * 0.5, 0.001)
	assert_int(l.hero).is_equal(-1)
	_assert_on_screen_and_apart(l)


func test_duel_keeps_the_local_player_on_the_left_when_it_is_the_second_seat() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(2, 1, cfg)

	# Assert
	assert_float(l.xs[1]).is_less(l.xs[0])


func test_eight_seats_put_the_local_totem_big_in_the_middle_and_the_rest_beside_it() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(8, 0, cfg)

	# Assert
	assert_int(l.hero).is_equal(0)
	assert_float(l.xs[0]).is_equal(TotemLayout.W * 0.5)
	assert_float(l.scales[0]).is_equal(HERO_SCALE)
	var left := 0
	for i in range(1, 8):
		assert_float(l.scales[i]).is_less(HERO_SCALE)
		assert_float(l.scales[i]).is_equal(l.scales[1])
		if l.xs[i] < l.xs[0]:
			left += 1
	assert_int(left).is_equal(3)
	_assert_on_screen_and_apart(l)


func test_eight_seats_read_left_to_right_in_slot_order_around_the_local_player() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(8, 0, cfg)

	# Assert: P2 P3 P4 [P1] P5 P6 P7 P8
	for i in range(2, 8):
		assert_float(l.xs[i]).is_greater(l.xs[i - 1] if i != 4 else l.xs[0])
	assert_float(l.xs[3]).is_less(l.xs[0])


func test_three_seats_cap_the_side_totems_at_the_side_scale() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(3, 0, cfg)

	# Assert
	assert_float(l.scales[1]).is_equal(SIDE_MAX)
	assert_float(l.scales[2]).is_equal(SIDE_MAX)
	assert_float(l.xs[1]).is_less(l.xs[0])
	assert_float(l.xs[2]).is_greater(l.xs[0])
	_assert_on_screen_and_apart(l)


func test_every_seat_count_fits_on_screen_without_overlap() -> void:
	# Arrange
	var cfg := _config()

	for n in range(1, 9):
		# Act
		var l := TotemLayout.arrange(n, 0, cfg)

		# Assert
		assert_int(l.xs.size()).is_equal(n)
		_assert_on_screen_and_apart(l)


func test_local_player_in_another_seat_still_stands_in_the_middle() -> void:
	# Arrange
	var cfg := _config()

	# Act
	var l := TotemLayout.arrange(5, 3, cfg)

	# Assert
	assert_int(l.hero).is_equal(3)
	assert_float(l.xs[3]).is_equal(TotemLayout.W * 0.5)
	assert_float(l.scales[3]).is_equal(HERO_SCALE)
	_assert_on_screen_and_apart(l)
