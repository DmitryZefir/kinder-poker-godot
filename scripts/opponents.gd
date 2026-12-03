extends RefCounted
## First-pass opponent policy. Receives only a player snapshot.

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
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
				estimate += pow(strength, 4.0) * (0.73 if R.suit(id) == view["trump"] else 0.46)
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
	if persona == 7 and rng.randf() < 0.045:
		return choices[rng.randi_range(0, choices.size() - 1)]
	var seat: int = view["seat"]
	var seeking: bool = view["tricks_won"][seat] < view["bids"][seat]
	var trick: Array[Vector2i] = view["trick"]
	var last := trick.size() + 1 == int(view["player_count"])
	var trump: int = view["trump"]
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
		if seeking and winning:
			var spend: bool = not last and (persona != 5 or view["hand"].size() <= 3)
			value = 60.0 + (cost if spend else -cost)
		elif not seeking:
			value = (28.0 if not winning else -28.0) - cost
			if persona == 3 and not winning and move.y == R.NORMAL:
				value += float(R.rank(move.x)) * 1.5
		if move.y == R.DISCARD and not seeking:
			value += 5.0
		if value > best_value:
			best = move
			best_value = value
	return best
