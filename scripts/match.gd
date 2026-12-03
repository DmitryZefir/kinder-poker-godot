extends RefCounted
## One match. Only place_bid(), play_card() and advance_round() change play state.
## Table controllers and bot policies consume the detached view_for() snapshot.

const R := preload("res://scripts/rules.gd")
enum {BIDDING, PLAYING, ROUND_END, COMPLETE}

var player_count: int
var round_number := 1
var phase := BIDDING
var dealer: int
var actor: int
var leader: int
var indicator := R.NONE
var trump := R.NONE
var hands: Array[Array] = []
var stock: Array[int] = []
var bids: Array[int] = []
var taken: Array[int] = []
var totals: Array[int] = []
var trick: Array[Vector2i] = []
var trick_history: Array[Dictionary] = []
var round_history: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _init(seats: int, seed_value: int) -> void:
	assert(seats >= 3 and seats <= 5, "Kinder Poker requires 3–5 players")
	player_count = seats
	_rng.seed = seed_value
	dealer = _rng.randi_range(0, player_count - 1)
	totals.resize(player_count)
	totals.fill(0)
	_deal()

func _next(seat: int) -> int:
	return (seat + 1) % player_count

func _deal() -> void:
	var deck: Array[int] = []
	deck.assign(range(R.DECK_SIZE))
	for i in range(deck.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var saved := deck[i]
		deck[i] = deck[j]
		deck[j] = saved
	var first := _next(dealer)
	hands.clear()
	for seat in player_count:
		var hand: Array[int] = []
		hands.append(hand)
	var head := 0
	for card_index in R.hand_size(round_number):
		for offset in player_count:
			var seat := (first + offset) % player_count
			hands[seat].append(deck[head])
			head += 1
	indicator = R.NONE
	if R.round_mode(round_number) != R.NO_TRUMP:
		indicator = deck[head]
		head += 1
	stock = deck.slice(head)
	trump = R.trump_suit(round_number, indicator)
	bids.resize(player_count)
	bids.fill(R.NONE)
	taken.resize(player_count)
	taken.fill(0)
	trick.clear()
	trick_history.clear()
	phase = BIDDING
	leader = first
	actor = first

func legal_bids(seat: int) -> Array[int]:
	var options: Array[int] = []
	if phase != BIDDING or seat != actor:
		return options
	var cards_in_round := R.hand_size(round_number)
	options.assign(range(cards_in_round + 1))
	if seat == dealer:
		var bid_total := 0
		for other in player_count:
			if other != dealer:
				bid_total += bids[other]
		options.erase(cards_in_round - bid_total)
	return options

func place_bid(seat: int, bid: int) -> bool:
	if not legal_bids(seat).has(bid):
		return false
	bids[seat] = bid
	actor = _next(seat)
	if seat == dealer:
		phase = PLAYING
	return true

func legal_plays(seat: int) -> Array[Vector2i]:
	if phase != PLAYING or seat != actor:
		return []
	return R.legal_plays(hands[seat], trick, trump)

func play_card(seat: int, move: Vector2i) -> bool:
	if not legal_plays(seat).has(move):
		return false
	hands[seat].erase(move.x)
	trick.append(move)
	if trick.size() < player_count:
		actor = _next(seat)
		return true
	var winner_seat := (leader + R.winner(trick, trump)) % player_count
	trick_history.append({"leader": leader, "winner": winner_seat, "plays": trick.duplicate()})
	taken[winner_seat] += 1
	trick.clear()
	leader = winner_seat
	actor = winner_seat
	if trick_history.size() == R.hand_size(round_number):
		_finish_round()
	return true

func _finish_round() -> void:
	var points: Array[int] = []
	for seat in player_count:
		points.append(R.score(bids[seat], taken[seat], round_number))
		totals[seat] += points[seat]
	round_history.append({"round": round_number, "bids": bids.duplicate(),
		"tricks": taken.duplicate(), "points": points, "totals": totals.duplicate()})
	phase = COMPLETE if round_number == R.ROUND_COUNT else ROUND_END
	actor = R.NONE

func advance_round() -> bool:
	if phase != ROUND_END:
		return false
	round_number += 1
	dealer = _next(dealer)
	_deal()
	return true

## Rebuild a round-boundary checkpoint from validated [bids, tricks] rows.
## Running every deal reproduces the dealer rotation and shuffle RNG stream.
func restore_completed_rounds(rows: Array) -> void:
	assert(round_number == 1 and round_history.is_empty() and rows.size() < R.ROUND_COUNT)
	for row: Array in rows:
		for seat in player_count:
			bids[seat] = int(row[0][seat])
			taken[seat] = int(row[1][seat])
		_finish_round()
		advance_round()

func winners() -> Array[int]:
	var result: Array[int] = []
	if phase == COMPLETE:
		var best: int = totals.max()
		for seat in player_count:
			if totals[seat] == best:
				result.append(seat)
	return result

func view_for(seat: int) -> Dictionary:
	if seat < 0 or seat >= player_count:
		return {}
	var hand: Array[int] = []
	var mode := R.round_mode(round_number)
	if mode != R.DARK or phase != BIDDING:
		hand.assign(hands[seat])
	var hand_counts: Array[int] = []
	for seat_hand in hands:
		hand_counts.append(seat_hand.size())
	return {
		"seat": seat, "player_count": player_count, "round": round_number, "round_mode": mode,
		"phase": phase, "dealer": dealer, "actor": actor, "leader": leader,
		"indicator": indicator, "trump": trump, "hand": hand, "hand_counts": hand_counts,
		"bids": bids.duplicate(), "tricks_won": taken.duplicate(), "totals": totals.duplicate(),
		"trick": trick.duplicate(), "past_tricks": trick_history.duplicate(true),
		"scorecard": round_history.duplicate(true), "legal_bids": legal_bids(seat),
		"legal_plays": legal_plays(seat),
	}
