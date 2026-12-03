extends SceneTree

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
var checks := 0
var failures := 0
var matches := 0
var tricks := 0
var dark_observed := 0
var seven_indicator_observed := 0
var seven_modes := [0, 0, 0]

func check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		if failures <= 20:
			printerr("FAIL: ", label)
	return condition

func _initialize() -> void:
	_opening()
	for n in [3, 4, 5]:
		var starting_dealers := {}
		for seed_value in range(32):
			starting_dealers[Match.new(n, seed_value).dealer] = true
			_run_match(n, seed_value)
		check(starting_dealers.size() == n, "all seats can win the opening dealer draw")
	check(matches == 96, "all seeded matches complete")
	check(dark_observed == 288, "all Dark rounds checked")
	check(seven_indicator_observed > 0, "revealed 7 of spades observed")
	check(seven_modes[R.WIN] > 0 and seven_modes[R.DISCARD] > 0, "both 7 of spades modes exercised")
	print("Simulated %d complete matches, %d tricks" % [matches, tricks])
	print("RESULT match: %d checks, %d failed" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _opening() -> void:
	var game := Match.new(3, 530)
	var replay := Match.new(3, 530)
	check(game.dealer == replay.dealer and game.hands == replay.hands and game.indicator == replay.indicator, "opening deterministic")
	var actor := game.actor
	var view := game.view_for(actor)
	check(view["hand"] == game.hands[actor] and not view.has("hands") and not view.has("stock"), "view shows only this seat's hand")
	view["hand"].clear()
	view["bids"][actor] = 4
	check(game.view_for(actor)["hand"].size() == 1 and game.bids[actor] == -1, "view is independent of authoritative state")
	check(not game.place_bid(game.dealer, 1) and not game.place_bid(actor, -1) and not game.place_bid(actor, 2), "out of turn and out of range bidding rejected")
	check(not game.play_card(actor, Vector2i(game.hands[actor][0], R.NORMAL)), "cannot play while bidding")
	check(not game.advance_round(), "cannot skip a round")
	check(game.place_bid(actor, 0), "first player can bid zero")
	check(game.place_bid(game.actor, 0), "second player can bid zero")
	check(game.actor == game.dealer and game.legal_bids(game.dealer) == [0], "dealer cannot equal number of tricks")
	check(not game.place_bid(game.dealer, 1), "forbidden dealer bid rejected")
	check(game.place_bid(game.dealer, 0) and game.actor == actor, "underbid permitted and left of dealer leads")
	check(not game.play_card(game.dealer, game.legal_plays(actor)[0]), "out of turn play rejected")
	var first_move := game.legal_plays(actor)[0]
	check(not game.play_card(actor, Vector2i(first_move.x, 70)), "invalid play mode rejected")
	check(not game.play_card(actor, Vector2i(-1, R.NORMAL)), "unknown card rejected")
	var high := Match.new(3, 530)
	high.place_bid(high.actor, 1)
	high.place_bid(high.actor, 1)
	check(high.legal_bids(high.dealer) == [0, 1], "dealer can bid above trick count")

func _run_match(n: int, seed_value: int) -> void:
	var game := Match.new(n, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = 982 + seed_value
	var previous_dealer := game.dealer
	var ledger: Array[int] = []
	ledger.resize(n)
	ledger.fill(0)
	for round_no in range(1, 29):
		var card_count := R.hand_size(round_no)
		var first := (game.dealer + 1) % n
		check(game.dealer == (previous_dealer + 1) % n or round_no == 1, "dealer rotates left")
		previous_dealer = game.dealer
		check(game.round_number == round_no and game.phase == Match.BIDDING and game.actor == first, "round starts in bidding")
		check(game.round_history.size() == round_no - 1, "completed rounds retained in scorecard")
		var hidden := R.round_mode(round_no) == R.DARK
		var no_trump_round := R.round_mode(round_no) == R.NO_TRUMP
		check((game.indicator == -1) == no_trump_round, "indicator exists outside No Trump mode")
		if game.indicator == R.SEVEN_SPADES:
			seven_indicator_observed += 1
			check(game.trump == -1, "7 of spades on indicator means no trump")
		elif no_trump_round:
			check(game.trump == -1, "No Trump rounds have no trump")
		else:
			check(game.trump == R.suit(game.indicator), "trump matches indicator")
		if hidden:
			dark_observed += 1
		for turn in n:
			var seat := (first + turn) % n
			var view := game.view_for(seat)
			check(view["indicator"] == game.indicator and view["trump"] == game.trump, "trump shown when bidding")
			check(view["hand"].size() == (0 if hidden else card_count), "own hand visibility while bidding")
			check(not view.has("hands") and not view.has("stock"), "bid view cannot see other hands or stock")
			var allowed := game.legal_bids(seat)
			if not check(game.actor == seat and not allowed.is_empty(), "bidding order and legal options"):
				return
			var bid := allowed[rng.randi_range(0, allowed.size() - 1)]
			if not check(game.place_bid(seat, bid), "legal bid is accepted"):
				return
		check(game.phase == Match.PLAYING and game.actor == first and game.bids.reduce(func(a: int, b: int) -> int: return a + b, 0) != card_count, "bids locked before first lead")
		for seat in n:
			check(game.view_for(seat)["hand"].size() == card_count, "own hand shown after bidding")
		check(_conserves_deck(game), "deck conserved after deal")
		var lead := first
		for trick_no in card_count:
			for turn in n:
				var seat := (lead + turn) % n
				var legal := game.legal_plays(seat)
				if not check(game.actor == seat and not legal.is_empty(), "card play stays in seat order"):
					return
				var move := legal[rng.randi_range(0, legal.size() - 1)]
				if move.x == R.SEVEN_SPADES:
					seven_modes[move.y] += 1
				if not check(game.play_card(seat, move), "legal play is accepted"):
					return
				check(_conserves_deck(game), "deck conserved after each play")
			var entry: Dictionary = game.trick_history[trick_no]
			var winning_offset := R.winner(entry["plays"], game.trump)
			lead = (lead + winning_offset) % n
			tricks += 1
			check(entry["winner"] == lead and game.taken[lead] > 0, "winner collects trick and leads next")
		check(game.taken.reduce(func(a: int, b: int) -> int: return a + b, 0) == card_count, "one winner per trick")
		var result: Dictionary = game.round_history.back()
		for seat in n:
			var points := R.score(game.bids[seat], game.taken[seat], round_no)
			ledger[seat] += points
			check(result["bids"][seat] == game.bids[seat] and result["tricks"][seat] == game.taken[seat] and result["points"][seat] == points, "round ledger records bid, tricks, and points")
		check(ledger == game.totals, "totals add round scores exactly once")
		if round_no < 28:
			check(game.phase == Match.ROUND_END and game.winners().is_empty(), "round end not match end")
			if not check(game.advance_round(), "can advance completed round"):
				return
	check(game.phase == Match.COMPLETE and not game.advance_round(), "match ends at 28 rounds")
	var highest: int = ledger.max()
	var expected_winners: Array[int] = []
	for seat in n:
		if ledger[seat] == highest:
			expected_winners.append(seat)
	check(game.winners() == expected_winners, "all highest-scoring seats share win")
	matches += 1

func _conserves_deck(game: Match) -> bool:
	var mask: int = 0
	var cards: Array[int] = game.stock.duplicate()
	if game.indicator != R.NONE:
		cards.append(game.indicator)
	for hand in game.hands:
		cards.append_array(hand)
	for move in game.trick:
		cards.append(move.x)
	for entry in game.trick_history:
		for move: Vector2i in entry["plays"]:
			cards.append(move.x)
	if cards.size() != 52:
		return false
	for id in cards:
		if id < 0 or id >= 52:
			return false
		mask |= 1 << id
	return mask == (1 << 52) - 1
