class_name Juice
extends Control
## Lo que hace sentir el dinero: monedas que vuelan al contador, letreros que truenan y
## papel picado. Todo se dibuja aquí en un solo Control; no decide nada del juego.

signal landed(amount: int)      ## llegó el montón: ya se puede sumar en el contador

const FLY := 0.62
const GOLD := Color("ffcf33")
const RIM := Color("8a5a00")
const CONFETTI := [Color("ff4f8b"), Color("dcf23a"), Color("4fc3f7"), Color("ff8a1f"), Color("7ddc6a"), Color("f3ecdc")]

var party := false
var rush := false                ## la banda: la orilla late en naranja
var _heat := 0.0
var _coins: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _bits: Array[Dictionary] = []
var _shouts: Array[Dictionary] = []
var _glow := 0.0
var _t := 0.0
var _frame := Control.new()
var _busy := [true, true]        ## hay algo volando; la orilla está prendida

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.z_index = -1              # los focos de la orilla van detrás de los letreros, no encima
	_frame.draw.connect(_draw_frame)
	add_child(_frame)

func clear() -> void:
	_coins.clear()
	_texts.clear()
	_bits.clear()
	_shouts.clear()
	party = false
	rush = false
	_heat = 0.0
	_glow = 0.0

## Monedas de `from` a `to` con su letrero. Más dinero, más monedas.
func money(from: Vector2, to: Vector2, amount: int, tag := "", color := Ui.FOSFO) -> void:
	var n := clampi(3 + amount / 8, 4, 16)
	for i in n:
		var side := Vector2(randf_range(-150, 150), randf_range(-150, -30))
		_coins.append({"a": from + Vector2(randf_range(-26, 26), randf_range(-16, 16)), "b": from + side, "c": to, "t": -0.028 * i, "r": randf_range(13, 18), "s": randf() * TAU,
			"pay": amount if i == 0 else 0})
	_texts.append({"at": from + Vector2(0, -10), "text": "+" + Ui.money(amount), "tag": Idioma.t(tag), "color": color, "size": clampi(44 + amount / 3, 46, 84), "t": 0.0})

## Dinero que se va: letrero rojo que se cae, con el motivo.
func loss(at: Vector2, amount: float, why: String) -> void:
	_texts.append({"at": at, "text": "-" + Ui.cost(amount), "tag": Idioma.t(why), "color": Ui.ROJO.lightened(0.25), "size": 62, "t": 0.0, "fall": true})

## Letrerito que sube, sin dinero: qué tal salió la carne o la tortilla.
func note(at: Vector2, text: String, color: Color) -> void:
	text = Idioma.t(text)
	if not _texts.is_empty() and _texts[-1]["text"] == text and _texts[-1]["t"] < 0.12:
		return                       # las tortillas salen juntas: con decirlo una vez basta
	_texts.append({"at": at, "text": text, "tag": "", "color": color, "size": 42, "t": 0.0})

func shout(text: String, sub := "", color := Ui.FOSFO, size_px := 110, seconds := 1.2) -> void:
	text = Idioma.t(text)
	sub = Idioma.t(sub)
	if _shouts.size() > 2:
		_shouts.resize(2)
	_shouts.append({"text": text, "sub": sub, "color": color, "size": size_px, "t": 0.0, "life": seconds})

func confetti(n := 90) -> void:
	for i in n:
		_bits.append({"p": Vector2(randf() * size.x, randf_range(-160, -10)), "v": Vector2(randf_range(-60, 60), randf_range(180, 380)), "c": CONFETTI[i % CONFETTI.size()], "s": randf() * TAU, "w": randf_range(9, 17), "t": 0.0})

func _process(dt: float) -> void:
	_t += dt
	_glow = move_toward(_glow, 1.0 if party else 0.0, dt * 2.5)
	_heat = move_toward(_heat, 1.0 if rush else 0.0, dt * 2.0)
	for c in _coins:
		c["t"] += dt
		if c["t"] >= FLY and c["pay"] > 0:
			landed.emit(c["pay"])
	_coins = _coins.filter(func(c: Dictionary) -> bool: return c["t"] < FLY)
	for x in _texts:
		x["t"] += dt
	_texts = _texts.filter(func(x: Dictionary) -> bool: return x["t"] < 1.25)
	for b in _bits:
		b["t"] += dt
		b["p"] += (b["v"] + Vector2(sin(b["t"] * 5.0 + b["s"]) * 90.0, 0)) * dt
	_bits = _bits.filter(func(b: Dictionary) -> bool: return b["p"].y < size.y + 20.0)
	if not _shouts.is_empty():
		_shouts[0]["t"] += dt
		if _shouts[0]["t"] >= _shouts[0]["life"]:
			_shouts.pop_front()
	var was := _busy
	_busy = [not (_coins.is_empty() and _texts.is_empty() and _bits.is_empty() and _shouts.is_empty()), _heat > 0.0 or _glow > 0.0]
	if _busy[0] or was[0]:               # sin nada en el aire no hay nada que volver a dibujar
		queue_redraw()
	if _busy[1] or was[1]:
		_frame.queue_redraw()

func _draw_frame() -> void:
	if _heat > 0.0:
		_draw_rush()
	if _glow > 0.0:
		_draw_party()

func _draw() -> void:
	for b in _bits:
		draw_set_transform(b["p"], b["t"] * 3.0 + b["s"], Vector2(1.0, cos(b["t"] * 7.0 + b["s"])))
		draw_rect(Rect2(-b["w"] * 0.5, -b["w"] * 0.32, b["w"], b["w"] * 0.64), b["c"])
	for c in _coins:
		if c["t"] < 0.0:
			continue
		var k: float = ease(c["t"] / FLY, -1.7)
		var p: Vector2 = c["a"].bezier_interpolate(c["b"], c["b"].lerp(c["c"], 0.5), c["c"], k)
		draw_coin(self, p, c["r"], absf(cos(c["t"] * 11.0 + c["s"])))
	draw_set_transform(Vector2.ZERO)
	for x in _texts:
		var k: float = x["t"]
		var pop := 1.0 + 0.55 * exp(-k * 9.0) * cos(k * 16.0)
		var a := clampf((1.25 - k) / 0.35, 0.0, 1.0)
		var go := Vector2(0, (46.0 if x.has("fall") else -70.0) * ease(k / 1.25, 0.4))
		_word(x["text"], x["at"] + go, x["size"], Color(x["color"], a), pop)
		if x["tag"] != "":
			_word(x["tag"], x["at"] + go + Vector2(0, -x["size"] * 0.86), 34, Color(Ui.PAPEL if x.has("fall") else Ui.NARANJA, a), pop)
	if not _shouts.is_empty():
		_draw_shout(_shouts[0])
	draw_set_transform(Vector2.ZERO)

func _draw_shout(s: Dictionary) -> void:
	var k: float = s["t"]
	var life: float = s["life"]
	var a := clampf((life - k) / 0.25, 0.0, 1.0)
	var pop := 1.0 + 1.1 * exp(-k * 11.0) * cos(k * 15.0)
	var at := Vector2(size.x * 0.5, size.y * 0.42)
	_word(s["text"], at, s["size"], Color(s["color"], a), pop, deg_to_rad(-4.0))
	if s["sub"] != "":
		_word(s["sub"], at + Vector2(0, s["size"] * 0.62), Ui.fit(Ui.title_font, s["sub"], 36, size.x * 0.86), Color(Ui.PAPEL, a * clampf(k * 6.0, 0.0, 1.0)), 1.0, deg_to_rad(-4.0))

## Palabra centrada en `at`, con contorno de plumón.
func _word(text: String, at: Vector2, size_px: int, color: Color, pop := 1.0, tilt := 0.0) -> void:
	var f := Ui.title_font
	var dim := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	at.x = clampf(at.x, dim.x * 0.5 + 16.0, size.x - dim.x * 0.5 - 16.0)
	at.y = maxf(at.y, size_px * 0.7)
	# Solo dos tamaños de letra, y se escalan: cada tamaño nuevo ocupa su propia textura.
	var base := 96 if size_px > 70 else 48
	draw_set_transform(at, tilt, Vector2.ONE * maxf(pop, 0.05) * size_px / base)
	var from := Vector2(-dim.x * 0.5 * base / size_px, base * 0.32)
	draw_string_outline(f, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, base, base / 6, Color(0.05, 0.03, 0.05, color.a))
	draw_string(f, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, base, color)

## La orilla late en naranja mientras la banda espera: apura sin tapar la comida.
func _draw_rush() -> void:
	var a := _heat * (0.26 + 0.20 * absf(sin(_t * 4.2)))
	var on := Color(Ui.NARANJA, a)
	var off := Color(Ui.NARANJA, 0.0)
	var d := 74.0
	for q: Array in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x - d, d), Vector2(d, d)], [Vector2(size.x, 0), size, size - Vector2(d, d), Vector2(size.x - d, d)],
			[size, Vector2(0, size.y), Vector2(d, size.y - d), size - Vector2(d, d)], [Vector2(0, size.y), Vector2.ZERO, Vector2(d, d), Vector2(d, size.y - d)]]:
		_frame.draw_polygon(PackedVector2Array(q), PackedColorArray([on, on, off, off]))

## Marco de luces de feria que corre por la orilla mientras dura la Fiesta.
func _draw_party() -> void:
	var n := int(size.x / 58.0)
	var m := int(size.y / 58.0)
	for i in n + 1:
		for y: float in [7.0, size.y - 7.0]:
			_lamp(Vector2(size.x * i / n, y), i)
	for i in m:
		for x: float in [7.0, size.x - 7.0]:
			_lamp(Vector2(x, size.y * (i + 0.5) / m), i)

func _lamp(at: Vector2, i: int) -> void:
	var c: Color = CONFETTI[posmod(i + int(_t * 8.0), CONFETTI.size() - 1)]
	_frame.draw_circle(at, 22.0, Color(c, 0.22 * _glow))
	_frame.draw_circle(at, 8.5, Color(c.lightened(0.35), _glow))

static func draw_coin(on: CanvasItem, at: Vector2, r: float, turn := 1.0) -> void:
	on.draw_set_transform(at, 0.0, Vector2(maxf(turn, 0.14), 1.0))
	on.draw_circle(Vector2.ZERO, r, RIM)
	on.draw_circle(Vector2.ZERO, r - 2.5, GOLD)
	on.draw_circle(Vector2.ZERO, r * 0.56, GOLD.darkened(0.18))
	on.draw_circle(Vector2(-r * 0.28, -r * 0.36), r * 0.16, Color(1, 1, 0.85))
	on.draw_set_transform(Vector2.ZERO)

## La roseta de la fama, del color de su escalón (0 a 4).
static func draw_fame(on: CanvasItem, at: Vector2, r: float, level: int) -> void:
	var c: Color = [Color("a39a90"), Ui.VERDE, Ui.FOSFO, Ui.NARANJA, Ui.ROSA][level]
	for k: float in [1.13, 1.0]:
		var pts := PackedVector2Array()
		for i in 24:
			pts.append(at + Vector2.from_angle(i * TAU / 24.0) * r * k * (1.0 if i % 2 == 0 else 0.84))
		on.draw_colored_polygon(pts, Color(0.05, 0.03, 0.05, 0.9) if k > 1.0 else c)
	on.draw_circle(at, r * 0.62, Color(0.05, 0.03, 0.05, 0.85))
	var px := int(r * 0.95)
	var n := str(level + 1)
	var w := Ui.title_font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	on.draw_string(Ui.title_font, at + Vector2(-w * 0.5, px * 0.35), n, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

static func star_points(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(at + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.46))
	return out

static func draw_star(on: CanvasItem, at: Vector2, r: float, won: bool) -> void:
	on.draw_colored_polygon(star_points(at, r + maxf(3.0, r * 0.14)), Color(0.05, 0.03, 0.05, 0.9))
	on.draw_colored_polygon(star_points(at, r), GOLD if won else Color(0.36, 0.34, 0.33))
