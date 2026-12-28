class_name ScoreBar
extends Control
## El marcador: la ganancia que llevas (lo vendido menos lo gastado), las tres estrellas del día, el medidor de la Fiesta, el combo,
## el tiempo y la fama del puesto. La cifra corre cuando aterrizan las monedas.

const DIM := Vector2(678, 76)
const DIM_LESSON := Vector2(432, 76)
const TRACK := Rect2(224, 20, 188, 12)
const PARTY := Rect2(224, 54, 188, 14)

var shift: Shift
var shown := 0.0
var flying := 0              ## dinero que todavía va por el aire
var _pop := 0.0
var _hurt := 0.0
var _combo_pop := 0.0
var _star_pop := [0.0, 0.0, 0.0]
var _fame_pop := 0.0          ## positivo si subió, negativo si bajó
var _t := 0.0
var _sig := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func bind(s: Shift) -> void:
	shift = s
	shown = 0.0
	flying = 0
	_sig = 0
	size = DIM_LESSON if s is Practice else DIM
	custom_minimum_size = size

func cash_point() -> Vector2:
	return get_global_rect().position + Vector2(74, 34)

func land(amount: int) -> void:
	flying = maxi(0, flying - amount)
	_pop = 1.0

func hurt() -> void:
	_hurt = 1.0

func bump_combo() -> void:
	_combo_pop = 1.0

func bump_star(n: int) -> void:
	_star_pop[n - 1] = 1.0

func bump_fame(delta: float) -> void:
	_fame_pop = signf(delta)

func _process(dt: float) -> void:
	if shift == null or not is_visible_in_tree():
		return
	_t += dt
	var goal := float(shift.total() - (flying if shift.total() > flying else 0))      # en rojo solo si de veras vas perdiendo
	shown = goal if absf(goal - shown) < 1.0 else lerpf(shown, goal, 1.0 - exp(-dt * 9.0))
	_pop = move_toward(_pop, 0.0, dt * 4.0)
	_hurt = move_toward(_hurt, 0.0, dt * 1.6)
	_combo_pop = move_toward(_combo_pop, 0.0, dt * 2.5)
	_fame_pop = move_toward(_fame_pop, 0.0, dt * 1.2)
	for i in 3:
		_star_pop[i] = move_toward(_star_pop[i], 0.0, dt * 1.6)
	var party := shift.is_party()
	var now := hash([shown, _pop, _hurt, _combo_pop, _fame_pop, _star_pop, shift.tips, shift.earned, shift.spent(), shift.stars, shift.party, shift.streak, shift.fame,
		ceili(shift.time_left()), shift.is_open(), _blinks(), int(_t * 8.0) if party else 0, shift.party_left if party else 0.0, Idioma.now])
	if now != _sig:                      # casi todo el tiempo dice lo mismo: no hace falta volver a escribirlo
		_sig = now
		queue_redraw()

## Los últimos segundos parpadean en rojo.
func _blinks() -> bool:
	return ceili(shift.time_left()) <= 15 and shift.is_open() and fmod(_t, 0.6) < 0.3

func _draw() -> void:
	if shift == null:
		return
	draw_style_box(Ui.box(Color(0.05, 0.047, 0.05, 0.86), 12), Rect2(Vector2.ZERO, size))
	var lesson := shift is Practice
	_text("Ganancia", Vector2(17, 19), 17, Color(Ui.PAPEL, 0.75), 1.0, 86.0)
	_text(Ui.money(shown), Vector2(16 + 5.0 * _hurt * sin(_t * 60.0), 49), 38, Ui.FOSFO.lerp(Color.WHITE, _pop).lerp(Ui.ROJO.lightened(0.2), minf(1.0, _hurt * 1.5)), 1.0 + 0.16 * _pop)
	if shift.tips > 0 and not lesson:
		_text(Idioma.t("Propina %s") % Ui.money(shift.tips), Vector2(108, 19), 17, Juice.GOLD, 1.0, TRACK.position.x - 116.0)
	_text(Idioma.t("Vendes %s, gastas %s") % [Ui.money(shift.earned), Ui.money(shift.spent())], Vector2(17, 68), 18, Ui.PAPEL, 1.0, TRACK.position.x - 25.0)
	if not lesson:
		_draw_stars()
	_draw_party(lesson)
	_draw_combo(Vector2(464 if not lesson else 384, 38))
	if not lesson:
		var left := ceili(shift.time_left())
		_text("%d:%02d" % [left / 60, left % 60] if shift.is_open() else "Cierre", Vector2(518, 37), 34 if shift.is_open() else 28, Ui.ROJO if _blinks() else Ui.PAPEL, 1.0, 84.0)
		_text(Idioma.t("Día %d") % int(shift.level["dia"]), Vector2(519, 62), 21, Color(Ui.PAPEL, 0.75), 1.0, 82.0)
		_draw_fame(Vector2(636, 31))

## La roseta dice el escalón y su aro cuánto falta para el que sigue.
func _draw_fame(at: Vector2) -> void:
	var tone := Ui.PAPEL
	if _fame_pop != 0.0:
		tone = Ui.PAPEL.lerp(Ui.PUNTO[Punto.VERDE] if _fame_pop > 0.0 else Ui.ROJO, minf(1.0, absf(_fame_pop) * 1.6))
	draw_arc(at, 27.0, 0.0, TAU, 32, Color(1, 1, 1, 0.16), 4.0, true)
	draw_arc(at, 27.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, Career.fame_progress(shift.fame)), 32, tone, 4.0, true)
	Juice.draw_fame(self, at, 19.0 * (1.0 + 0.35 * maxf(0.0, _fame_pop)), Career.fame_level(shift.fame))
	var fame := Idioma.t("Fama")
	_text(fame, Vector2(636.0 - minf(39.0, _wide(fame, 18) * 0.5), 71), 18, tone, 1.0, 78.0)

static func _wide(s: String, px: int) -> float:
	return Ui.title_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

## `room` es el ancho que hay: si la frase no cabe, se achica.
func _text(s: String, at: Vector2, px: int, c: Color, k := 1.0, room := 0.0) -> void:
	s = Idioma.t(s)
	if room > 0.0:
		k *= minf(1.0, room / maxf(1.0, _wide(s, px)))
	var base := 48 if px > 26 else 24      # dos tamaños y se escalan: menos texturas
	draw_set_transform(at, 0.0, Vector2.ONE * k * px / base)
	draw_string(Ui.title_font, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, base, c)
	draw_set_transform(Vector2.ZERO)

func _bar(r: Rect2, k: float, c: Color) -> void:
	draw_style_box(Ui.box(Color(1, 1, 1, 0.16), 6), r)
	if k > 0.02:
		draw_style_box(Ui.box(c, 6), Rect2(r.position, Vector2(maxf(r.size.x * k, 12.0), r.size.y)))

## Cada tercio de la barra es una estrella, aunque cueste distinto.
func _draw_stars() -> void:
	var k := 0.0
	var from := 0.0
	for n in 3:
		var to := float(shift.goal(n + 1))
		k += clampf((shown - from) / (to - from), 0.0, 1.0) / 3.0
		from = to
	_bar(TRACK, k, Juice.GOLD)
	for n in 3:
		var at := TRACK.position + Vector2(TRACK.size.x * (n + 1) / 3.0 - 4.0, TRACK.size.y * 0.5)
		Juice.draw_star(self, at, 14.0 + 16.0 * _star_pop[n], shift.stars > n)

func _draw_party(lesson: bool) -> void:
	var r := PARTY if not lesson else Rect2(224, 44, 110, 14)
	var c := Ui.ROSA
	var k := shift.party
	if shift.is_party():
		c = Juice.CONFETTI[int(_t * 8.0) % 5]
		k = clampf(shift.party_left / shift.party_seconds(), 0.0, 1.0)
	_bar(r, k, c)
	_text("FIESTA", r.position + Vector2(4, -3), 19, c if k > 0.0 else Color(Ui.PAPEL, 0.6))

func _draw_combo(at: Vector2) -> void:
	var m := shift.combo()
	var c: Color = [Color(0.45, 0.43, 0.42), Ui.VERDE, Ui.FOSFO, Ui.NARANJA, Ui.ROSA][m - 1]
	draw_circle(at, 31.0, Color(0, 0, 0, 0.5))
	# El aro se llena con cada pedido sin fallar; completo, sube el combo.
	var k := 1.0 if m == Shift.COMBO_MAX else float(shift.streak % Shift.COMBO_STEP) / Shift.COMBO_STEP
	draw_arc(at, 29.0, 0.0, TAU, 32, Color(1, 1, 1, 0.16), 5.0, true)
	if k > 0.0:
		draw_arc(at, 29.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, c, 5.0, true)
	var px := 38
	var w := Ui.title_font.get_string_size("x%d" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var s := 1.0 + 0.9 * _combo_pop
	_text("x%d" % m, at + Vector2(-w * 0.5, 13) * s, px, c if m > 1 else Ui.PAPEL, s)
