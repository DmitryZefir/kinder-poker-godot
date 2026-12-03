extends RefCounted
## Pure, deterministic rules. Card IDs: suit × 13 + (rank − 2).
## A play is Vector2i(card_id, mode); tricks are stored in play order.

enum {CLUBS, DIAMONDS, HEARTS, SPADES}
enum {REGULAR, DARK, NO_TRUMP, GOLD}
enum {NORMAL, WIN, DISCARD}
const NONE := -1
const DECK_SIZE := 52
const SEVEN_SPADES := SPADES * 13 + 5
const HAND_SIZES := [1,2,3,4,5,6,7,8,9,9,9,8,7,6,5,4,3,2,1,9,9,9,9,9,9,9,9,9]
const ROUND_COUNT := 28

static func card(card_suit: int, card_rank: int) -> int:
	return card_suit * 13 + card_rank - 2

@warning_ignore("integer_division")
static func suit(id: int) -> int:
	return id / 13

static func rank(id: int) -> int:
	return id % 13 + 2

static func hand_size(round_number: int) -> int:
	return HAND_SIZES[round_number - 1]

static func round_mode(round_number: int) -> int:
	if round_number <= 19:
		return REGULAR
	if round_number <= 22:
		return DARK
	if round_number <= 25:
		return NO_TRUMP
	return GOLD

static func multiplier(round_number: int) -> int:
	match round_mode(round_number):
		REGULAR: return 1
		GOLD: return 5
		_: return 2

static func score(bid: int, won: int, round_number: int) -> int:
	if won > bid:
		return won
	if bid == 0:
		return 5
	var units := won - bid if won < bid else won
	return 10 * units * multiplier(round_number)

static func trump_suit(round_number: int, indicator: int) -> int:
	if indicator == NONE or indicator == SEVEN_SPADES or round_mode(round_number) == NO_TRUMP:
		return NONE
	return suit(indicator)

static func legal_plays(hand: Array[int], trick: Array[Vector2i], trump: int) -> Array[Vector2i]:
	var eligible := hand
	if not trick.is_empty():
		var lead := trick[0]
		if lead.y == WIN:
			var trumps := _of_suit(hand, trump)
			if not trumps.is_empty():
				eligible = [trumps.max()]
		else:
			var follow := _of_suit(hand, suit(lead.x))
			var trumps := _of_suit(hand, trump)
			if not follow.is_empty():
				eligible = follow
			elif not trumps.is_empty():
				eligible = trumps
	var result: Array[Vector2i] = []
	for id in eligible:
		if id == SEVEN_SPADES:
			result.append(Vector2i(id, WIN))
			result.append(Vector2i(id, DISCARD))
		else:
			result.append(Vector2i(id, NORMAL))
	return result

static func _of_suit(hand: Array[int], wanted: int) -> Array[int]:
	var result: Array[int] = []
	if wanted != NONE:
		for id in hand:
			if suit(id) == wanted:
				result.append(id)
	return result

## Returns the winning offset from the leader for a complete legal trick.
static func winner(trick: Array[Vector2i], trump: int) -> int:
	var led := suit(trick[0].x)
	var best := NONE
	var best_value := NONE
	for i in trick.size():
		var move := trick[i]
		if move.y == WIN:
			return i
		if move.y == DISCARD:
			continue
		var played_suit := suit(move.x)
		var value := rank(move.x)
		if played_suit == trump:
			value += 13
		elif played_suit != led:
			continue
		if value > best_value:
			best = i
			best_value = value
	if best != NONE:
		return best
	# Only a discarded 7♠ can leave a legal trick without a candidate.
	var fallback := suit(trick[1].x)
	best = 1
	for i in range(2, trick.size()):
		if suit(trick[i].x) == fallback and trick[i].x > trick[best].x:
			best = i
	return best
