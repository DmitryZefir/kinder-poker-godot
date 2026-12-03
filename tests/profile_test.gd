extends SceneTree

const R := preload("res://scripts/rules.gd")
const Bots := preload("res://scripts/opponents.gd")
const Match := preload("res://scripts/match.gd")
const Profile := preload("res://scripts/profile.gd")
const SEED := 7849018
const ID_A := "0123456789abcdef0123456789abcdef"
const ID_B := "fedcba9876543210fedcba9876543210"
const ID_C := "00000000000000000000000000000003"
const PERSONAS := [0, 3, 5]
var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	var path := "user://qa-kinder-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	var profile := Profile.new(path)
	var match_a := Match.new(4, SEED)
	expect(profile.ready and not profile.has_checkpoint(), "new profile has no save")
	expect(profile.save_checkpoint(ID_A, SEED, PERSONAS, match_a, -8274620476826859201), "writes round-one checkpoint")
	var reopen := Profile.new(path)
	var round_one := reopen.restore_checkpoint()
	expect(round_one["id"] == ID_A and round_one["roster"] == PERSONAS and round_one["seed"] == SEED, "checkpoint identity and roster survive restart")
	expect(round_one["bot_state"] == -8274620476826859201, "64-bit bot RNG state survives exactly")
	_expect_same_deal(round_one["game"], match_a, "round-one deal")
	match_a.place_bid(match_a.actor, match_a.legal_bids(match_a.actor)[0])
	expect(not profile.save_checkpoint(ID_A, SEED, PERSONAS, match_a, 0), "reject mid-round checkpoint")
	while match_a.round_number < 20:
		_play_round(match_a)
		match_a.advance_round()
	_play_round(match_a)
	expect(profile.save_checkpoint(ID_A, SEED, PERSONAS, match_a, 8059205489991927361), "autosave after Dark round")
	var resumed_profile := Profile.new(path)
	var restored := resumed_profile.restore_checkpoint()
	var match_b: Match = restored["game"]
	match_a.advance_round()
	expect(match_b.round_number == 21 and match_b.phase == Match.BIDDING, "resume starts next round")
	expect(match_a.totals == match_b.totals and match_a.round_history == match_b.round_history, "all scored rounds restore exactly")
	_expect_same_deal(match_a, match_b, "next deal after Dark round")
	expect(restored["bot_state"] == 8059205489991927361, "checkpoint RNG is updated")
	expect(not reopen.save_checkpoint(ID_A, SEED, PERSONAS, Match.new(4, SEED), 0), "stale copy cannot overwrite a newer checkpoint")
	expect(not resumed_profile.save_checkpoint(ID_C, 15, [1, 2], Match.new(3, 15), 0), "new match cannot overwrite save without permission")
	while match_a.phase != Match.COMPLETE:
		_play_round(match_a)
		_play_round(match_b)
		expect(match_a.round_history == match_b.round_history, "checkpoint continuation produces identical scores")
		if match_a.advance_round():
			match_b.advance_round()
			_expect_same_deal(match_a, match_b, "later dealing remains deterministic")
	var prior_checkpoint := FileAccess.get_file_as_string(path)
	_write(path, "changed outside this instance")
	expect(not resumed_profile.record_completion(ID_A, PERSONAS, match_b), "failed completion write can be retried")
	expect(resumed_profile.has_checkpoint() and resumed_profile.match_count() == 0 and FileAccess.get_file_as_string(path) == "changed outside this instance", "failed write neither consumes the checkpoint nor awards points")
	_write(path, prior_checkpoint)
	expect(resumed_profile.record_completion(ID_A, PERSONAS, match_b), "complete match posts results after retry")
	expect(not resumed_profile.has_checkpoint(), "completion clears matching checkpoint")
	var stats_profile := Profile.new(path)
	expect(stats_profile.record_completion(ID_A, PERSONAS, match_b), "duplicate completion is idempotent after relaunch")
	var another := Match.new(3, 101)
	expect(stats_profile.save_checkpoint(ID_B, 101, [0, 1], another, 2), "subsequent game saves separately")
	while another.phase != Match.COMPLETE:
		_play_round(another)
		another.advance_round()
	expect(stats_profile.record_completion(ID_B, [0, 1], another), "second complete match posts results")
	var restored_stats := Profile.new(path)
	var rows := restored_stats.stats()
	expect(restored_stats.match_count() == 2, "exactly two completed matches are counted")
	expect(rows["you"]["points"] == match_a.totals[0] + another.totals[0], "human cumulative points add exactly once")
	expect(rows["rowan"]["points"] == match_a.totals[1] + another.totals[1], "same opponent accumulates across different tables")
	expect(rows["mara"]["points"] == match_a.totals[2] and rows["mara"]["games"] == 1, "only seated players receive results")
	expect(rows["ellis"]["games"] == 0 and rows["ellis"]["points"] == 0, "unseated persona retains zero stats")
	var human_wins := int(0 in match_a.winners()) + int(0 in another.winners())
	expect(rows["you"]["wins"] == human_wins, "wins count first-place ties as wins")
	var next := Match.new(3, 22)
	var replacement := Match.new(3, 19)
	expect(restored_stats.save_checkpoint(ID_C, 22, [6, 7], next, 0), "unfinished game can save")
	expect(not restored_stats.record_completion(ID_C, [6, 7], next), "unfinished game cannot post points")
	var id_d := "00000000000000000000000000000004"
	expect(restored_stats.save_checkpoint(id_d, 19, [7, 6], replacement, 0, true), "explicit replacement updates checkpoint")
	expect(restored_stats.stats() == rows and Profile.new(path).restore_checkpoint()["id"] == id_d, "replacement leaves lifetime stats intact")
	var good := FileAccess.get_file_as_string(path)
	var bad := Profile.new(path)
	var damaged: Dictionary = JSON.parse_string(good)
	damaged["active"]["roster"] = [7, 7]
	_write(path, JSON.stringify(damaged))
	var rejected := Profile.new(path)
	expect(not rejected.ready and not rejected.has_checkpoint(), "invalid checkpoint is not offered")
	expect(not rejected.save_checkpoint(ID_C, 22, [6, 7], next, 0) and FileAccess.get_file_as_string(path) == JSON.stringify(damaged), "invalid file is never silently overwritten")
	_write(path, "not json")
	expect(not Profile.new(path).ready and not bad.save_checkpoint(ID_C, 22, [6, 7], next, 0, true), "corrupt and concurrently changed profiles are refused")
	DirAccess.remove_absolute(path)
	_exact_bot_resume(path + ".rng")
	print("RESULT profile: %d checks, %d failed" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _play_round(game: Match) -> void:
	while game.phase == Match.BIDDING:
		game.place_bid(game.actor, game.legal_bids(game.actor)[0])
	while game.phase == Match.PLAYING:
		game.play_card(game.actor, game.legal_plays(game.actor)[0])

func _expect_same_deal(a: Match, b: Match, label: String) -> void:
	expect(a.hands == b.hands and a.stock == b.stock and a.indicator == b.indicator and a.dealer == b.dealer and a.actor == b.actor, label)

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _exact_bot_resume(path: String) -> void:
	var game := Match.new(4, SEED)
	var personas := [Bots.EXPERT, Bots.TIPSY, Bots.GAMBLER, Bots.TRICKSTER]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 991
	for i in 6:
		_bot_round(game, personas, rng)
		if i < 5:
			game.advance_round()
	var profile := Profile.new(path)
	var written := profile.save_checkpoint(ID_A, SEED, [Bots.TIPSY, Bots.GAMBLER, Bots.TRICKSTER], game, rng.state)
	var saved := Profile.new(path).restore_checkpoint() if written else {}
	expect(written and not saved.is_empty(), "bot RNG checkpoint can be reopened")
	if not saved.is_empty():
		var resumed: Match = saved["game"]
		var resume_rng := RandomNumberGenerator.new()
		resume_rng.seed = SEED + 991
		resume_rng.state = saved["bot_state"]
		game.advance_round()
		for i in 4:
			_bot_round(game, personas, rng)
			_bot_round(resumed, personas, resume_rng)
			expect(game.trick_history == resumed.trick_history and game.round_history == resumed.round_history and rng.state == resume_rng.state, "resume preserves bot plays, scores, and RNG")
			game.advance_round()
			resumed.advance_round()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func _bot_round(game: Match, personas: Array, rng: RandomNumberGenerator) -> void:
	while game.phase == Match.BIDDING:
		var seat := game.actor
		game.place_bid(seat, Bots.bid(game.view_for(seat), personas[seat]))
	while game.phase == Match.PLAYING:
		var seat := game.actor
		game.play_card(seat, Bots.play(game.view_for(seat), personas[seat], rng))
