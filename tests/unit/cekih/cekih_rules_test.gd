## CekihRules: dealing, the answer, the score clamp, rank labels and the
## final ranking. "Spesifikasi Implementasi CEKIH" (2026-12-08): Aturan main,
## Model data dan bagi kartu, Aturan skor, Checklist uji (10.000 soal).
extends GdUnitTestSuite

const SEED := 42
## The spec's checklist: "Generate 10.000 soal".
const DEALS := 10000
const POINTS_CORRECT := 10
const POINTS_WRONG := -5
const SCORE_MIN := 0


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	return rng


func _cards(ranks: Array[int]) -> Array[CekihRules.Card]:
	var cards: Array[CekihRules.Card] = []
	for r in ranks:
		cards.append(CekihRules.Card.new(r, CekihRules.Suit.SPADES))
	return cards


func test_deal_many_questions_have_three_distinct_ranks() -> void:
	# Arrange
	var rng := _rng()
	var bad := 0

	# Act
	var previous: CekihRules.Question = null
	for i in DEALS:
		var q := CekihRules.deal(rng, i + 1, previous, 0.0)
		var ranks := {}
		for c in q.cards:
			ranks[c.rank] = true
		if q.cards.size() != CekihRules.LANES or ranks.size() != CekihRules.LANES:
			bad += 1
		previous = q

	# Assert
	assert_int(bad).is_zero()


func test_deal_many_questions_answer_is_the_biggest_card() -> void:
	# Arrange
	var rng := _rng()
	var bad := 0

	# Act
	var previous: CekihRules.Question = null
	for i in DEALS:
		var q := CekihRules.deal(rng, i + 1, previous, 0.0)
		for c in q.cards:
			if c.rank > q.cards[q.answer].rank:
				bad += 1
		previous = q

	# Assert
	assert_int(bad).is_zero()


func test_deal_many_questions_never_repeat_the_previous_one() -> void:
	# Arrange
	var rng := _rng()
	var repeats := 0

	# Act
	var previous: CekihRules.Question = null
	for i in DEALS:
		var q := CekihRules.deal(rng, i + 1, previous, 0.0)
		if q.same_cards_as(previous):
			repeats += 1
		previous = q

	# Assert
	assert_int(repeats).is_zero()


func test_deal_many_questions_ranks_stay_two_to_ace() -> void:
	# Arrange
	var rng := _rng()
	var out_of_range := 0

	# Act
	for i in DEALS:
		for c in CekihRules.deal(rng, i + 1, null, 0.0).cards:
			if c.rank < CekihRules.RANK_MIN or c.rank > CekihRules.RANK_MAX:
				out_of_range += 1

	# Assert
	assert_int(out_of_range).is_zero()


func test_deal_question_keeps_its_id_and_deal_time() -> void:
	# Act
	var q := CekihRules.deal(_rng(), 7, null, 1234.0)

	# Assert
	assert_int(q.id).is_equal(7)
	assert_float(q.dealt_at_ms).is_equal(1234.0)


func test_answer_of_ace_beats_king_in_any_lane() -> void:
	# Arrange: 2 < ... < 10 < J < Q < K < A, suits never matter.
	var left := _cards([14, 13, 2])
	var right := _cards([10, 13, 14])

	# Act / Assert
	assert_int(CekihRules.answer_of(left)).is_equal(0)
	assert_int(CekihRules.answer_of(right)).is_equal(2)


func test_add_score_wrong_at_zero_stays_zero() -> void:
	assert_int(CekihRules.add_score(0, POINTS_WRONG, SCORE_MIN)).is_equal(0)


func test_add_score_wrong_below_five_clamps_to_zero() -> void:
	assert_int(CekihRules.add_score(3, POINTS_WRONG, SCORE_MIN)).is_equal(0)


func test_add_score_wrong_above_five_takes_five() -> void:
	assert_int(CekihRules.add_score(20, POINTS_WRONG, SCORE_MIN)).is_equal(15)


func test_add_score_right_adds_ten() -> void:
	assert_int(CekihRules.add_score(15, POINTS_CORRECT, SCORE_MIN)).is_equal(25)


func test_rank_text_face_cards_show_letters() -> void:
	assert_str(CekihRules.rank_text(2)).is_equal("2")
	assert_str(CekihRules.rank_text(10)).is_equal("10")
	assert_str(CekihRules.rank_text(11)).is_equal("J")
	assert_str(CekihRules.rank_text(12)).is_equal("Q")
	assert_str(CekihRules.rank_text(13)).is_equal("K")
	assert_str(CekihRules.rank_text(14)).is_equal("A")


func test_ranking_highest_score_comes_first() -> void:
	# Arrange
	var scores := PackedInt32Array([5, 30, 10])
	var slots := PackedInt32Array([1, 2, 3])

	# Act
	var r := CekihRules.ranking(scores, slots)

	# Assert: Vector2i(index, place)
	assert_array(r).contains_exactly([Vector2i(1, 1), Vector2i(2, 2), Vector2i(0, 3)])


func test_ranking_equal_scores_share_a_place_in_slot_order() -> void:
	# Arrange: slots 1 and 3 tie on 10, so the next place is 4, not 3.
	var scores := PackedInt32Array([10, 30, 10, 5])
	var slots := PackedInt32Array([1, 2, 3, 4])

	# Act
	var r := CekihRules.ranking(scores, slots)

	# Assert
	assert_array(r).contains_exactly([Vector2i(1, 1), Vector2i(0, 2), Vector2i(2, 2), Vector2i(3, 4)])
