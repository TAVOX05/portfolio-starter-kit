class_name UpgradeIcon
extends Control
## Dibujo de plumón de cada mejora: se entiende sin leer.

const INK := Color("14120f")

const BIG := 1.5

var id := ""
var zoom := BIG
var tint := Color("ff5fa2")          ## el centro del disco, para distinguir las canciones

func _init(p_id: String, p_zoom := BIG) -> void:
	id = p_id
	zoom = p_zoom
	custom_minimum_size = Vector2(150, 118) * zoom
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static var _photos := {}          ## se guardan: si nadie las retiene, se liberan antes de pintarse y salen en blanco

## La foto de una prenda (tools/ropa_iconos.gd).
static func garment(outfit: String) -> Texture2D:
	if not _photos.has(outfit):
		_photos[outfit] = load("res://assets/ui/ropa/%s.png" % outfit)
	return _photos[outfit]

func _line(pts: Array, w := 7.0) -> void:
	draw_polyline(PackedVector2Array(pts), INK, w, true)
	for p: Vector2 in pts:
		draw_circle(p, w * 0.5, INK)

func _fill(pts: Array, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), c)
	_line(pts + [pts[0]], 6.0)

func _box(r: Rect2, c: Color) -> void:
	_fill([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], c)

func _disc(at: Vector2, r: float, c: Color) -> void:
	draw_circle(at, r + 3.0, INK)
	draw_circle(at, r - 3.0, c)

func _word(s: String, at: Vector2, px: int, c := INK) -> void:
	draw_string(Cartulina.MARKER, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * zoom)
	if id.begins_with("ropa/"):
		draw_set_transform(Vector2.ZERO)
		var r := Rect2(Vector2.ZERO, Vector2(150, 118) * BIG)
		draw_circle(r.get_center(), r.size.y * 0.47, Color("e8c9a0"), true, -1.0, true)
		draw_texture_rect(garment(id.trim_prefix("ropa/")), r, false)
		return
	match id:
		"hielera":
			for x: float in [44.0, 70.0, 96.0]:
				_box(Rect2(x, 14, 13, 44), [Color("7a3420"), Color("f0572b"), Color("e8a23a")][int((x - 44.0) / 26.0)])
				_box(Rect2(x + 3, 4, 7, 10), Color("f3ecdc"))
			_box(Rect2(20, 52, 110, 58), Color("48a7d8"))
			_box(Rect2(14, 44, 122, 15), Color("f3ecdc"))
		"trompo":
			_line([Vector2(75, 4), Vector2(75, 114)], 7.0)
			_fill([Vector2(40, 34), Vector2(110, 34), Vector2(98, 72), Vector2(84, 96), Vector2(66, 96), Vector2(52, 72)], Color("e0592a"))
			for y: float in [48.0, 62.0, 76.0]:
				_line([Vector2(50 + (y - 48) * 0.35, y), Vector2(100 - (y - 48) * 0.35, y + 3)], 4.0)
			_fill([Vector2(60, 32), Vector2(62, 14), Vector2(88, 14), Vector2(90, 32)], Color("f2b632"))
			_line([Vector2(52, 112), Vector2(98, 112)], 9.0)
		"tripa":
			_fill([Vector2(18, 40), Vector2(132, 40), Vector2(120, 106), Vector2(30, 106)], Color("a7adb3"))
			for i in 7:
				var at := Vector2(42 + 22 * (i % 4) + 11 * (i / 4), 62 + 22 * (i / 4))
				draw_arc(at, 11, 0.3 * i, 0.3 * i + 5.0, 16, INK, 13.0, true)
				draw_arc(at, 11, 0.3 * i, 0.3 * i + 5.0, 16, Color("f0cdb0"), 7.0, true)
		"vaporera", "lengua":
			_box(Rect2(20, 56, 110, 52), Color("a7adb3"))
			if id == "vaporera":
				_fill([Vector2(16, 58), Vector2(30, 34), Vector2(62, 26), Vector2(98, 30), Vector2(122, 38), Vector2(134, 58)], Color("d8ecf2"))
				_line([Vector2(46, 34), Vector2(58, 54)], 4.0)
				_line([Vector2(96, 32), Vector2(88, 54)], 4.0)
			else:
				_fill([Vector2(26, 58), Vector2(32, 34), Vector2(58, 24), Vector2(96, 28), Vector2(122, 44), Vector2(124, 58)], Color("d9a79c"))
				_line([Vector2(44, 46), Vector2(98, 42)], 4.0)
			for x: float in [44.0, 75.0, 106.0]:
				draw_arc(Vector2(x, 12), 7, PI * 0.5, PI * 1.5, 10, INK, 5.0, true)
		"mayoreo":
			_fill([Vector2(26, 46), Vector2(124, 46), Vector2(112, 108), Vector2(38, 108)], Color("b9793c"))
			for y: float in [66.0, 86.0]:
				_line([Vector2(34, y), Vector2(116, y)], 4.0)
			_disc(Vector2(48, 34), 17, Color("e23b4a"))
			_disc(Vector2(76, 26), 19, Color("6fbf45"))
			_disc(Vector2(104, 34), 17, Color("f3ecdc"))
		"cancion":
			_disc(Vector2(75, 59), 54, Color("2c2932"))
			for rr: float in [42.0, 34.0]:
				draw_arc(Vector2(75, 59), rr, 0, TAU, 40, Color("57525f"), 2.5, true)
			_disc(Vector2(75, 59), 23, tint)
			draw_circle(Vector2(75, 59), 5, INK)
		"machete_carbono":
			_fill([Vector2(14, 34), Vector2(104, 24), Vector2(108, 66), Vector2(22, 72)], Color("d9dfe4"))
			_line([Vector2(108, 48), Vector2(142, 54)], 17.0)
			for x: float in [30.0, 58.0, 86.0]:
				_line([Vector2(x, 88), Vector2(x - 8, 104)], 6.0)
		"cartulina":
			_fill([Vector2(24, 18), Vector2(128, 10), Vector2(132, 98), Vector2(20, 106)], Color("ff5fa2"))
			_word("$", Vector2(54, 88), 82)
		"bote_grande":
			_box(Rect2(42, 34, 66, 76), Color("bfe3ee"))
			_box(Rect2(36, 20, 78, 16), Color("e8b23a"))
			for p: Vector2 in [Vector2(62, 92), Vector2(86, 94), Vector2(74, 76), Vector2(90, 70)]:
				_disc(p, 11, Juice.GOLD)
		"bocina":
			_box(Rect2(40, 8, 70, 104), Color("4a4650"))
			_disc(Vector2(75, 34), 15, Color("9b96a4"))
			_disc(Vector2(75, 80), 26, Color("9b96a4"))
			_disc(Vector2(75, 80), 10, INK)
			for d: float in [0.0, 14.0]:
				draw_arc(Vector2(100, 58), 28 + d, -0.6, 0.6, 12, INK, 6.0, true)
				draw_arc(Vector2(50, 58), 28 + d, PI - 0.6, PI + 0.6, 12, INK, 6.0, true)
		"tanque_respaldo":
			for x: float in [28.0, 82.0]:
				_box(Rect2(x, 34, 42, 74), Color("d8553c"))
				_box(Rect2(x + 12, 16, 18, 16), Color("c9c4bb"))
		"tercer_plato":
			for i in 3:
				_disc(Vector2(36 + i * 39, 74 - 14 * (i % 2)), 25, Color("f0572b") if i == 2 else Color("f3ecdc"))
			_word("+1", Vector2(94, 86), 34)
		"papeles":
			_box(Rect2(36, 8, 78, 102), Color("fbf7ec"))
			for y: float in [28.0, 44.0, 60.0]:
				_line([Vector2(50, y), Vector2(100, y)], 5.0)
			_disc(Vector2(96, 90), 19, Color("48a7d8"))
			_line([Vector2(87, 90), Vector2(94, 98), Vector2(106, 82)], 6.0)
		"focos_led":
			_disc(Vector2(75, 46), 33, Color("fff2a0"))
			_box(Rect2(60, 80, 30, 22), Color("b9b4ab"))
			for a: float in [-2.6, -2.0, -1.14, -0.54]:
				_line([Vector2(75, 46) + Vector2.from_angle(a) * 42, Vector2(75, 46) + Vector2.from_angle(a) * 54], 6.0)
		"chalan":
			_fill([Vector2(34, 112), Vector2(42, 80), Vector2(108, 80), Vector2(116, 112)], Color("f3ecdc"))
			_disc(Vector2(75, 58), 25, Color("c98a5a"))
			_fill([Vector2(48, 44), Vector2(52, 18), Vector2(98, 18), Vector2(102, 44)], Color("dcf23a"))
			_line([Vector2(66, 66), Vector2(75, 71), Vector2(84, 66)], 5.0)
		"doble_bola":
			_disc(Vector2(75, 60), 50, Color("a7adb3"))
			_disc(Vector2(75, 60), 38, Color("e9a53a"))
			for p: Vector2 in [Vector2(58, 48), Vector2(86, 44), Vector2(74, 66), Vector2(94, 70), Vector2(56, 74)]:
				draw_circle(p, 8, Color("7a3a16"))
		"taqueria_nocturna":
			_box(Rect2(22, 40, 106, 70), Color("f3ecdc"))
			_fill([Vector2(14, 44), Vector2(26, 14), Vector2(124, 14), Vector2(136, 44)], Color("e23b4a"))
			_box(Rect2(34, 62, 26, 48), Color("6a4a36"))
			_box(Rect2(74, 62, 42, 28), Color("ffe58a"))
