extends Control

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
const Bots := preload("res://scripts/opponents.gd")
const Profile := preload("res://scripts/profile.gd")
const Painter := preload("res://scripts/table_painter.gd")
const BOT_DELAY := 0.36
const TRICK_HOLD := 1.10

var game: Match
var profile: Profile
var profile_note := ""
var completion_saved := true
var selected: Array[int] = [0, 1, 2]
var roster: Array[int] = []
var overlay := ""
var pending_seven := false
var hold := 0.0
var manual_tick := false
var score_scroll := 0
var hits: Dictionary = {}
var pointer := Vector2(-100, -100)
var last_trick: Dictionary = {}
var _press := ""
var _timer := BOT_DELAY
var _deal_seed: int
var _match_id := ""
var _bot_rng := RandomNumberGenerator.new()
var _painter := Painter.new()

func _ready() -> void:
	get_window().min_size = Vector2i(850, 620)
	resized.connect(queue_redraw)
	if profile == null and not manual_tick and OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless":
		profile = Profile.new()
	if profile != null and not profile.ready:
		profile_note = "Profile could not be read. Saved data was left unchanged."
	_run_capture_if_requested()

func _draw() -> void:
	hits.clear()
	_painter.paint(self)

func _process(delta: float) -> void:
	if not manual_tick:
		tick(delta)

func tick(delta: float) -> void:
	if game == null or not overlay.is_empty():
		return
	if hold > 0.0:
		hold = maxf(0.0, hold - delta)
		if hold == 0.0:
			_timer = BOT_DELAY
			queue_redraw()
		return
	if game.actor <= 0 or pending_seven:
		return
	_timer -= delta
	if _timer <= 0.0:
		_step_active()

func _step_active() -> void:
	var seat := game.actor
	var view := game.view_for(seat)
	var persona := roster[seat - 1] if seat > 0 else 0
	if game.phase == Match.BIDDING:
		_bid(seat, Bots.bid(view, persona))
	elif game.phase == Match.PLAYING:
		_play(seat, Bots.play(view, persona, _bot_rng))

func _bid(seat: int, amount: int) -> void:
	if game.place_bid(seat, amount):
		_timer = BOT_DELAY
		queue_redraw()

func _play(seat: int, move: Vector2i) -> void:
	if not game.play_card(seat, move):
		return
	pending_seven = false
	_timer = BOT_DELAY
	if game.trick.is_empty():
		last_trick = game.trick_history.back()
		hold = TRICK_HOLD
		if game.phase == Match.ROUND_END:
			_save_checkpoint()
		elif game.phase == Match.COMPLETE:
			_save_completion()
	queue_redraw()

func _next_round() -> void:
	if game.advance_round():
		last_trick = {}
		_timer = BOT_DELAY
		queue_redraw()

func _start(seed_value: int, replace_existing: bool = false) -> void:
	var next_roster := selected.duplicate()
	var next_id := Crypto.new().generate_random_bytes(16).hex_encode() if profile != null else ""
	var next_game := Match.new(next_roster.size() + 1, seed_value)
	var next_rng := RandomNumberGenerator.new()
	next_rng.seed = seed_value + 991
	if replace_existing:
		if profile == null or not profile.save_checkpoint(next_id, seed_value, next_roster, next_game, next_rng.state, true):
			profile_note = "Could not replace the saved match. The existing checkpoint was kept."
			queue_redraw()
			return
		profile_note = ""
	roster = next_roster
	_match_id = next_id
	_deal_seed = seed_value
	game = next_game
	_bot_rng = next_rng
	_reset_turn_presentation()
	if not replace_existing:
		_save_checkpoint()

func _resume() -> void:
	if profile == null or not profile.has_checkpoint():
		return
	var checkpoint := profile.restore_checkpoint()
	_match_id = checkpoint["id"]
	_deal_seed = checkpoint["seed"]
	roster = checkpoint["roster"]
	selected = roster.duplicate()
	game = checkpoint["game"]
	_bot_rng.seed = _deal_seed + 991
	_bot_rng.state = checkpoint["bot_state"]
	_reset_turn_presentation()

func _reset_turn_presentation() -> void:
	overlay = ""
	pending_seven = false
	last_trick = {}
	hold = 0.0
	completion_saved = true
	_timer = BOT_DELAY
	queue_redraw()

func _save_checkpoint() -> void:
	if profile == null:
		return
	if profile.save_checkpoint(_match_id, _deal_seed, roster, game, _bot_rng.state):
		profile_note = ""
	elif profile.ready:
		profile_note = "Progress could not be saved. Any previous checkpoint was kept."

func _save_completion() -> void:
	if profile == null:
		return
	completion_saved = profile.record_completion(_match_id, roster, game)
	profile_note = "" if completion_saved else "Results could not be saved. Lifetime points were not updated."
	queue_redraw()

func seat_name(seat: int) -> String:
	return "You" if seat == 0 else Bots.ROSTER[roster[seat - 1]]["name"]

func seat_color(seat: int) -> Color:
	return Color("e4be84") if seat == 0 else Color(Bots.ROSTER[roster[seat - 1]]["color"])

func _hit(point: Vector2) -> String:
	var keys := hits.keys()
	keys.reverse()
	for key: String in keys:
		if hits[key].has_point(point):
			return key
	return ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		queue_redraw()
	elif event is InputEventMouseButton:
		pointer = event.position
		if overlay == "scorecard" and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_scroll(-2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 2)
				accept_event()
				return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var target := _hit(pointer)
			if event.pressed:
				_press = target
			elif _press == target and not target.is_empty():
				_press = ""
				_activate(target)
				hits.clear()
			else:
				_press = ""
			accept_event()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_F11:
		_toggle_fullscreen()
	elif event.physical_keycode == KEY_ESCAPE:
		if not overlay.is_empty():
			_close_overlay()
		elif pending_seven:
			pending_seven = false
		elif _fullscreen():
			_toggle_fullscreen()
	elif overlay == "scorecard" and event.physical_keycode in [KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]:
		match event.physical_keycode:
			KEY_UP: _scroll(-1)
			KEY_DOWN: _scroll(1)
			KEY_PAGEUP: _scroll(-10)
			KEY_PAGEDOWN: _scroll(10)
	else:
		return
	_press = ""
	hits.clear()
	queue_redraw()
	get_viewport().set_input_as_handled()

func _fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func _toggle_fullscreen() -> void:
	get_window().mode = Window.MODE_WINDOWED if _fullscreen() else Window.MODE_FULLSCREEN
	queue_redraw()

func _scroll(amount: int) -> void:
	score_scroll = clampi(score_scroll + amount, 0, R.ROUND_COUNT - Painter.SCORE_ROWS)
	queue_redraw()

func _close_overlay() -> void:
	overlay = ""
	_press = ""
	hits.clear()
	queue_redraw()

func _activate(id: String) -> void:
	if not overlay.is_empty():
		if id == "close":
			_close_overlay()
		elif overlay == "scorecard" and id in ["up", "down"]:
			_scroll(-6 if id == "up" else 6)
		elif overlay in ["leave", "unsaved"] and id == "leave":
			if overlay == "unsaved" and profile.ready:
				profile_note = ""
			game = null
			pending_seven = false
			_close_overlay()
		elif overlay == "replace" and id == "replace" and game == null and selected.size() >= 2:
			_close_overlay()
			_start(8872 if manual_tick else randi(), true)
		return
	if id.begins_with("pick:") and game == null:
		var index := int(id.get_slice(":", 1))
		if index in selected:
			selected.erase(index)
		elif selected.size() < 4:
			selected.append(index)
	elif id == "start" and game == null and selected.size() >= 2:
		if profile != null and profile.has_checkpoint():
			overlay = "replace"
		else:
			_start(8872 if manual_tick else randi())
	elif id == "continue" and game == null:
		_resume()
	elif id == "fullscreen":
		_toggle_fullscreen()
	elif id == "stats":
		overlay = "stats"
	elif id == "retry" and game != null and game.phase == Match.COMPLETE:
		_save_completion()
	elif id == "scorecard" and game != null:
		overlay = "scorecard"
		score_scroll = clampi(game.round_number - Painter.SCORE_ROWS, 0, R.ROUND_COUNT - Painter.SCORE_ROWS)
	elif id == "new" and game != null:
		if game.phase == Match.COMPLETE:
			if completion_saved:
				game = null
			else:
				overlay = "unsaved"
		else:
			overlay = "leave"
	elif id == "next" and hold == 0.0:
		_next_round()
	elif id.begins_with("bid:") and hold == 0.0:
		_bid(0, int(id.get_slice(":", 1)))
	elif id.begins_with("card:") and hold == 0.0 and not pending_seven:
		var card_id := int(id.get_slice(":", 1))
		if card_id == R.SEVEN_SPADES:
			if Vector2i(card_id, R.WIN) in game.legal_plays(0):
				pending_seven = true
		else:
			_play(0, Vector2i(card_id, R.NORMAL))
	elif pending_seven and id in ["win", "discard", "cancel"]:
		if id == "cancel":
			pending_seven = false
		else:
			_play(0, Vector2i(R.SEVEN_SPADES, R.WIN if id == "win" else R.DISCARD))
	queue_redraw()

## Reproducible real-renderer viewport captures, not saved match data.
func _run_capture_if_requested() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			options[arg.get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	if options.has("--shot"):
		_capture.call_deferred(options)

func _capture(options: Dictionary) -> void:
	manual_tick = true
	if options.has("--res"):
		var xy: PackedStringArray = options["--res"].split("x")
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(int(xy[0]), int(xy[1]))
	var scene: String = options.get("--scene", "table")
	if scene in ["stats", "resume"]:
		profile = Profile.new("")
		_start(8872)
		var count := R.ROUND_COUNT if scene == "stats" else 3
		for i in count:
			while game.phase in [Match.BIDDING, Match.PLAYING]:
				_step_active()
			if game.phase == Match.ROUND_END and (scene == "stats" or i + 1 < count):
				_next_round()
		if scene == "stats":
			_activate("stats")
		else:
			game = null
	elif scene != "setup":
		selected = [0, 1, 2, 3]
		_start(8872)
		var target_round := 20 if scene in ["dark", "scorecard"] else 9
		while game.round_number < target_round:
			while game.phase != Match.ROUND_END:
				_step_active()
			_next_round()
		if scene == "table":
			while game.phase == Match.BIDDING:
				_step_active()
			# Capture a visible decision, not a transient opponent turn.
			for i in game.player_count * R.hand_size(game.round_number):
				if game.phase != Match.PLAYING or (game.actor == 0 and not game.trick.is_empty()):
					break
				_step_active()
		elif scene == "scorecard":
			_activate("scorecard")
		elif scene == "dark":
			while game.actor != 0:
				_step_active()
		hold = 0.0
	queue_redraw()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var result := image.save_png(options["--shot"])
	print("RESULT shot: %s %dx%d, fullscreen=%s" % [error_string(result), image.get_width(), image.get_height(), _fullscreen()])
	get_tree().quit(0 if result == OK else 1)
