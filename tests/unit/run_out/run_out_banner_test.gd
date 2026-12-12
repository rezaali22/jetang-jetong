## RunOutBanner: "RUN OUT!" stays up for hold_seconds of advance(), then
## hides and says done, once. Its clock only moves through advance().
extends GdUnitTestSuite

const HOLD := 2.0


func _banner() -> RunOutBanner:
	var cfg := RunOutConfig.new()
	cfg.hold_seconds = HOLD
	return auto_free(RunOutBanner.new(cfg))


func _count_done(banner: RunOutBanner) -> Array[int]:
	var hits: Array[int] = [0]
	banner.done.connect(func() -> void: hits[0] += 1)
	return hits


func test_banner_starts_hidden_and_not_counting() -> void:
	# Arrange / Act
	var banner := _banner()

	# Assert
	assert_bool(banner.visible).is_false()
	assert_bool(banner.is_counting()).is_false()


func test_banner_stays_up_before_hold_ends() -> void:
	# Arrange
	var banner := _banner()
	var hits := _count_done(banner)

	# Act
	banner.show_banner()
	banner.advance(HOLD - 0.1)

	# Assert
	assert_bool(banner.visible).is_true()
	assert_bool(banner.is_counting()).is_true()
	assert_int(hits[0]).is_equal(0)


func test_banner_says_done_once_and_hides_after_hold() -> void:
	# Arrange
	var banner := _banner()
	var hits := _count_done(banner)
	banner.show_banner()

	# Act
	banner.advance(HOLD - 0.1)
	banner.advance(0.2)
	banner.advance(5.0)

	# Assert
	assert_int(hits[0]).is_equal(1)
	assert_bool(banner.visible).is_false()
	assert_bool(banner.is_counting()).is_false()


func test_advance_without_show_does_nothing() -> void:
	# Arrange
	var banner := _banner()
	var hits := _count_done(banner)

	# Act
	banner.advance(HOLD * 3.0)

	# Assert
	assert_int(hits[0]).is_equal(0)
	assert_bool(banner.visible).is_false()


func test_stop_cancels_the_pending_done() -> void:
	# Arrange
	var banner := _banner()
	var hits := _count_done(banner)
	banner.show_banner()

	# Act
	banner.stop()
	banner.advance(HOLD * 2.0)

	# Assert
	assert_int(hits[0]).is_equal(0)
	assert_bool(banner.visible).is_false()


func test_show_again_restarts_the_hold() -> void:
	# Arrange
	var banner := _banner()
	var hits := _count_done(banner)
	banner.show_banner()
	banner.advance(HOLD - 0.1)

	# Act
	banner.show_banner()
	banner.advance(HOLD - 0.1)

	# Assert
	assert_int(hits[0]).is_equal(0)
	assert_bool(banner.is_counting()).is_true()
