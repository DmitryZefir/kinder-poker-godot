extends RefCounted
## Personalities use only their own player snapshot. Inferred voids and
## remaining-card estimates are derived from public plays, not other hands.

const R := preload("res://scripts/rules.gd")
enum {EXPERT, GAMBLER, CONSERVATIVE, TRICKSTER, COLLECTOR, CLOSER, IMPROVISER, TIPSY}
const BLUNDER_CHANCE := 0.045
const IDS := ["rowan", "juno", "ellis", "mara", "hugo", "sloane", "tess", "finn"]
const ROSTER := [
	{"name": "Rowan", "style": "The Expert", "color": "75b7ab", "risk": 0.02},
	{"name": "Juno", "style": "The Gambler", "color": "d89679", "risk": 0.16},
	{"name": "Ellis", "style": "The Conservative", "color": "9eafd0", "risk": -0.10},
	{"name": "Mara", "style": "The Trickster", "color": "c2a0ba", "risk": -0.04},
	{"name": "Hugo", "style": "The Collector", "color": "ddb575", "risk": 0.08},
	{"name": "Sloane", "style": "The Closer", "color": "aabf88", "risk": 0.00},
	{"name": "Tess", "style": "The Improviser", "color": "9bbfc7", "risk": 0.03},
	{"name": "Finn", "style": "The Tipsy Ace", "color": "cf9b94", "risk": 0.06},
]

static func bid(view: Dictionary, persona: int) -> int:
	var hand: Array[int] = view["hand"]
	var choices: Array[int] = view["legal_bids"]
	var estimate := 0.0
	if hand.is_empty():
		estimate = float(view["hand_counts"][view["seat"]]) / float(view["player_count"])
	else:
		for id in hand:
			if id == R.SEVEN_SPADES:
				estimate += 0.96
			else:
				var strength := float(R.rank(id) - 2) / 12.0
				if R.suit(id) == view["trump"]:
					estimate += 0.18 + 0.70 * pow(strength, 2.6)
				else:
					estimate += 0.62 * pow(strength, 4.6)
	var risk: float = ROSTER[persona]["risk"]
	var hand_size: int = view["hand_counts"][view["seat"]]
	var target := roundi(estimate + risk * float(hand_size))
	var best: int = choices[0]
	for value in choices:
		if absi(value - target) < absi(best - target):
			best = value
	return best

static func play(view: Dictionary, persona: int, rng: RandomNumberGenerator) -> Vector2i:
	var choices: Array[Vector2i] = view["legal_plays"]
	if persona == TIPSY:
		if rng.randf() < BLUNDER_CHANCE:
			return choices[rng.randi_range(0, choices.size() - 1)]
		persona = EXPERT
	var seat: int = view["seat"]
	var need: int = view["bids"][seat] - view["tricks_won"][seat]
	var left: int = view["hand_counts"][seat]
	var trick: Array[Vector2i] = view["trick"]
	var last := trick.size() + 1 == int(view["player_count"])
	var trump: int = view["trump"]
	var knowledge := _public_cards(view) if need > 0 and not last else {}
	var voids: Array[int] = []
	if persona == TRICKSTER and need <= 0 and trick.is_empty():
		voids = _public_voids(view)
	var best := choices[0]
	var best_value := -1.0e8
	for move in choices:
		var cost := float(R.rank(move.x) + (15 if R.suit(move.x) == trump else 0))
		if move.y == R.WIN:
			cost = 40.0
		elif move.y == R.DISCARD:
			cost = 0.0
		var winning := move.y == R.WIN
		if move.y == R.NORMAL:
			var preview := trick.duplicate()
			preview.append(move)
			winning = R.winner(preview, trump) == trick.size()
		var value := -cost
		if need > 0 and winning:
			var threat := _threat_count(move, trump, knowledge) if not last else 0
			value = 64.0 + _winning_preference(persona, last, left, need, cost, threat)
		elif need <= 0:
			value = (28.0 if not winning else -28.0) - cost
			if move.y == R.DISCARD:
				value += 5.0
			if persona in [TRICKSTER, IMPROVISER] and not winning and move.y == R.NORMAL:
				value += cost * 1.50
			if not voids.is_empty() and move.y == R.NORMAL:
				value += _pressure(R.suit(move.x), view, voids)
		if value > best_value:
			best = move
			best_value = value
	return best

static func _winning_preference(persona: int, last: bool, left: int, need: int, cost: float, threat: int) -> float:
	if last:
		return -cost  # A confirmed winner doesn't need to be expensive.
	match persona:
		GAMBLER: return cost - 1.4 * threat
		CONSERVATIVE: return -0.75 * cost - 3.0 * threat
		TRICKSTER: return -0.55 * cost - 2.0 * threat
		COLLECTOR: return (cost if left >= 4 else -0.4 * cost) - 1.0 * threat
		CLOSER: return (-0.92 * cost - 1.8 * threat) if left > 3 else (0.65 * cost - 2.6 * threat)
		IMPROVISER: return (cost - 4.0 * threat) if need * 2 >= left else (-0.85 * cost - 2.2 * threat)
		_: return -0.30 * cost - 5.0 * threat

static func _public_cards(view: Dictionary) -> Dictionary:
	var known := {}
	for card_id: int in view["hand"]:
		known[card_id] = true
	if view["indicator"] != R.NONE:
		known[view["indicator"]] = true
	for row: Dictionary in view["past_tricks"]:
		for move: Vector2i in row["plays"]:
			known[move.x] = true
	for move: Vector2i in view["trick"]:
		known[move.x] = true
	return known

static func _threat_count(move: Vector2i, trump: int, known: Dictionary) -> int:
	if move.y == R.WIN:
		return 0
	var suit := R.suit(move.x)
	var count := int(not known.has(R.SEVEN_SPADES))
	for rank in range(R.rank(move.x) + 1, 15):
		var card_id := R.card(suit, rank)
		if card_id != R.SEVEN_SPADES and not known.has(card_id):
			count += 1
	if trump != R.NONE and trump != suit:
		for rank in range(2, 15):
			var card_id := R.card(trump, rank)
			if card_id != R.SEVEN_SPADES and not known.has(card_id):
				count += 1
				break
	return count

static func _public_voids(view: Dictionary) -> Array[int]:
	var masks: Array[int] = []
	var seats: int = view["player_count"]
	masks.resize(seats)
	masks.fill(0)
	var trump: int = view["trump"]
	for entry: Dictionary in view["past_tricks"]:
		var played: Array[Vector2i] = entry["plays"]
		var follow := trump if played[0].y == R.WIN else R.suit(played[0].x)
		if follow == R.NONE:
			continue
		for i in range(1, played.size()):
			var card_suit := R.suit(played[i].x)
			if card_suit == follow:
				continue
			var seat: int = (entry["leader"] + i) % seats
			masks[seat] |= 1 << follow
			if trump != R.NONE and card_suit != trump:
				masks[seat] |= 1 << trump
	return masks

static func _pressure(suit: int, view: Dictionary, voids: Array[int]) -> float:
	var bonus := 0.0
	var trump: int = view["trump"]
	for seat in voids.size():
		if seat == view["seat"]:
			continue
		var can_follow := (voids[seat] & (1 << suit)) == 0
		var can_trump := trump != R.NONE and (voids[seat] & (1 << trump)) == 0
		if can_follow or can_trump:
			var won: int = view["tricks_won"][seat]
			var bid_value: int = view["bids"][seat]
			bonus += 9.0 if won == bid_value else (-4.0 if won < bid_value else 0.0)
	return bonus
