## The intro's words and descriptions: a description's own "!" or "." is not
## doubled, and how description rows from the database are read and picked
## by language (MinigameIntroConfig, MinigameIntroTexts).
extends GdUnitTestSuite


func test_title_words_shout_the_last_word_once() -> void:
	# Arrange
	var text := "Tekan kartu paling besar"

	# Act
	var maze := MinigameIntroConfig.title_words(text, true)
	var bomb := MinigameIntroConfig.title_words(text, false)

	# Assert
	assert_array(Array(maze)).contains_exactly(["TEKAN", "KARTU", "PALING", "BESAR!!"])
	assert_array(Array(bomb)).contains_exactly(["TEKAN", "KARTU", "PALING", "BESAR!"])


func test_title_words_replace_the_texts_own_end_mark() -> void:
	# Arrange
	var typed_with_marks := ["Hit the highest card!", "Hit the highest card.", "Hit the highest card ?"]

	# Act
	var results: Array = []
	for t: String in typed_with_marks:
		results.append(Array(MinigameIntroConfig.title_words(t, true)))

	# Assert
	for words: Array in results:
		assert_array(words).contains_exactly(["HIT", "THE", "HIGHEST", "CARD!!"])


func test_title_words_of_nothing_is_a_question_mark() -> void:
	# Act
	var words := MinigameIntroConfig.title_words("   ", false)

	# Assert
	assert_array(Array(words)).contains_exactly(["?!"])


func test_parse_rows_keeps_filled_texts_and_skips_bad_rows() -> void:
	# Arrange
	var rows: Array = [
		{"id": "cekih", "intro_id": " Tekan kartu paling besar ", "intro_en": "Hit the highest card"},
		{"id": "egrang", "intro_id": null, "intro_en": ""},
		{"id": "lempar_sandal", "intro_id": "Lempar sandalnya", "intro_en": null},
		{"intro_id": "no id"},
		"not a row",
	]

	# Act
	var texts := MinigameIntroTexts.parse_rows(rows)

	# Assert
	assert_array(texts.keys()).contains_exactly_in_any_order(["cekih", "lempar_sandal"])
	assert_str(texts["cekih"]["id"]).is_equal("Tekan kartu paling besar")
	assert_str(texts["cekih"]["en"]).is_equal("Hit the highest card")
	assert_bool(texts["lempar_sandal"].has("en")).is_false()


func test_pick_uses_the_language_then_indonesian_then_nothing() -> void:
	# Arrange
	var both := {"id": "Tekan kartu paling besar", "en": "Hit the highest card"}
	var only_id := {"id": "Lempar sandalnya"}

	# Act / Assert
	assert_str(MinigameIntroTexts.pick(both, "en_US")).is_equal("Hit the highest card")
	assert_str(MinigameIntroTexts.pick(both, "id")).is_equal("Tekan kartu paling besar")
	assert_str(MinigameIntroTexts.pick(only_id, "en")).is_equal("Lempar sandalnya")
	assert_str(MinigameIntroTexts.pick({}, "en")).is_empty()


func test_parse_rows_with_the_name_prefix_reads_the_name_columns() -> void:
	# Arrange
	var rows: Array = [
		{"id": "cekih", "name_id": "Cekih", "name_en": "Cekih", "intro_id": "Tekan kartu paling besar"},
		{"id": "sambal_pedas", "name_id": "Sambal Pedas", "name_en": " "},
	]

	# Act
	var names := MinigameIntroTexts.parse_rows(rows, MinigameIntroTexts.NAME_PREFIX)

	# Assert
	assert_array(names.keys()).contains_exactly_in_any_order(["cekih", "sambal_pedas"])
	assert_str(names["sambal_pedas"]["id"]).is_equal("Sambal Pedas")
	assert_bool(names["sambal_pedas"].has("en")).is_false()


func test_catalog_name_of_prefers_the_database_then_the_translation() -> void:
	# Arrange
	var catalog := MinigameCatalog.new()
	catalog.name_lookup = func(id: String, _locale: String) -> String:
		return "Dari DB" if id == "cekih" else ""

	# Act / Assert
	assert_str(catalog.name_of("cekih")).is_equal("Dari DB")
	assert_str(catalog.name_of("no_such_game")).is_equal(MinigameCatalog.name_key("no_such_game"))
