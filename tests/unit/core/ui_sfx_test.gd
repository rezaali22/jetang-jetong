## UiSfxPlayer.kind_of: which sound a button makes. Plain buttons click only
## inside a click zone (Settings); everywhere else (lobby, menus) they are
## silent, and a mark always wins.
extends GdUnitTestSuite


func test_unmarked_button_outside_a_click_zone_is_silent() -> void:
	# Arrange
	var screen: Control = auto_free(Control.new())
	var button := Button.new()
	screen.add_child(button)

	# Act
	var kind := UiSfxPlayer.kind_of(button)

	# Assert
	assert_int(kind).is_equal(UiSfxPlayer.Kind.NONE)


func test_unmarked_button_deep_inside_a_click_zone_clicks() -> void:
	# Arrange
	var settings: Control = auto_free(Control.new())
	UiSfxPlayer.click_zone(settings)
	var row := HBoxContainer.new()
	settings.add_child(row)
	var button := Button.new()
	row.add_child(button)

	# Act
	var kind := UiSfxPlayer.kind_of(button)

	# Assert
	assert_int(kind).is_equal(UiSfxPlayer.Kind.CLICK)


func test_mark_wins_over_the_click_zone() -> void:
	# Arrange
	var settings: Control = auto_free(Control.new())
	UiSfxPlayer.click_zone(settings)
	var quiet := Button.new()
	var big := Button.new()
	settings.add_child(quiet)
	settings.add_child(big)
	UiSfxPlayer.mark(quiet, UiSfxPlayer.Kind.NONE)
	UiSfxPlayer.mark(big, UiSfxPlayer.Kind.SELECT)

	# Act
	var quiet_kind := UiSfxPlayer.kind_of(quiet)
	var big_kind := UiSfxPlayer.kind_of(big)

	# Assert
	assert_int(quiet_kind).is_equal(UiSfxPlayer.Kind.NONE)
	assert_int(big_kind).is_equal(UiSfxPlayer.Kind.SELECT)


func test_select_mark_outside_a_click_zone_still_plays_select() -> void:
	# Arrange
	var lobby: Control = auto_free(Control.new())
	var go := Button.new()
	lobby.add_child(go)
	UiSfxPlayer.mark(go, UiSfxPlayer.Kind.SELECT)

	# Act
	var kind := UiSfxPlayer.kind_of(go)

	# Assert
	assert_int(kind).is_equal(UiSfxPlayer.Kind.SELECT)
