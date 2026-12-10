## MELEDAK's fixed joystick: a finger down on or near the stick grabs it
## (on an arrow it walks at once), the offset from the stick's middle reads
## one of four directions (no flicker along a diagonal) even past the rim,
## and lifting sends the knob back to the middle.
extends GdUnitTestSuite

## A thumb down on the stick's middle.
const THUMB := MeledakTouch.STICK_REST
const MOUSE := -1


func _touch() -> MeledakTouch:
	return auto_free(MeledakTouch.new())


func test_a_push_inside_the_dead_zone_reads_no_direction() -> void:
	var push := Vector2(MeledakTouch.STICK_DEAD - 1.0, 0)

	assert_that(MeledakTouch.stick_direction(push, Vector2i.ZERO)).is_equal(Vector2i.ZERO)


func test_a_push_reads_its_longer_axis() -> void:
	assert_that(MeledakTouch.stick_direction(Vector2(40, 10), Vector2i.ZERO)).is_equal(Vector2i.RIGHT)
	assert_that(MeledakTouch.stick_direction(Vector2(-40, 10), Vector2i.ZERO)).is_equal(Vector2i.LEFT)
	assert_that(MeledakTouch.stick_direction(Vector2(10, -40), Vector2i.ZERO)).is_equal(Vector2i.UP)
	assert_that(MeledakTouch.stick_direction(Vector2(10, 40), Vector2i.ZERO)).is_equal(Vector2i.DOWN)


func test_the_axis_held_keeps_winning_along_a_diagonal() -> void:
	# Arrange: a push a little more down than right.
	var push := Vector2(40, 44)

	# Act / Assert: held right, it stays right; held nothing, it reads down.
	assert_that(MeledakTouch.stick_direction(push, Vector2i.RIGHT)).is_equal(Vector2i.RIGHT)
	assert_that(MeledakTouch.stick_direction(push, Vector2i.ZERO)).is_equal(Vector2i.DOWN)


func test_the_other_axis_takes_over_once_it_clearly_leads() -> void:
	var push := Vector2(40, 40 * MeledakTouch.AXIS_BIAS + 2.0)

	assert_that(MeledakTouch.stick_direction(push, Vector2i.RIGHT)).is_equal(Vector2i.DOWN)


func test_a_finger_on_the_stick_grabs_it_and_the_stick_stays_put() -> void:
	var t := _touch()

	var grabbed := t.press(0, MeledakTouch.STICK_REST)

	assert_bool(grabbed).is_true()
	assert_that(t.direction).is_equal(Vector2i.ZERO)


func test_pressing_straight_on_an_arrow_already_walks_that_way() -> void:
	var t := _touch()

	t.press(0, MeledakTouch.STICK_REST + Vector2(0, -80))

	assert_that(t.direction).is_equal(Vector2i.UP)


func test_a_finger_far_from_the_stick_is_ignored() -> void:
	# Arrange: the middle of the left half, well outside the grab margin.
	var t := _touch()
	var far := Vector2(400, 300)

	# Act
	var grabbed := t.press(0, far)

	# Assert
	assert_bool(grabbed).is_false()
	assert_that(t.direction).is_equal(Vector2i.ZERO)


func test_dragging_the_finger_steers() -> void:
	var t := _touch()
	t.press(0, THUMB)

	t.move(0, THUMB + Vector2(0, -30))

	assert_that(t.direction).is_equal(Vector2i.UP)


func test_the_stick_steers_from_its_fixed_middle_even_past_the_rim() -> void:
	# Arrange
	var t := _touch()
	t.press(0, THUMB)

	# Act: far right, then back to just left of the middle.
	t.move(0, THUMB + Vector2(250, 0))
	var far_right := t.direction
	t.move(0, THUMB + Vector2(-30, 0))

	# Assert: no base dragged along, so a short move back past the middle turns left.
	assert_that(far_right).is_equal(Vector2i.RIGHT)
	assert_that(t.direction).is_equal(Vector2i.LEFT)


func test_lifting_the_finger_sends_the_knob_back_to_the_middle() -> void:
	var t := _touch()
	t.press(0, THUMB)
	t.move(0, THUMB + Vector2(50, 0))

	t.release(0)

	assert_that(t.direction).is_equal(Vector2i.ZERO)
	assert_that(t.stick_finger).is_equal(MeledakTouch.STICK_REST)


func test_another_finger_moving_does_not_steer_the_stick() -> void:
	var t := _touch()
	t.press(0, THUMB)

	t.move(1, THUMB + Vector2(80, 0))

	assert_that(t.direction).is_equal(Vector2i.ZERO)


func test_the_dynamite_button_still_drops_while_the_stick_is_held() -> void:
	# Arrange
	var t := _touch()
	var drops := [0]
	t.dropped.connect(func() -> void: drops[0] += 1)
	t.press(0, THUMB)
	t.move(0, THUMB + Vector2(0, 40))

	# Act
	t.press(1, MeledakTouch.BUTTON_RECT.get_center())

	# Assert
	assert_int(drops[0]).is_equal(1)
	assert_that(t.direction).is_equal(Vector2i.DOWN)


func test_the_mouse_drives_the_stick_like_a_finger() -> void:
	var t := _touch()

	t.press(MOUSE, THUMB)
	t.move(MOUSE, THUMB + Vector2(-40, 0))

	assert_that(t.direction).is_equal(Vector2i.LEFT)
