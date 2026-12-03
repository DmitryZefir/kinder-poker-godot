extends RefCounted
## One atomic profile update either records completion and clears its checkpoint,
## or does neither. Lifetime totals are derived from completion receipts by ID.

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
const Bots := preload("res://scripts/opponents.gd")
const PATH := "user://kinder-poker-profile.json"
const VERSION := 1

var ready := true
var _path: String
var _source := ""
var _exists := false
var _doc := {"version": VERSION, "active": {}, "completed": {}}
var _stats_cache: Dictionary = {}

func _init(path: String = PATH) -> void:
	_path = path
	_exists = not _path.is_empty() and FileAccess.file_exists(_path)
	if not _exists:
		return
	_source = FileAccess.get_file_as_string(_path)
	var parser := JSON.new()
	if parser.parse(_source) == OK and _valid_profile(parser.data):
		_doc = parser.data
	else:
		ready = false

func has_checkpoint() -> bool:
	return ready and not _doc["active"].is_empty()

func checkpoint_round() -> int:
	return _doc["active"]["rounds"].size() + 1 if has_checkpoint() else 0

func restore_checkpoint() -> Dictionary:
	if not has_checkpoint():
		return {}
	var saved: Dictionary = _doc["active"]
	var roster: Array[int] = []
	for key: String in saved["roster"]:
		roster.append(Bots.IDS.find(key))
	var seed_value: int = saved["seed"].to_int()
	var game := Match.new(roster.size() + 1, seed_value)
	game.restore_completed_rounds(saved["rounds"])
	return {"id": saved["id"], "roster": roster, "seed": seed_value, "bot_state": saved["bot_state"].to_int(), "game": game}

func save_checkpoint(id: String, seed_value: int, roster: Array, game: Match, bot_state: int, replace_existing: bool = false) -> bool:
	if not ready or not _valid_id(id) or _doc["completed"].has(id) or game.player_count != roster.size() + 1:
		return false
	var roster_ids := _to_ids(roster)
	if not _valid_roster(roster_ids):
		return false
	if game.phase != Match.ROUND_END and (game.phase != Match.BIDDING or game.round_number != 1 or game.bids.count(R.NONE) != game.player_count):
		return false
	var prev: Dictionary = _doc["active"]
	if not prev.is_empty():
		if prev["id"] != id and not replace_existing:
			return false
		if prev["id"] == id and (prev["seed"] != str(seed_value) or prev["roster"] != roster_ids or prev["rounds"].size() > game.round_history.size()):
			return false
	var rounds: Array = []
	for row in game.round_history:
		rounds.append([row["bids"].duplicate(), row["tricks"].duplicate()])
	var next := _doc.duplicate(true)
	next["active"] = {"id": id, "seed": str(seed_value), "roster": roster_ids, "rounds": rounds, "bot_state": str(bot_state)}
	return _commit(next)

func record_completion(id: String, roster: Array, game: Match) -> bool:
	if not ready or not _valid_id(id) or game.phase != Match.COMPLETE or game.player_count != roster.size() + 1:
		return false
	var roster_ids := _to_ids(roster)
	if not _valid_roster(roster_ids):
		return false
	var receipt := {"roster": roster_ids, "totals": game.totals.duplicate()}
	var completed: Dictionary = _doc["completed"]
	if completed.has(id):
		var previous: Dictionary = completed[id]
		if previous["roster"] != roster_ids:
			return false
		for seat in game.player_count:
			if int(previous["totals"][seat]) != game.totals[seat]:
				return false
		return true
	var active: Dictionary = _doc["active"]
	if active.get("id", "") == id and active["roster"] != roster_ids:
		return false
	var next := _doc.duplicate(true)
	next["completed"][id] = receipt
	if next["active"].get("id", "") == id:
		next["active"] = {}
	return _commit(next)

func match_count() -> int:
	return _doc["completed"].size()

func stats() -> Dictionary:
	if not _stats_cache.is_empty():
		return _stats_cache.duplicate(true)
	var rows := {"you": {"games": 0, "wins": 0, "points": 0}}
	for id in Bots.IDS:
		rows[id] = {"games": 0, "wins": 0, "points": 0}
	for receipt: Dictionary in _doc["completed"].values():
		var seats: Array = ["you"] + receipt["roster"]
		var totals: Array = receipt["totals"]
		var best: int = int(totals.max())
		for seat in seats.size():
			var row: Dictionary = rows[seats[seat]]
			var points := int(totals[seat])
			row["games"] += 1
			row["points"] += points
			row["wins"] += int(points == best)
	_stats_cache = rows
	return rows.duplicate(true)

func _commit(next: Dictionary) -> bool:
	if _path.is_empty():
		_doc = next
		_stats_cache.clear()
		return true
	var temp := _path + ".tmp-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var text := JSON.stringify(next, "", false)
	var written := file.store_string(text)
	file.flush()
	written = written and file.get_error() == OK
	file.close()
	# Do not overwrite another instance's changes with an old profile snapshot.
	var unchanged := _exists == FileAccess.file_exists(_path) and (not _exists or FileAccess.get_file_as_string(_path) == _source)
	if not written or not unchanged or DirAccess.rename_absolute(temp, _path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	_doc = next
	_source = text
	_stats_cache.clear()
	_exists = true
	return true

func _to_ids(roster: Array) -> Array:
	var ids: Array = []
	for index in roster:
		if not index is int or index < 0 or index >= Bots.IDS.size():
			return []
		ids.append(Bots.IDS[index])
	return ids

func _valid_profile(value: Variant) -> bool:
	if not value is Dictionary or value.get("version") != VERSION:
		return false
	var active: Variant = value.get("active")
	var completed: Variant = value.get("completed")
	if not active is Dictionary or not completed is Dictionary:
		return false
	if not active.is_empty() and (not _valid_checkpoint(active) or completed.has(active["id"])):
		return false
	for id in completed:
		if not _valid_id(id):
			return false
		var receipt: Variant = completed[id]
		if not receipt is Dictionary or not _valid_roster(receipt.get("roster")):
			return false
		if not _valid_vector(receipt.get("totals"), receipt["roster"].size() + 1, -10000, 10000):
			return false
	return true

func _valid_checkpoint(active: Dictionary) -> bool:
	if not _valid_id(active.get("id")) or not _valid_roster(active.get("roster")):
		return false
	for name in ["seed", "bot_state"]:
		var s: Variant = active.get(name)
		if not s is String or not s.is_valid_int() or str(s.to_int()) != s:
			return false
	var rounds: Variant = active.get("rounds")
	if not rounds is Array or rounds.size() >= R.ROUND_COUNT:
		return false
	var count: int = active["roster"].size() + 1
	for i in rounds.size():
		var row: Variant = rounds[i]
		var size := R.hand_size(i + 1)
		if not row is Array or row.size() != 2 or not _valid_vector(row[0], count, 0, size) or not _valid_vector(row[1], count, 0, size):
			return false
		if _sum(row[0]) == size or _sum(row[1]) != size:
			return false
	return true

func _valid_roster(ids: Variant) -> bool:
	if not ids is Array or ids.size() < 2 or ids.size() > 4:
		return false
	var seen := {}
	for id in ids:
		if not id is String or id not in Bots.IDS or seen.has(id):
			return false
		seen[id] = true
	return true

func _valid_id(id: Variant) -> bool:
	if not id is String or id.length() != 32:
		return false
	for ch in id:
		if ch not in "0123456789abcdef":
			return false
	return true

func _valid_vector(items: Variant, count: int, low: int, high: int) -> bool:
	if not items is Array or items.size() != count:
		return false
	for item in items:
		if not (item is int or item is float) or item < low or item > high or item != floor(item):
			return false
	return true

func _sum(values: Array) -> int:
	var sum := 0
	for value in values:
		sum += int(value)
	return sum
