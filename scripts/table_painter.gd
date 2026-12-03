extends RefCounted
## The table is a single responsive canvas. Button and card rectangles are also
## the input targets; the controller owns the match and all state changes.

const R := preload("res://scripts/rules.gd")
const Match := preload("res://scripts/match.gd")
const Bots := preload("res://scripts/opponents.gd")
const Art := preload("res://scripts/card_art.gd")
const SCORE_ROWS := 12
const TEXT := Color("f1ead8")
const SOFT := Color("aec4bc")
const GOLD := Color("e4be84")
const EDGE := Color("47605a")
const DARK := Color("12282a")
const WINE := Color("a83e4a")
const MINT := Color("9bd4b6")
const HUSH := Color("809a92")
const MODES := ["Regular", "Dark", "No Trump", "Gold"]
const MODE_COLORS := [Color("a5c1b6"), Color("bcb0db"), Color("8ccbcf"), GOLD]
var c: Control
var card := Art.new()
var title_font := SystemFont.new()
var font := ThemeDB.get_fallback_font()
var styles := {}
var background := GradientTexture2D.new()

func _init() -> void:
	title_font.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif"])
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.63, 1.0])
	gradient.colors = PackedColorArray([Color("234345"), Color("122729"), Color("0d1e20")])
	background.width = 512
	background.height = 512
	background.gradient = gradient
	background.fill = GradientTexture2D.FILL_RADIAL
	background.fill_from = Vector2(0.55, 0.41)
	background.fill_to = Vector2(1.0, 0.93)

func paint(control: Control) -> void:
	c = control
	c.draw_texture_rect(background, Rect2(Vector2.ZERO, c.size), false)
	var g: Match = c.game
	_header(g)
	if g == null:
		_setup()
	else:
		_table(g)
	if not c.profile_note.is_empty():
		_center(c.profile_note, Vector2(c.size.x * 0.5, 120), 17, GOLD)
	match String(c.overlay):
		"scorecard": _scorecard(g)
		"stats": _stats()
		"leave", "replace", "unsaved": _confirm_match_change()

func _box(area: Rect2, fill: Color, edge: Color = Color.TRANSPARENT, radius: int = 12, border: int = 1) -> void:
	var key := "%s/%s/%d/%d" % [fill.to_html(), edge.to_html(), radius, border]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = edge
		style.set_border_width_all(border if edge.a > 0 else 0)
		style.set_corner_radius_all(radius)
		style.corner_detail = 24 if radius > 30 else 8
		style.anti_aliasing = true
		styles[key] = style
	c.draw_style_box(styles[key], area)

func _txt(text: String, p: Vector2, size: int = 20, color: Color = TEXT, serif: bool = false) -> void:
	c.draw_string(title_font if serif else font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(text: String, p: Vector2, size: int = 20, color: Color = TEXT, serif: bool = false) -> void:
	var face: Font = title_font if serif else font
	var width := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_txt(text, p - Vector2(width * 0.5, 0), size, color, serif)

func _right(text: String, p: Vector2, size: int = 20, color: Color = TEXT) -> void:
	_txt(text, p - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 0), size, color)

func _line(a: Vector2, b: Vector2, color: Color = EDGE, width: float = 1.0) -> void:
	c.draw_line(a, b, color, width, true)

func _button(id: String, label: String, area: Rect2, primary: bool = false, enabled: bool = true, danger: bool = false) -> void:
	var hover: bool = area.has_point(c.pointer) and enabled
	var fill := Color("263f3e") if hover else Color("192e30")
	var edge := GOLD if hover else EDGE
	var ink := TEXT if enabled else HUSH
	if primary and enabled:
		fill = Color("f2d5a5") if hover else Color("d8b27a")
		edge = Color("f1d8ab")
		ink = Color("243031")
	elif danger:
		fill = Color("732d35") if hover else Color("4d292e")
		edge = Color("c27678")
	if not enabled:
		fill = Color("152729")
		edge = Color("304644")
	_box(area, fill, edge, 9)
	_center(label, area.get_center() + Vector2(0, 6), 18, ink)
	if enabled:
		c.hits[id] = area

func _header(g: Match) -> void:
	var w := c.size.x
	_box(Rect2(0, 0, w, 94), Color("101f22"), Color.TRANSPARENT, 0)
	_line(Vector2(0, 94), Vector2(w, 94), Color("50625a"))
	_box(Rect2(41, 22, 50, 50), Color("1c3939"), Color("887653"), 14)
	card.suit_icon(c, R.SPADES, Vector2(66, 47), 24, GOLD)
	_txt("Kinder Poker", Vector2(107, 47), 29, TEXT, true)
	_txt("THE TRICK-TAKING CLUB", Vector2(109, 69), 11, SOFT)
	if g != null:
		var round_color: Color = MODE_COLORS[R.round_mode(g.round_number)]
		_center("ROUND %02d / %02d     ·     %s" % [g.round_number, R.ROUND_COUNT, MODES[R.round_mode(g.round_number)].to_upper()], Vector2(w * 0.50, 44), 17, round_color)
		var start := w * 0.50 - 134.0
		for i in R.ROUND_COUNT:
			var color := round_color if i + 1 == g.round_number else (Color("597c6c") if i + 1 < g.round_number else Color("293e3d"))
			_box(Rect2(start + i * 9.6, 60, 6.4, 3.0), color, Color.TRANSPARENT, 1)
		_button("scorecard", "Scorecard", Rect2(w - 525, 25, 122, 44))
		_button("new", "Main Menu", Rect2(w - 298, 25, 122, 44))
	var fullscreen: bool = c.get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	_button("stats", "Stats", Rect2(w - (391 if g != null else 259), 25, 81, 44))
	_button("fullscreen", "Windowed" if fullscreen else "Full Screen", Rect2(w - 164, 25, 124, 44))

func _setup() -> void:
	var w := c.size.x
	var h := c.size.y
	var left := Rect2(68, 139, w * 0.355, h - 198)
	var right := Rect2(left.end.x + 23, left.position.y, w - left.end.x - 91, left.size.y)
	_box(left, Color("132f31"), Color("415d54"), 24)
	_box(right, Color("142b2e"), Color("415d54"), 24)
	var lx := left.position.x + 45.0
	_txt("THE CLUB IS OPEN", Vector2(lx, left.position.y + 69), 16, GOLD)
	_txt("Play the hand.", Vector2(lx, left.position.y + 139), 49, TEXT, true)
	_txt("Make your bid.", Vector2(lx, left.position.y + 194), 49, TEXT, true)
	_txt("Call your tricks before the first card falls.", Vector2(lx, left.position.y + 245), 20, SOFT)
	_txt("Hit your bid, or make the best of the hand.", Vector2(lx, left.position.y + 279), 20, SOFT)
	_line(Vector2(lx, left.position.y + 315), Vector2(left.end.x - 45, left.position.y + 315), Color("4a655b"))
	var center := Vector2(left.get_center().x, left.position.y + left.size.y * 0.69)
	_ornament(center, 141)
	# Slightly offset cards show the deck design without covering the opening copy.
	card.back(c, Rect2(center - Vector2(119, 130), Vector2(158, 221.2)))
	card.face(c, Rect2(center + Vector2(-4, -105), Vector2(145, 203)), R.SEVEN_SPADES)
	_center("52 CARDS     ·     28 ROUNDS     ·     3–5 PLAYERS", Vector2(center.x, left.end.y - 42), 14, GOLD)
	var x := right.position.x + 34.0
	var y := right.position.y + 61.0
	_txt("Choose your opponents", Vector2(x, y), 37, TEXT, true)
	_txt("Select two to four players for your table.", Vector2(x, y + 31), 19, SOFT)
	var cols := 2
	var tw := (right.size.x - 83.0) / cols
	var th := clampf((right.size.y - 245.0) / 4.0, 103.0, 134.0)
	for i in Bots.ROSTER.size():
		@warning_ignore("integer_division")
		var row := i / cols
		var tile := Rect2(x + (i % cols) * (tw + 15), y + 62 + row * (th + 10), tw, th)
		_opponent_tile(i, tile)
	_line(Vector2(x, right.end.y - 108), Vector2(right.end.x - 34, right.end.y - 108), Color("415d54"))
	_txt("%d / 4 SELECTED" % c.selected.size(), Vector2(x, right.end.y - 60), 16, GOLD)
	var saved: bool = c.profile != null and c.profile.has_checkpoint()
	if saved:
		_txt("SAVED AT ROUND %02d" % c.profile.checkpoint_round(), Vector2(x, right.end.y - 36), 13, SOFT)
		_button("continue", "Continue Game", Rect2(right.end.x - 421, right.end.y - 88, 186, 51), true)
	_button("start", "Start Match", Rect2(right.end.x - 221, right.end.y - 88, 186, 51), not saved, c.selected.size() >= 2)

func _opponent_tile(index: int, tile: Rect2) -> void:
	var profile: Dictionary = Bots.ROSTER[index]
	var picked: bool = index in c.selected
	var hover: bool = tile.has_point(c.pointer)
	var can_pick: bool = picked or c.selected.size() < 4
	var color := Color(profile["color"])
	_box(tile, Color("244340") if picked else (Color("203739") if hover and can_pick else Color("182f32")), color if picked else Color("405853"), 13, 2 if picked else 1)
	var badge := tile.position + Vector2(42, tile.size.y * 0.5)
	c.draw_circle(badge, 23, color.darkened(0.65), true, -1, true)
	c.draw_arc(badge, 23, 0, TAU, 48, color, 1, true)
	_center(profile["name"].left(1), badge + Vector2(0, 8), 23, color, true)
	_txt(profile["name"], tile.position + Vector2(80, tile.size.y * 0.5 - 2), 25, TEXT, true)
	_txt(profile["style"], tile.position + Vector2(80, tile.size.y * 0.5 + 22), 16, SOFT)
	var check_pos := tile.end - Vector2(28, tile.size.y * 0.5)
	_box(Rect2(check_pos - Vector2(10, 10), Vector2(20, 20)), color if picked else Color("142d30"), color if picked else EDGE, 5)
	if picked:
		_line(check_pos + Vector2(-5, 0), check_pos + Vector2(-1, 4), INK(), 2.0)
		_line(check_pos + Vector2(-1, 4), check_pos + Vector2(6, -5), INK(), 2.0)
	c.hits["pick:%d" % index] = tile

func INK() -> Color:
	return Color("15292b")

func _ornament(center: Vector2, radius: float) -> void:
	for r: float in [radius, radius - 7.0, radius - 25.0]:
		c.draw_arc(center, r, 0, TAU, 120, Color(0.66, 0.64, 0.43, 0.18), 1.15, true)
	for i in 12:
		var p := center + Vector2.from_angle(i * TAU / 12.0) * (radius + 9.0)
		card.suit_icon(c, R.DIAMONDS, p, 5, Color("799077"))

func _table(g: Match) -> void:
	var v := g.view_for(0)
	var w := c.size.x
	var h := c.size.y
	var mid := w * 0.5
	var board := Rect2(62, 141, w - 124, h - 280)
	_box(Rect2(board.position + Vector2(0, 10), board.size), Color("0d1d1f"), Color("17282a"), 245, 3)
	_box(board, Color("0e2527"), Color("7a7157"), 245, 2)
	_box(board.grow(-13), Color("123c3b"), Color("345e52"), 232, 2)
	_box(board.grow(-26), Color("164440"), Color("517764"), 222)
	_ornament(Vector2(mid, h * 0.473), 150)
	card.suit_icon(c, R.SPADES, Vector2(mid, h * 0.473), 96, Color(0.44, 0.61, 0.51, 0.19))
	for seat in range(1, g.player_count):
		_opponent(g, v, seat, _seat_position(seat, g.player_count, w, h))
	_trump(g, mid - w * 0.219, h * 0.454)
	_trick(g, v, mid, h * 0.435)
	_actions(g, v, mid, h)
	_hand(g, v, mid, h)
	_human_plate(g, mid, h)

func _seat_position(seat: int, count: int, w: float, h: float) -> Vector2:
	if count == 3:
		return Vector2(w * (0.32 if seat == 1 else 0.68), 175)
	if count == 4:
		return [Vector2(w * 0.18, h * 0.31), Vector2(w * 0.5, 175), Vector2(w * 0.82, h * 0.31)][seat - 1]
	return [Vector2(w * 0.17, h * 0.325), Vector2(w * 0.36, 175), Vector2(w * 0.64, 175), Vector2(w * 0.83, h * 0.325)][seat - 1]

func _opponent(g: Match, v: Dictionary, seat: int, pos: Vector2) -> void:
	var area := Rect2(pos + Vector2(-100, 0), Vector2(200, 66))
	var active: bool = g.actor == seat and c.hold == 0.0
	var color: Color = c.seat_color(seat)
	_plate(area, c.seat_name(seat), color, g.totals[seat], g.taken[seat], g.bids[seat], active, g.dealer == seat)
	var count: int = v["hand_counts"][seat]
	if count > 0:
		_back_fan(count, pos + Vector2(0, 79), 33, 11)

func _plate(area: Rect2, name: String, color: Color, points: int, won: int, bid: int, active: bool, dealer: bool) -> void:
	_box(Rect2(area.position + Vector2(0, 4), area.size), Color("102b2b"), Color.TRANSPARENT, 13)
	_box(area, Color("203c38") if active else Color("142c2e"), GOLD if active else Color("49645c"), 13, 2 if active else 1)
	var badge := area.position + Vector2(29, 33)
	c.draw_circle(badge, 16, color.darkened(0.66), true, -1, true)
	_center(name.left(1), badge + Vector2(0, 6), 17, color, true)
	_txt(name, area.position + Vector2(52, 28), 21, TEXT, true)
	var line := "Awaiting bid" if bid < 0 else "%d / %d tricks" % [won, bid]
	_txt(line, area.position + Vector2(52, 49), 13, SOFT)
	_right("%+d" % points, area.position + Vector2(area.size.x - 13, 40), 19, GOLD if points >= 0 else Color("e49c9a"))
	if dealer:
		var p := area.position + Vector2(4, 4)
		c.draw_circle(p, 12, GOLD, true, -1, true)
		_center("D", p + Vector2(0, 4), 12, INK())

func _back_fan(count: int, center: Vector2, width: float, dx: float) -> void:
	var left := center.x - ((count - 1) * dx + width) / 2.0
	for i in count:
		card.back(c, Rect2(left + i * dx, center.y, width, width * 1.4))

func _human_plate(g: Match, mid: float, h: float) -> void:
	var active: bool = g.actor == 0 and c.hold == 0.0
	_plate(Rect2(mid - 109, h - 85, 218, 66), "You", GOLD, g.totals[0], g.taken[0], g.bids[0], active, g.dealer == 0)

func _trump(g: Match, x: float, center_y: float) -> void:
	var p := Vector2(x - 60, center_y - 40)
	var card_size := Vector2(68, 68 * 1.4)
	var label_y := p.y + card_size.y + 32
	if g.indicator != R.NONE:
		card.face(c, Rect2(p + Vector2(54, 8), card_size), g.indicator)
		card.back(c, Rect2(p + Vector2(21, 0), card_size))
	else:
		card.back(c, Rect2(p + Vector2(26, 0), card_size))
	if g.trump != R.NONE:
		card.suit_icon(c, g.trump, Vector2(x - 28, label_y - 6), 15, GOLD)
		_txt("Trump", Vector2(x - 15, label_y), 16, GOLD)
	else:
		_center("No trump", Vector2(x, label_y), 16, SOFT)

func _trick(g: Match, v: Dictionary, mid: float, y: float) -> void:
	var shown: Array[Vector2i] = v["trick"]
	var leader: int = v["leader"]
	var winner := R.NONE
	if c.hold > 0.0 and not c.last_trick.is_empty():
		shown = c.last_trick["plays"]
		leader = c.last_trick["leader"]
		winner = c.last_trick["winner"]
	if g.phase == Match.BIDDING:
		return
	if shown.is_empty() and g.phase != Match.PLAYING:
		return
	var width := 90.0
	var gap := 15.0
	var left := mid - (width * g.player_count + gap * (g.player_count - 1)) * 0.5
	for i in g.player_count:
		var area := Rect2(left + i * (width + gap), y - 25, width, width * 1.4)
		var seat := (leader + i) % g.player_count
		if i >= shown.size():
			_box(area.grow(-1), Color(0.07, 0.21, 0.20, 0.48), Color("5d8070"), 9)
			card.suit_icon(c, R.DIAMONDS, area.get_center(), 14, Color("527b68"))
		else:
			var move := shown[i]
			if winner == seat:
				_box(area.grow(4), Color("d3a66e"), Color("eed29b"), 10)
			card.face(c, area, move.x)
			if move.y != R.NORMAL:
				var label := "WIN" if move.y == R.WIN else "DISCARD"
				var color := GOLD if move.y == R.WIN else SOFT
				_box(Rect2(area.position.x + 4, area.end.y - 30, width - 8, 24), Color("173638"), color, 5)
				_center(label, Vector2(area.get_center().x, area.end.y - 14), 11, color)
		_center(c.seat_name(seat), Vector2(area.get_center().x, area.end.y + 20), 14, GOLD if winner == seat else SOFT)

func _actions(g: Match, v: Dictionary, mid: float, h: float) -> void:
	var y := h - 389.0
	var button_y := y + 21.0
	if c.hold > 0.0:
		var winner: int = c.last_trick["winner"]
		var won := "You take the trick" if winner == 0 else "%s takes the trick" % c.seat_name(winner)
		_center(won, Vector2(mid, y), 28, GOLD, true)
		return
	if c.pending_seven:
		_center("How will you play 7 of Spades?", Vector2(mid, y), 27, GOLD, true)
		_button("win", "Win the trick", Rect2(mid - 223, button_y, 150, 45), true)
		_button("discard", "Discard", Rect2(mid - 62, button_y, 139, 45))
		_button("cancel", "Cancel", Rect2(mid + 88, button_y, 126, 45))
		return
	match g.phase:
		Match.BIDDING:
			if g.actor != 0:
				_center("%s is bidding" % c.seat_name(g.actor), Vector2(mid, y), 26, TEXT, true)
				return
			_center("How many tricks will you take?", Vector2(mid, y), 27, TEXT, true)
			var count := R.hand_size(g.round_number) + 1
			var legal: Array[int] = v["legal_bids"]
			for bid in count:
				var x := mid - (count * 53.0 - 7.0) / 2.0 + bid * 53.0
				_button("bid:%d" % bid, str(bid), Rect2(x, button_y, 46, 45), false, bid in legal)
		Match.PLAYING:
			var label := "Your lead" if g.trick.is_empty() else "Your turn"
			if g.actor != 0:
				label = "%s is playing" % c.seat_name(g.actor)
			_center(label, Vector2(mid, y), 28, TEXT, true)
			if g.actor == 0:
				_center("Choose a card", Vector2(mid, y + 27), 16, SOFT)
		Match.ROUND_END:
			var row: Dictionary = g.round_history.back()
			var points: int = row["points"][0]
			_center("Round %d complete   ·   %+d points" % [g.round_number, points], Vector2(mid, y), 27, GOLD, true)
			_button("next", "Next Round", Rect2(mid - 72, button_y, 144, 45), true)
		Match.COMPLETE:
			var winners := PackedStringArray()
			for seat in g.winners():
				winners.append(c.seat_name(seat))
			var verdict := "%s tie for first" % " and ".join(winners) if winners.size() > 1 else ("You win!" if winners[0] == "You" else "%s wins" % winners[0])
			_center(verdict, Vector2(mid, y), 34, GOLD, true)
			if c.completion_saved:
				_center("Final scores are in the scorecard.", Vector2(mid, y + 33), 17, SOFT)
			else:
				_button("retry", "Retry Save", Rect2(mid - 82, button_y, 164, 45), true)

func _hand(g: Match, v: Dictionary, mid: float, h: float) -> void:
	var hand: Array[int] = v["hand"]
	if g.phase == Match.BIDDING and v["round_mode"] == R.DARK:
		_back_fan(v["hand_counts"][0], Vector2(mid, h - 280), 91, 61)
		_center("Your hand is revealed after all bids.", Vector2(mid, h - 128), 17, MODE_COLORS[R.DARK])
		return
	if hand.is_empty():
		return
	var trump: int = v["trump"]
	hand.sort_custom(func(a: int, b: int) -> bool: return _card_order(a, trump) < _card_order(b, trump))
	var legal := {}
	for move: Vector2i in v["legal_plays"]:
		legal[move.x] = true
	var my_turn: bool = g.phase == Match.PLAYING and g.actor == 0 and c.hold == 0.0
	var width := 116.0
	var step := 75.0
	var start := mid - (width + (hand.size() - 1) * step) * 0.5
	var y := h - 287.0
	for i in hand.size():
		var id := hand[i]
		var area := Rect2(start + i * step, y, width, width * 1.4)
		var active: bool = my_turn and not c.pending_seven and legal.has(id)
		var hot := Rect2(area.position - Vector2(0, 14), area.size + Vector2(0, 14))
		var exposed := Rect2(hot.position, Vector2(step if i < hand.size() - 1 else width, hot.size.y))
		if (active and exposed.has_point(c.pointer)) or (c.pending_seven and id == R.SEVEN_SPADES):
			area.position.y -= 13
		card.face(c, area, id, my_turn and not legal.has(id))
		if my_turn and not c.pending_seven:
			c.hits[("card:%d" if active else "blocked:%d") % id] = hot

func _card_order(id: int, trump: int) -> int:
	if id == R.SEVEN_SPADES:
		return 200
	return (100 if R.suit(id) == trump else 0) + R.rank(id) * 4 + R.suit(id)

func _scorecard(g: Match) -> void:
	c.hits.clear()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.02, 0.06, 0.07, 0.82))
	var width := minf(1190, c.size.x - 124)
	var height := 783.0
	var p := (c.size - Vector2(width, height)) * 0.5
	var panel := Rect2(p, Vector2(width, height))
	_box(panel, Color("132c2e"), Color("b1996d"), 20, 2)
	_txt("Scorecard", p + Vector2(34, 55), 42, TEXT, true)
	_txt("Bids and points by round", p + Vector2(36, 82), 17, SOFT)
	_button("close", "Close", Rect2(panel.end.x - 120, p.y + 30, 86, 40))
	var left := p.x + 33
	var top := p.y + 105
	var grid := width - 66
	var round_w := 172.0
	var cell := (grid - round_w) / g.player_count
	_box(Rect2(left, top, grid, 60), Color("213e3c"), Color("48615b"), 9)
	_txt("ROUND", Vector2(left + 15, top + 37), 14, SOFT)
	for seat in g.player_count:
		var center := left + round_w + cell * (seat + 0.5)
		_center(c.seat_name(seat), Vector2(center, top + 25), 20, c.seat_color(seat), true)
		_center("Bid", Vector2(center - cell * 0.23, top + 48), 13, SOFT)
		_center("Points", Vector2(center + cell * 0.21, top + 48), 13, SOFT)
	var rows_y := top + 63
	var row_h := 40.0
	for i in SCORE_ROWS:
		var number: int = c.score_scroll + i + 1
		var row_y := rows_y + row_h * i
		var mode := R.round_mode(number)
		var current := number == g.round_number
		var fill := Color("223e3a") if current else (Color("193233") if i % 2 == 0 else Color("172f30"))
		_box(Rect2(left, row_y, grid, row_h - 1), fill, Color("6f896d") if current else Color.TRANSPARENT, 4)
		_txt("%02d" % number, Vector2(left + 14, row_y + 26), 16, TEXT if current else SOFT)
		_txt(MODES[mode] if mode != R.REGULAR else "%d %s" % [R.hand_size(number), "card" if R.hand_size(number) == 1 else "cards"], Vector2(left + 50, row_y + 26), 15, MODE_COLORS[mode])
		var recorded := number <= g.round_history.size()
		for seat in g.player_count:
			var center := left + round_w + cell * (seat + 0.5)
			var bid := R.NONE
			var score := "—"
			var color := HUSH
			if recorded:
				var result: Dictionary = g.round_history[number - 1]
				bid = result["bids"][seat]
				var points: int = result["points"][seat]
				score = "%+d" % points
				color = MINT if points >= 0 else Color("eba1a0")
			elif current:
				bid = g.bids[seat]
			_center(str(bid) if bid != R.NONE else "—", Vector2(center - cell * 0.23, row_y + 26), 16, TEXT if bid != R.NONE else HUSH)
			_center(score, Vector2(center + cell * 0.21, row_y + 26), 16, color)
	var total_y := rows_y + SCORE_ROWS * row_h + 8
	_box(Rect2(left, total_y, grid, 42), Color("2b4340"), Color("627e6c"), 7)
	_txt("TOTAL", Vector2(left + 14, total_y + 27), 15, GOLD)
	for seat in g.player_count:
		var center := left + round_w + cell * (seat + 0.5)
		_center("%+d" % g.totals[seat], Vector2(center + cell * 0.21, total_y + 28), 19, GOLD)
	var footer := total_y + 78
	_txt("Rounds %02d–%02d of %02d" % [c.score_scroll + 1, c.score_scroll + SCORE_ROWS, R.ROUND_COUNT], Vector2(left + 2, footer), 15, SOFT)
	_button("up", "Earlier", Rect2(panel.end.x - 234, footer - 25, 94, 37), false, c.score_scroll > 0)
	_button("down", "Later", Rect2(panel.end.x - 128, footer - 25, 94, 37), false, c.score_scroll < R.ROUND_COUNT - SCORE_ROWS)

func _stats() -> void:
	c.hits.clear()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.02, 0.06, 0.07, 0.82))
	var width := 940.0
	var p := (c.size - Vector2(width, 702)) * 0.5
	var panel := Rect2(p, Vector2(width, 702))
	_box(panel, Color("132c2e"), Color("b1996d"), 20, 2)
	_txt("Lifetime Stats", p + Vector2(34, 59), 42, TEXT, true)
	var matches: int = c.profile.match_count() if c.profile != null else 0
	var subtitle := "%d completed %s · This device" % [matches, "match" if matches == 1 else "matches"]
	_txt(subtitle, p + Vector2(36, 87), 17, SOFT)
	_button("close", "Close", Rect2(panel.end.x - 120, p.y + 32, 86, 40))
	var left := p.x + 34
	var grid := width - 68
	var y := p.y + 118
	_box(Rect2(left, y, grid, 44), Color("213e3c"), Color("48615b"), 9)
	_txt("PLAYER", Vector2(left + 18, y + 28), 14, SOFT)
	_right("GAMES", Vector2(left + 510, y + 28), 14, SOFT)
	_right("WINS", Vector2(left + 648, y + 28), 14, SOFT)
	_right("TOTAL POINTS", Vector2(left + grid - 21, y + 28), 14, GOLD)
	var rows: Dictionary = c.profile.stats() if c.profile != null else {}
	for i in Bots.ROSTER.size() + 1:
		var top := y + 49 + i * 48.0
		var label: String = "You" if i == 0 else Bots.ROSTER[i - 1]["name"]
		var color := GOLD if i == 0 else Color(Bots.ROSTER[i - 1]["color"])
		var id: String = "you" if i == 0 else Bots.IDS[i - 1]
		var stats: Dictionary = rows.get(id, {"games": 0, "wins": 0, "points": 0})
		_box(Rect2(left, top, grid, 46), Color("24403b") if i == 0 else (Color("193233") if i % 2 == 0 else Color("172f30")), Color("6f896d") if i == 0 else Color.TRANSPARENT, 6)
		c.draw_circle(Vector2(left + 26, top + 23), 6, color, true, -1, true)
		_txt(label, Vector2(left + 47, top + 29), 22, TEXT, true)
		if i > 0:
			_txt(Bots.ROSTER[i - 1]["style"], Vector2(left + 184, top + 28), 15, SOFT)
		_right(str(stats["games"]), Vector2(left + 510, top + 29), 18, SOFT)
		_right(str(stats["wins"]), Vector2(left + 648, top + 29), 18, SOFT)
		var points: int = stats["points"]
		_right(str(points), Vector2(left + grid - 21, top + 29), 20, GOLD if points >= 0 else Color("eba1a0"))
	var footer := "Finish a match to start tracking points." if matches == 0 else "Only completed matches count. Tied first places count as wins."
	_txt(footer, Vector2(left + 1, panel.end.y - 31), 16, SOFT)

func _confirm_match_change() -> void:
	c.hits.clear()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.02, 0.06, 0.07, 0.82))
	var center := c.size * 0.5
	var area := Rect2(center - Vector2(326, 114), Vector2(652, 202))
	_box(area, DARK, GOLD, 15, 2)
	var replace: bool = c.overlay == "replace"
	var can_resume: bool = c.profile != null and c.profile.has_checkpoint()
	var heading := "Return to the main menu?"
	var description := "Continue Game returns you to the start of the saved round." if can_resume else "Progress in this match will be lost."
	var safe := "Keep Playing"
	var action := "Main Menu"
	if replace:
		heading = "Replace the saved match?"
		description = "The old checkpoint will be replaced; lifetime stats are kept."
		safe = "Keep Saved Match"
		action = "Start New Match"
	elif c.overlay == "unsaved":
		heading = "Discard unsaved results?"
		description = "These points have not been added to your lifetime stats."
		safe = "Keep Results"
		action = "Discard Results"
	_center(heading, center + Vector2(0, -52), 34, TEXT, true)
	_center(description, center + Vector2(0, -14), 17, SOFT)
	_button("close", safe, Rect2(center + Vector2(-203, 15), Vector2(191, 44)), true)
	_button("replace" if replace else "leave", action, Rect2(center + Vector2(12, 15), Vector2(191, 44)), false, true, true)
