extends SceneTree

const Match := preload("res://scripts/match.gd")
const Profile := preload("res://scripts/profile.gd")
const Scene := preload("res://table.tscn")
var table: Control
var path: String
var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", label)
	return ok

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 800)
	path = "user://qa-kinder-ui-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	await _open_table()
	if not await _tap("stats"):
		_finish()
		return
	check(table.overlay == "stats" and table.profile.match_count() == 0, "Stats opens from the empty main menu")
	await _tap("close")
	check(not table.hits.has("continue"), "fresh install has no Continue control")
	await _tap("start")
	check(table.profile.checkpoint_round() == 1, "Start Match saves the opening deal")
	_play_current_round()
	check(table.profile.checkpoint_round() == 2, "scored round automatically saves the next round")
	var first_score: Array = table.game.totals.duplicate()
	var first_id: String = table.profile.restore_checkpoint()["id"]
	# Recreate the scene and profile to exercise real disk reload, not cached state.
	await _open_table()
	await _tap("continue")
	check(table.game.round_number == 2 and table.game.totals == first_score, "Continue restores the next round and scorecard after reopening")
	await _tap("new")
	await _tap("leave")
	check(table.game == null and table.profile.checkpoint_round() == 2, "returning to menu keeps the saved match")
	await _tap("start")
	check(table.overlay == "replace", "new match asks before replacing an autosave")
	await _tap("close")
	check(table.game == null and table.profile.restore_checkpoint()["id"] == first_id, "cancel keeps the prior match")
	var checkpoint_text := FileAccess.get_file_as_string(path)
	_write("blocked replacement")
	await _tap("start")
	await _tap("replace")
	if not check(table.game == null and table.profile.checkpoint_round() == 2 and FileAccess.get_file_as_string(path) == "blocked replacement", "failed replacement doesn't start an unsavable match"):
		_finish()
		return
	_write(checkpoint_text)
	await _tap("start")
	await _tap("replace")
	check(table.game.round_number == 1 and table.profile.restore_checkpoint()["id"] != first_id, "confirming starts a different saved match")
	for i in 28:
		if i == 27:
			checkpoint_text = FileAccess.get_file_as_string(path)
			_write("blocked completion")
		_play_current_round()
		if table.game.phase == Match.COMPLETE:
			break
		table._next_round()
	table.tick(5.0)
	await process_frame
	await process_frame
	check(table.game.phase == Match.COMPLETE and not table.completion_saved and table.profile.match_count() == 0, "failed completion leaves lifetime stats unchanged")
	var final_score: int = table.game.totals[0]
	await _tap("new")
	if not check(table.overlay == "unsaved" and table.game != null, "main menu cannot silently discard unsaved results"):
		_finish()
		return
	await _tap("close")
	_write(checkpoint_text)
	await _tap("retry")
	check(table.completion_saved and table.profile.match_count() == 1 and not table.profile.has_checkpoint(), "retry posts the completed match once and removes the checkpoint")
	await _open_table()
	check(not table.hits.has("continue"), "completed match no longer offers Continue")
	await _tap("stats")
	check(table.overlay == "stats" and table.profile.stats()["you"]["points"] == final_score, "Stats after reopening reads the persisted cumulative total")
	_finish()

func _play_current_round() -> void:
	for i in 60:
		if not table.game.phase in [Match.BIDDING, Match.PLAYING]:
			return
		table._step_active()
	check(false, "round exceeded the expected turn count")

func _open_table() -> void:
	if table != null:
		table.free()
	table = Scene.instantiate()
	table.manual_tick = true
	table.profile = Profile.new(path)
	root.add_child(table)
	for i in 12:
		await process_frame

func _tap(id: String) -> bool:
	if not check(table.hits.has(id), "click target exists: " + id):
		return false
	var area: Rect2 = table.hits[id]
	var point := table.get_global_transform() * area.get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event, true)
		await process_frame
		await process_frame
	return true

func _finish() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("RESULT profile_ui: %d checks, %d failed" % [checks, failed])
	quit(0 if failed == 0 else 1)

func _write(text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
