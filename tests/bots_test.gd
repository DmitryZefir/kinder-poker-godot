extends SceneTree

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
const Bots := preload("res://scripts/opponents.gd")
var checks := 0
var failures := 0
var choices_seen: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 12:
			printerr("FAIL: ", label)

func _initialize() -> void:
	_scenarios()
	var finished := 0
	for seats in range(3, 6):
		for i in 16:
			if _match(seats, 1400 + i):
				finished += 1
	expect(finished == 48, "all bot-only matches reached round 28")
	for i in choices_seen.size():
		expect(choices_seen[i] > 0, "persona played in the seeded sweep: " + Bots.IDS[i])
	print("Completed %d bot-only matches" % finished)
	print("RESULT bots: %d checks, %d failed" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _lead(hand: Array[int], need: int = 1) -> Dictionary:
	return {
		"seat": 0, "player_count": 4, "trump": R.NONE, "indicator": R.NONE, "leader": 0,
		"round": 9, "round_mode": R.REGULAR, "hand": hand,
		"bids": [need, 1, 1, 1], "tricks_won": [0, 0, 0, 0],
		"hand_counts": [hand.size(), hand.size(), hand.size(), hand.size()],
		"trick": [] as Array[Vector2i], "past_tricks": [] as Array[Dictionary],
		"legal_plays": R.legal_plays(hand, [], R.NONE),
	}

func _move(id: int) -> Vector2i:
	return Vector2i(id, R.NORMAL)

func _past(leader: int, plays: Array[Vector2i]) -> Dictionary:
	return {"leader": leader, "plays": plays, "winner": leader}

func _scenarios() -> void:
	var c2 := R.card(R.CLUBS, 2)
	var c5 := R.card(R.CLUBS, 5)
	var cj := R.card(R.CLUBS, 11)
	var cq := R.card(R.CLUBS, 12)
	var ck := R.card(R.CLUBS, 13)
	var ca := R.card(R.CLUBS, 14)
	var d2 := R.card(R.DIAMONDS, 2)
	var d4 := R.card(R.DIAMONDS, 4)
	var d9 := R.card(R.DIAMONDS, 9)
	var h2 := R.card(R.HEARTS, 2)
	var h5 := R.card(R.HEARTS, 5)
	var h9 := R.card(R.HEARTS, 9)
	var sa := R.card(R.SPADES, 14)
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	var bid_view := _lead([c2, c5, cj, cq, d2, d9, h2, h9, sa])
	bid_view["legal_bids"] = [0,1,2,3,4,5,6,7,8,9] as Array[int]
	expect(Bots.bid(bid_view, 1) > Bots.bid(bid_view, 2), "Juno bids above Ellis on a marginal hand")
	var early := _lead([cq, ca, d2, d4, h2, h5])
	expect(Bots.play(early, 4, rng).x == ca, "Hugo spends a high card early to take control")
	expect(Bots.play(early, 5, rng).x != ca, "Sloane reserves the strongest card for later")
	var counted := _lead([cq, ca, d2, d4])
	counted["past_tricks"].append(_past(0, [_move(ck), _move(c5), Vector2i(R.SEVEN_SPADES, R.DISCARD), _move(cj)]))
	expect(Bots.play(counted, 0, rng).x == cq, "Rowan counts the spent King and 7♠ and cashes the cheaper established winner")
	expect(Bots.play(_lead([cq, ca, d2, d4]), 0, rng).x == ca, "Rowan prefers the safer ace without that history")
	var pressure := _lead([c2, d2], 0)
	pressure["tricks_won"] = [0, 1, 0, 1]
	pressure["past_tricks"].append(_past(2, [_move(cj), _move(d4), _move(c5), _move(d9)]))
	pressure["past_tricks"].append(_past(3, [_move(R.card(R.DIAMONDS, 6)), _move(R.card(R.DIAMONDS, 7)), _move(R.card(R.DIAMONDS, 8)), _move(h9)]))
	# Seats 1 and 3 are publicly void in clubs but not diamonds.
	# Lead diamonds to make them more likely to take an unwanted extra trick.
	expect(Bots.play(pressure, 3, rng).x == d2, "Mara uses publicly inferred voids to steer extra tricks")
	var flexible := _lead([cq, ca, ck, d2, d4, h2], 1)
	var patient: Vector2i = Bots.play(flexible, 6, rng)
	flexible["bids"][0] = 4
	var urgent: Vector2i = Bots.play(flexible, 6, rng)
	expect(patient.x != ca and urgent.x == ca, "Tess spends the ace only when behind on the bid")
	var played_sober := false
	var played_blunder := false
	for i in 256:
		rng.seed = i
		var expert := Bots.play(early, 0, rng)
		rng.seed = i
		var tipsy := Bots.play(early, 7, rng)
		played_sober = played_sober or tipsy == expert
		played_blunder = played_blunder or tipsy != expert
		expect(tipsy in early["legal_plays"], "Finn's mistake is still a legal play")
	expect(played_sober and played_blunder, "Finn normally plays like Rowan but can blunder")

func _match(n: int, seed_value: int) -> bool:
	var game := Match.new(n, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 991
	var checked_dark := false
	for i in 1300:
		if game.phase == Match.COMPLETE:
			return checked_dark
		if game.phase == Match.ROUND_END:
			game.advance_round()
			continue
		var seat := game.actor
		var persona := (seed_value + seat) % Bots.IDS.size()
		var view := game.view_for(seat)
		if game.phase == Match.BIDDING:
			var value := Bots.bid(view, persona)
			if not game.place_bid(seat, value):
				expect(false, "bot returned illegal bid")
				return false
			if view["round_mode"] == R.DARK:
				checked_dark = true
				expect(view["hand"].is_empty(), "bot receives no own cards during Dark bid")
		else:
			if i % 23 == 0:
				_compare_unknown_cards(game, seat, persona, rng, view)
			var move := Bots.play(view, persona, rng)
			if not game.play_card(seat, move):
				expect(false, "bot returned illegal play")
				return false
			choices_seen[persona] += 1
	return false

func _compare_unknown_cards(game: Match, seat: int, persona: int, rng: RandomNumberGenerator, view: Dictionary) -> void:
	var other := (seat + 1) % game.player_count
	if game.hands[other].is_empty() or game.stock.is_empty():
		return
	var state := rng.state
	var expected := Bots.play(view, persona, rng)
	var old_card: int = game.hands[other][0]
	var stock_card: int = game.stock[0]
	game.hands[other][0] = stock_card
	game.stock[0] = old_card
	var changed := game.view_for(seat)
	game.stock[0] = stock_card
	game.hands[other][0] = old_card
	rng.state = state
	expect(changed == view and Bots.play(changed, persona, rng) == expected, "changing unseen cards cannot change a bot's choice")
	rng.state = state
