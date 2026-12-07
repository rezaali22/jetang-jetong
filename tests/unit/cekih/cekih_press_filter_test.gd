## CekihPressFilter: one button per press, chords thrown away, reaction time
## from the button going down. "Spesifikasi Implementasi CEKIH" (2026-12-08):
## Jaringan dan input, Aturan input (CHORD_WINDOW 40 ms).
extends GdUnitTestSuite

const CHORD_WINDOW_MS := 40.0
const SHOWN_AT := 1000.0


## The filter with its cards on screen at SHOWN_AT, and what it sent.
func _filter(sent: Array) -> CekihPressFilter:
	var f := CekihPressFilter.new(CHORD_WINDOW_MS)
	f.pressed.connect(func(lane: int, ms: float) -> void: sent.append([lane, ms]))
	f.cards_shown(SHOWN_AT)
	return f


func test_single_press_is_sent_when_its_window_ends() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act
	f.button_down(1, SHOWN_AT + 500.0)
	f.advance(SHOWN_AT + 500.0 + CHORD_WINDOW_MS)

	# Assert
	assert_array(sent).contains_exactly([[1, 500.0]])


func test_single_press_inside_its_window_is_held() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act
	f.button_down(1, SHOWN_AT + 500.0)
	f.advance(SHOWN_AT + 500.0 + CHORD_WINDOW_MS - 1.0)

	# Assert
	assert_array(sent).is_empty()
	assert_bool(f.is_holding()).is_true()


func test_two_buttons_inside_the_window_send_nothing() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act
	f.button_down(0, SHOWN_AT + 300.0)
	f.button_down(2, SHOWN_AT + 320.0)
	f.advance(SHOWN_AT + 400.0)

	# Assert
	assert_array(sent).is_empty()
	assert_bool(f.is_holding()).is_false()


func test_same_button_twice_inside_the_window_is_one_press() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act
	f.button_down(2, SHOWN_AT + 300.0)
	f.button_down(2, SHOWN_AT + 310.0)
	f.advance(SHOWN_AT + 400.0)

	# Assert
	assert_array(sent).contains_exactly([[2, 300.0]])


func test_second_button_after_the_window_is_its_own_press() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act
	f.button_down(0, SHOWN_AT + 300.0)
	f.button_down(2, SHOWN_AT + 300.0 + CHORD_WINDOW_MS)
	f.advance(SHOWN_AT + 600.0)

	# Assert: the first was sent before the second went down.
	assert_array(sent).contains_exactly([[0, 300.0], [2, 300.0 + CHORD_WINDOW_MS]])


func test_reaction_counts_from_button_down_not_from_sending() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act: sent late (a long frame), still judged by when it went down.
	f.button_down(1, SHOWN_AT + 250.0)
	f.advance(SHOWN_AT + 900.0)

	# Assert
	assert_array(sent).contains_exactly([[1, 250.0]])


func test_press_before_the_first_cards_is_not_taken() -> void:
	# Arrange
	var sent := []
	var f := CekihPressFilter.new(CHORD_WINDOW_MS)
	f.pressed.connect(func(lane: int, ms: float) -> void: sent.append([lane, ms]))

	# Act
	var taken := f.button_down(1, SHOWN_AT)
	f.advance(SHOWN_AT + 100.0)

	# Assert
	assert_bool(taken).is_false()
	assert_array(sent).is_empty()


func test_lock_drops_a_press_still_in_its_window() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)
	f.button_down(1, SHOWN_AT + 300.0)

	# Act
	f.lock()
	f.advance(SHOWN_AT + 400.0)
	var taken := f.button_down(1, SHOWN_AT + 450.0)

	# Assert
	assert_bool(taken).is_false()
	assert_array(sent).is_empty()


func test_new_cards_reset_the_reaction_clock() -> void:
	# Arrange
	var sent := []
	var f := _filter(sent)

	# Act
	f.cards_shown(SHOWN_AT + 2000.0)
	f.button_down(0, SHOWN_AT + 2400.0)
	f.advance(SHOWN_AT + 2500.0)

	# Assert
	assert_array(sent).contains_exactly([[0, 400.0]])


func test_zero_window_sends_at_once() -> void:
	# Arrange
	var sent := []
	var f := CekihPressFilter.new(0.0)
	f.pressed.connect(func(lane: int, ms: float) -> void: sent.append([lane, ms]))
	f.cards_shown(SHOWN_AT)

	# Act
	f.button_down(2, SHOWN_AT + 180.0)

	# Assert
	assert_array(sent).contains_exactly([[2, 180.0]])
