extends SceneTree

const R := preload("res://scripts/rules.gd")
var checks := 0
var failures := 0

func expect(actual: Variant, expected: Variant, label: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL %s: got %s, expected %s" % [label, actual, expected])

func play(card: int, mode: int = R.NORMAL) -> Vector2i:
	return Vector2i(card, mode)

func _initialize() -> void:
	var c2 := R.card(R.CLUBS, 2)
	var c5 := R.card(R.CLUBS, 5)
	var cj := R.card(R.CLUBS, 11)
	var ck := R.card(R.CLUBS, 13)
	var d3 := R.card(R.DIAMONDS, 3)
	var d14 := R.card(R.DIAMONDS, 14)
	var h2 := R.card(R.HEARTS, 2)
	var h4 := R.card(R.HEARTS, 4)
	var ha := R.card(R.HEARTS, 14)
	var s2 := R.card(R.SPADES, 2)
	var s6 := R.card(R.SPADES, 6)
	var s9 := R.card(R.SPADES, 9)
	var win := play(R.SEVEN_SPADES, R.WIN)
	var drop := play(R.SEVEN_SPADES, R.DISCARD)
	var sizes := [1,2,3,4,5,6,7,8,9,9,9,8,7,6,5,4,3,2,1,9,9,9,9,9,9,9,9,9]
	expect(R.ROUND_COUNT, sizes.size(), "number of rounds")
	for i in sizes.size():
		var round_number := i + 1
		var expected_mode := R.REGULAR if i < 19 else (R.DARK if i < 22 else (R.NO_TRUMP if i < 25 else R.GOLD))
		expect(R.hand_size(round_number), sizes[i], "hand size round %d" % round_number)
		expect(R.round_mode(round_number), expected_mode, "mode round %d" % round_number)
		expect(R.multiplier(round_number), 1 if i < 19 else (2 if i < 25 else 5), "multiplier round %d" % round_number)
	for row: Array in [[3,2,-10,-20,-50], [3,5,5,5,5], [0,0,5,5,5], [3,3,30,60,150], [0,2,2,2,2], [4,1,-30,-60,-150]]:
		for sample: Array in [[1,2], [20,3], [23,3], [26,4]]:
			expect(R.score(row[0], row[1], sample[0]), row[sample[1]], "score row %s round %s" % [row, sample[0]])
	expect(R.trump_suit(1, R.SEVEN_SPADES), R.NONE, "revealed 7 of spades cancels trump")
	expect(R.trump_suit(23, ha), R.NONE, "no-trump mode overrides indicator")
	expect(R.trump_suit(26, ha), R.HEARTS, "gold has trump")
	expect(R.trump_suit(20, cj), R.CLUBS, "dark has trump")
	var mixed: Array[int] = [R.SEVEN_SPADES, c2, ha, h4]
	expect(R.legal_plays(mixed, [play(ck)], R.HEARTS), [play(c2)], "must follow even when unable to beat")
	expect(R.legal_plays(mixed, [play(cj)], R.CLUBS), [play(c2)], "printed 7 cannot bypass obligation to trump/follow")
	expect(R.legal_plays(mixed, [play(d3), play(ha)], R.HEARTS), [play(ha), play(h4)], "must trump but need not overtrump")
	expect(R.legal_plays(mixed, [play(d3)], R.NONE), [win, drop, play(c2), play(ha), play(h4)], "can slough any card when no suit/trump")
	expect(R.legal_plays([R.SEVEN_SPADES, s9, ha], [play(s6)], R.HEARTS), [win, drop, play(s9)], "both modes allowed when following spades")
	expect(R.legal_plays([c2, R.SEVEN_SPADES], [play(d3)], R.SPADES), [win, drop], "7 of spades can fulfill obligation to trump in either mode")
	expect(R.legal_plays([c2, ha, h4], [win], R.HEARTS), [play(ha)], "win lead forces highest trump")
	expect(R.legal_plays([c2, ha, h4], [win], R.NONE), [play(c2), play(ha), play(h4)], "win lead without trump allows any card")
	expect(R.legal_plays([c5, d14], [win], R.HEARTS), [play(c5), play(d14)], "win lead with no trump held allows any card")
	expect(R.legal_plays([h4, cj], [play(ck), win], R.HEARTS), [play(cj)], "win after lead does not change legal play")
	expect(R.legal_plays([c2, s2, h2], [drop], R.HEARTS), [play(s2)], "discard lead must be followed as spades")
	expect(R.legal_plays([c2, h2], [drop, play(s6)], R.HEARTS), [play(h2)], "discard lead must be trumped when void")
	expect(R.legal_plays([c5, s9], [drop, play(ck)], R.NONE), [play(s9)], "fallback suit doesn't change play obligations")
	expect(R.winner([play(ck), play(d14), play(cj)], R.NONE), 0, "off-suit ace cannot beat led king")
	expect(R.winner([play(ck), play(cj), play(h4)], R.HEARTS), 2, "trump beats led suit")
	expect(R.winner([play(ha), win, play(h4)], R.HEARTS), 1, "win beats ace of trump")
	expect(R.winner([win, play(ha), play(cj)], R.NONE), 0, "win works in no-trump")
	expect(R.winner([drop, play(s2), play(d14)], R.NONE), 1, "real two of spades beats discard without trump")
	expect(R.winner([drop, play(s2), play(d14)], R.SPADES), 1, "discard cannot win even against two")
	expect(R.winner([drop, play(c2), play(d14)], R.SPADES), 1, "discard cannot win as the only trump")
	expect(R.winner([drop, play(c2), play(d14), play(cj)], R.NONE), 3, "fallback led suit from first response")
	expect(R.winner([drop, play(c2), play(d14), play(s6)], R.NONE), 3, "real spade prevents fallback")
	expect(R.winner([drop, play(c2), play(h2)], R.HEARTS), 2, "trump wins instead of fallback")
	expect(R.winner([play(c2), drop, play(c5)], R.SPADES), 2, "mid-trick discard cannot win as the only trump")
	print("RESULT rules: %d checks, %d failed" % [checks, failures])
	quit(0 if failures == 0 else 1)
