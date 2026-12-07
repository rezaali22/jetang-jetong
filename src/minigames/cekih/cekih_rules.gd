## CEKIH's rules as plain logic (no nodes, no clock): the cards, dealing a
## question, the score clamp and the final ranking. Implements "Spesifikasi
## Implementasi CEKIH" (2026-12-08): Aturan main 1-9, Model data dan bagi
## kartu, Aturan skor.
##
## A question is 3 cards with 3 different ranks (suits are free); the answer
## is the lane of the biggest rank. 2 < 3 < ... < 10 < J < Q < K < A, suits
## never matter, so there is never a tie.
##
## Example:
##   var rng := RandomNumberGenerator.new()
##   var q := CekihRules.deal(rng, 1, null, 0)
##   print(q.cards[q.answer].rank)            # the biggest of the three
##   var s := CekihRules.add_score(0, -5, 0)  # 0: a score never goes below 0
class_name CekihRules
extends RefCounted

enum Suit { SPADES, HEARTS, DIAMONDS, CLUBS }

const RANK_MIN := 2
## The ace, the biggest card.
const RANK_MAX := 14
const LANES := 3
## How many deals [method deal] tries before it gives up avoiding a repeat
## of the previous question (a repeat after this many tries is vanishingly
## unlikely: 1 in 1.4 million per try).
const MAX_REDEALS := 16


## One playing card. 11 = J, 12 = Q, 13 = K, 14 = A.
class Card:
	extends RefCounted

	var rank: int
	var suit: Suit

	func _init(p_rank: int, p_suit: Suit) -> void:
		rank = p_rank
		suit = p_suit

	## True for hearts and diamonds.
	func is_red() -> bool:
		return suit == Suit.HEARTS or suit == Suit.DIAMONDS

	## Same rank and suit.
	func same_as(other: Card) -> bool:
		return other != null and rank == other.rank and suit == other.suit


## One question: 3 cards in lanes 0 (left, red), 1 (middle, blue) and
## 2 (right, green). [member answer] is known to the server only; what goes
## to the screens is the id, the cards and [member dealt_at_ms].
class Question:
	extends RefCounted

	var id: int
	var cards: Array[Card] = []
	## The lane of the biggest card.
	var answer: int
	## Server time the cards were dealt.
	var dealt_at_ms: float

	## Same cards in the same lanes as [param other].
	func same_cards_as(other: Question) -> bool:
		if other == null or other.cards.size() != cards.size():
			return false
		for i in cards.size():
			if not cards[i].same_as(other.cards[i]):
				return false
		return true


## A new question with id [param id], dealt at [param now_ms]: 3 different
## ranks, a random suit each, in random lanes. Never the same cards in the
## same lanes as [param previous] (null for the first question).
static func deal(rng: RandomNumberGenerator, id: int, previous: Question, now_ms: float) -> Question:
	var q := Question.new()
	q.id = id
	q.dealt_at_ms = now_ms
	for _try in MAX_REDEALS:
		q.cards = _three_cards(rng)
		if not q.same_cards_as(previous):
			break
	q.answer = answer_of(q.cards)
	return q


## The lane of the biggest rank in [param cards] (-1 when empty).
static func answer_of(cards: Array[Card]) -> int:
	var best := -1
	for i in cards.size():
		if best < 0 or cards[i].rank > cards[best].rank:
			best = i
	return best


## [param score] moved by [param delta], never below [param minimum].
static func add_score(score: int, delta: int, minimum: int) -> int:
	return maxi(minimum, score + delta)


## What a card shows for [param rank]: "2".."10", "J", "Q", "K", "A".
static func rank_text(rank: int) -> String:
	match rank:
		11:
			return "J"
		12:
			return "Q"
		13:
			return "K"
		14:
			return "A"
	return str(rank)


## The final places for [param scores] (one per participant; [param slots]
## in the same order): highest score first; equal scores share a place
## (1, 1, 3) and are listed by slot number. Each entry is
## Vector2i(index into the arrays, place).
static func ranking(scores: PackedInt32Array, slots: PackedInt32Array) -> Array[Vector2i]:
	var order: Array[int] = []
	for i in scores.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if scores[a] != scores[b]:
			return scores[a] > scores[b]
		return slots[a] < slots[b])
	var result: Array[Vector2i] = []
	for k in order.size():
		var i := order[k]
		var place := k + 1
		if k > 0 and scores[i] == scores[order[k - 1]]:
			place = result[k - 1].y
		result.append(Vector2i(i, place))
	return result


static func _three_cards(rng: RandomNumberGenerator) -> Array[Card]:
	var ranks: Array[int] = []
	while ranks.size() < LANES:
		var r := rng.randi_range(RANK_MIN, RANK_MAX)
		if not ranks.has(r):
			ranks.append(r)
	# The ranks came out in random order already: lane i gets ranks[i].
	var cards: Array[Card] = []
	for r in ranks:
		cards.append(Card.new(r, rng.randi_range(0, Suit.size() - 1) as Suit))
	return cards
