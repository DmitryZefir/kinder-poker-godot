extends RefCounted

const R := preload("res://scripts/rules.gd")
const BACK := preload("res://assets/twin_spades.svg")
const IVORY := Color("f4ead3")
const INK := Color("202b2e")
const RED := Color("a6343e")
const PATHS := [
	"M50 7a19 19 0 0 1 16 30 23 23 0 1 1-12 34c1 10 4 17 11 22H35c7-5 10-12 11-22a23 23 0 1 1-12-34A19 19 0 0 1 50 7Z",
	"M50 3 87 50 50 97 13 50Z",
	"M50 89 13 53C-11 29 18 1 39 16c5 3 8 7 11 11 3-4 6-8 11-11 21-15 50 13 26 37Z",
	"M50 5C44 15 32 25 19 37 2 52 6 76 25 80c10 2 19-2 23-10-1 11-6 18-13 25h30c-7-7-12-14-13-25 4 8 13 12 23 10 19-4 23-28 6-43C68 25 56 15 50 5Z",
]
var suit_textures: Array[ImageTexture] = []
var rank_font := SystemFont.new()
var paper := StyleBoxFlat.new()
var muted_paper := StyleBoxFlat.new()
var shadow := StyleBoxFlat.new()

func _init() -> void:
	rank_font.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif"])
	rank_font.font_weight = 700
	for path: String in PATHS:
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"><path d="%s" fill="white"/></svg>' % path)
		suit_textures.append(ImageTexture.create_from_image(image))
	paper.bg_color = IVORY
	paper.set_corner_radius_all(7)
	paper.set_border_width_all(1)
	paper.border_color = Color("d0c29f")
	muted_paper = paper.duplicate()
	muted_paper.bg_color = Color("b8b8a8")
	muted_paper.border_color = Color("9da593")
	shadow.bg_color = Color(0.0, 0.06, 0.06, 0.38)
	shadow.set_corner_radius_all(7)

func suit_icon(canvas: CanvasItem, suit: int, center: Vector2, width: float, color: Color) -> void:
	if suit >= 0 and suit < suit_textures.size():
		canvas.draw_texture_rect(suit_textures[suit], Rect2(center - Vector2.ONE * width / 2.0, Vector2.ONE * width), false, color)

func back(canvas: CanvasItem, area: Rect2, tone: Color = Color.WHITE) -> void:
	canvas.draw_style_box(shadow, Rect2(area.position + Vector2(1, 3), area.size))
	canvas.draw_texture_rect(BACK, area, false, tone)

func rank_label(rank: int) -> String:
	match rank:
		11: return "J"
		12: return "Q"
		13: return "K"
		14: return "A"
		_: return str(rank)

func face(canvas: CanvasItem, area: Rect2, card_id: int, muted: bool = false) -> void:
	canvas.draw_style_box(shadow, Rect2(area.position + Vector2(2, 4), area.size))
	canvas.draw_style_box(muted_paper if muted else paper, area)
	var rank := R.rank(card_id)
	var suit := R.suit(card_id)
	var ink := RED if suit == R.HEARTS or suit == R.DIAMONDS else INK
	if muted:
		ink = ink.lerp(Color("686b5c"), 0.53)
	var w := area.size.x
	var h := area.size.y
	var offset := Vector2(w * 0.082, h * 0.18)
	var size := maxi(11, roundi(w * 0.245))
	var text := rank_label(rank)
	canvas.draw_string(rank_font, area.position + offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	suit_icon(canvas, suit, area.position + Vector2(w * 0.17, h * 0.265), w * 0.145, ink)
	canvas.draw_set_transform(area.end, PI)
	canvas.draw_string(rank_font, offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	suit_icon(canvas, suit, Vector2(w * 0.17, h * 0.265), w * 0.145, ink)
	canvas.draw_set_transform(Vector2.ZERO)
	if rank >= 11 or card_id == R.SEVEN_SPADES:
		var center := area.get_center()
		var ring := w * 0.282
		if rank != 14 or card_id == R.SEVEN_SPADES:
			canvas.draw_arc(center, ring, 0, TAU, 40, Color("ab8c58"), 1.2, true)
			canvas.draw_arc(center, ring * 0.90, 0, TAU, 40, Color("bfa678"), 0.65, true)
		suit_icon(canvas, suit, center, w * (0.50 if rank == 14 else 0.36), ink)
		if card_id == R.SEVEN_SPADES:
			canvas.draw_circle(center + Vector2(0, -ring), w * 0.022, Color("bd944d"), true, -1, true)
			canvas.draw_circle(center + Vector2(0, ring), w * 0.022, Color("bd944d"), true, -1, true)
		return
	for pip: Vector2 in _pips(rank):
		suit_icon(canvas, suit, area.position + pip * area.size, w * (0.205 if rank >= 8 else 0.23), ink)

func _pips(rank: int) -> Array[Vector2]:
	var pips: Array[Vector2] = []
	if rank <= 3:
		pips.assign([Vector2(0.5, 0.25), Vector2(0.5, 0.75)])
		if rank == 3:
			pips.append(Vector2(0.5, 0.5))
		return pips
	var rows: Array[float] = [0.25, 0.75]
	if rank >= 6:
		rows.assign([0.25, 0.50, 0.75] if rank <= 8 else [0.21, 0.405, 0.595, 0.79])
	for y in rows:
		pips.append(Vector2(0.335, y))
		pips.append(Vector2(0.665, y))
	if rank == 5 or rank == 9:
		pips.append(Vector2(0.5, 0.5))
	elif rank == 7:
		pips.append(Vector2(0.5, 0.375))
	elif rank == 8 or rank == 10:
		pips.append(Vector2(0.5, 0.345))
		pips.append(Vector2(0.5, 0.655))
	return pips
