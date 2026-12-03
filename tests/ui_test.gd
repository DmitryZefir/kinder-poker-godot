extends SceneTree

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
var table: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL: ", label)
	return condition

func _frame() -> void:
	await process_frame
	await process_frame

func click_at(point: Vector2, pressed: bool) -> void:
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = pressed
	input.position = table.get_global_transform() * point
	root.push_input(input, true)

func tap(name: String) -> bool:
	if not table.hits.has(name):
		return check(false, "Missing click target: " + name)
	var area: Rect2 = table.hits[name]
	# A card can overlap its right neighbour. Click its exposed left edge.
	var point := area.get_center()
	if name.begins_with("card:") or name.begins_with("blocked:"):
		point.x = area.position.x + 12
	for pressed: bool in [true, false]:
		click_at(point, pressed)
		await _frame()
	return true

func finish() -> void:
	print("RESULT UI: %d checks, %d failed" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 800)
	if not check(ResourceLoader.exists("res://table.tscn"), "playable table scene exists"):
		finish()
		return
	var scene: PackedScene = load("res://table.tscn")
	if not check(scene != null, "playable table scene loads"):
		finish()
		return
	table = scene.instantiate()
	table.manual_tick = true
	root.add_child(table)
	for i in 12:
		await process_frame
	check(table.game == null, "launch opens setup")
	await tap("pick:0")
	check(0 not in table.selected, "first selected opponent toggles off: %s" % [table.selected])
	await tap("pick:1")
	check(table.selected == [2] and not table.hits.has("start"), "one opponent cannot start: %s" % [table.selected])
	await tap("pick:0")
	await tap("start")
	check(table.game.player_count == 3, "two opponents start a three-seat match")
	if table.game.actor == 0:
		var opening_bid: int = table.game.legal_bids(0)[0]
		await tap("bid:%d" % opening_bid)
	await tap("scorecard")
	var bid_state: Array[int] = table.game.bids.duplicate()
	check(table.game.actor > 0, "scorecard opens on an active opponent turn")
	table.tick(5.0)
	check(table.game.bids == bid_state, "scorecard pauses an opponent who is ready to act")
	await tap("down")
	check(table.score_scroll > 0, "scorecard pages forward")
	await tap("up")
	check(table.score_scroll == 0, "scorecard pages backward")
	await tap("close")
	await tap("new")
	check(table.overlay == "leave", "new game asks before discarding progress")
	await tap("close")
	check(table.game != null and table.overlay.is_empty(), "keep playing returns to the current table")
	await tap("new")
	var leave_button: Rect2 = table.hits["leave"]
	click_at(leave_button.get_center(), true)
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	click_at(leave_button.get_center(), false)
	await _frame()
	if not check(table.game != null and table.overlay.is_empty(), "Escape cancels Leave Match, even before a held click is released"):
		finish()
		return
	await tap("new")
	await tap("leave")
	check(table.game == null, "can leave a match after confirmation")
	await tap("pick:1")
	await tap("start")
	check(table.game.player_count == 4, "three opponents start a four-seat match")
	await tap("new")
	await tap("leave")
	await tap("pick:3")
	check(table.selected.size() == 4, "select four opponents")
	await tap("pick:4")
	check(table.selected.size() == 4, "cannot select a fifth opponent")
	await tap("start")
	if not check(table.game != null and table.game.player_count == 5, "click starts five-seat match"):
		finish()
		return
	var special: Array[bool] = [false, false]
	var human_bids := 0
	var human_cards := 0
	var dark_seen := false
	var opened_during_play := false
	var scorecard_tested := false
	var forbidden_tested := false
	var illegal_tested := false
	var guard := 0
	while table.game.phase != Match.COMPLETE and guard < 3000:
		guard += 1
		if table.hold > 0.0 or (table.game.actor > 0):
			table.tick(5.0)
			continue
		if table.game.phase == Match.ROUND_END:
			await _frame()
			if not scorecard_tested:
				await tap("scorecard")
				check(table.overlay == "scorecard" and table.game.round_history.size() == 1, "scorecard opens on a scored round")
				var current_round: int = table.game.round_number
				table.tick(5.0)
				check(table.game.round_number == current_round, "scorecard freezes table")
				await tap("close")
				scorecard_tested = true
			await tap("next")
			continue
		var view: Dictionary = table.game.view_for(0)
		await _frame()
		if table.game.phase == Match.BIDDING:
			if view["round_mode"] == R.DARK:
				dark_seen = true
				check(view["hand"].is_empty() and not table.hits.keys().any(func(key: String) -> bool: return key.begins_with("card:")), "Dark bid has no face-up card targets")
			var chosen_bid: int = view["legal_bids"][0]
			if not forbidden_tested and view["legal_bids"].size() == R.hand_size(table.game.round_number):
				for bid in range(R.hand_size(table.game.round_number) + 1):
					if bid not in view["legal_bids"]:
						var other: Rect2 = table.hits["bid:%d" % chosen_bid]
						var disabled_center := other.get_center() + Vector2(53.0 * (bid - chosen_bid), 0)
						click_at(disabled_center, true)
						click_at(disabled_center, false)
						await _frame()
						check(table.game.bids[0] == -1, "click on forbidden dealer bid is ignored")
						forbidden_tested = true
						break
			await tap("bid:%d" % chosen_bid)
			check(table.game.bids[0] == chosen_bid, "click records human bid")
			human_bids += 1
			continue
		var move: Vector2i = view["legal_plays"][0]
		if not illegal_tested:
			for key: String in table.hits:
				if key.begins_with("blocked:"):
					var previous: Array[int] = table.game.hands[0].duplicate()
					await tap(key)
					check(table.game.hands[0] == previous and table.game.actor == 0, "click on illegal card is ignored")
					illegal_tested = true
					break
		if not opened_during_play:
			var point: Rect2 = table.hits["card:%d" % move.x]
			var hand_count: int = table.game.hands[0].size()
			await tap("scorecard")
			# Push an actual click at the card's previous position through the modal.
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point.position + Vector2(12, 35)
			event.pressed = true
			root.push_input(event, true)
			event = event.duplicate()
			event.pressed = false
			root.push_input(event, true)
			check(table.game.hands[0].size() == hand_count, "scorecard click cannot play a card underneath")
			await tap("close")
			opened_during_play = true
		for option: Vector2i in view["legal_plays"]:
			if option.x == R.SEVEN_SPADES:
				move = option
				break
		await tap("card:%d" % move.x)
		if move.x == R.SEVEN_SPADES:
			check(table.pending_seven, "7♠ waits for explicit mode")
			check(table.game.hands[0].has(move.x), "7♠ not played on first click")
			var use_discard := special[0]
			await tap("discard" if use_discard else "win")
			var recorded: Array[Vector2i] = table.game.trick
			if recorded.is_empty() and not table.game.trick_history.is_empty():
				recorded = table.game.trick_history.back()["plays"]
			check(Vector2i(R.SEVEN_SPADES, R.DISCARD if use_discard else R.WIN) in recorded, "7♠ records the mode chosen by the player")
			special[1 if use_discard else 0] = true
		check(not table.game.hands[0].has(move.x), "click plays selected legal card")
		human_cards += 1
	check(table.game.phase == Match.COMPLETE and table.game.round_history.size() == 28, "full match completes through table clicks")
	check(human_bids == 28 and human_cards == 180, "human bid and played every turn")
	check(dark_seen and special.all(func(value: bool) -> bool: return value), "Dark round and both 7♠ modes exercised by clicks")
	check(illegal_tested and forbidden_tested, "both types of illegal target exercised by clicks")
	await _leave_with_unplayed_seven()
	finish()

func _leave_with_unplayed_seven() -> void:
	await tap("new")
	await tap("start")
	var seven := Vector2i(R.SEVEN_SPADES, R.WIN)
	# Fast-forward to an actual legal 7♠ on the human seat, then use real clicks.
	for i in 1200:
		if seven in table.game.legal_plays(0) or table.game.phase == Match.COMPLETE:
			break
		if table.game.phase == Match.ROUND_END:
			table._next_round()
		else:
			table._step_active()
	if not check(seven in table.game.legal_plays(0), "fixture reaches a legal 7♠ choice"):
		return
	table.tick(5.0)
	await _frame()
	await tap("card:%d" % seven.x)
	check(table.pending_seven, "7♠ is pending before leaving")
	await tap("new")
	await tap("leave")
	check(table.game == null and not table.pending_seven, "leaving a match clears the pending 7♠ from setup")
