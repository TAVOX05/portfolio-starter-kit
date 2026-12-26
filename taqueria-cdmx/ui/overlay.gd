class_name CookOverlay
extends Control
## Anillos de cocción sobre la comida, más tenues con los días, y el dedo del tutorial.

var view: PuestoView
var shift: Shift
var guide := {}                ## paso de Coach que se está señalando
var next: Array = []           ## los puntos 2 y 3
var finger := true             ## en lecciones, el dedo hace el gesto; después basta el número
var trash := Vector2.ZERO
var carry := {}                ## lo que trae el dedo (TouchInput.carry)
var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	if shift == null or view == null:
		return
	var a := float(shift.level["anillo"])
	if a > 0.0:
		_cook_marks(a)
	_owners()
	if not carry.is_empty():
		_carried()
	for i in range(next.size() - 1, -1, -1):
		_pin(_at(next[i]["at"]), i + 2)
	if not guide.is_empty():
		_finger(_at(guide["at"]), guide["kind"], _at(guide["to"]) if guide["to"] != null else Vector2.ZERO)

## Cada plato lleva la franja del color de su cliente, el mismo del globo y de la lista.
func _owners() -> void:
	for i in shift.kitchen.plates.size():
		var c := shift.kitchen.plates[i].owner
		if c == null or c.phase != Customer.Phase.WAITING:
			continue
		var at := view.plate_pos(i) + Vector3(0, 0.01, 0.116)
		var a := view.screen(at - Vector3(0.10, 0, 0))
		var b := view.screen(at + Vector3(0.10, 0, 0))
		draw_line(a, b, Color(0, 0, 0, 0.6), 15.0, true)
		draw_line(a, b, NextList.SEAT_COLOR[c.seat % NextList.SEAT_COLOR.size()], 9.0, true)

## Número en un disco, un poco arriba para no tapar la comida.
func _pin(at: Vector2, n: int) -> void:
	var first := n == 1
	var r := 25.0 if first else 18.0
	var c := at + Vector2(0, -46.0 - (6.0 * absf(sin(_t * 4.0)) if first else 0.0))
	var col := Ui.FOSFO if first else Color(Ui.PAPEL, 0.92)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.7), c + Vector2(r * 0.55, r * 0.7), c + Vector2(0, r + 13.0)]), Color(0, 0, 0, 0.7))
	draw_circle(c, r + 4.0, Color(0, 0, 0, 0.7))
	draw_circle(c, r, col)
	var size_px := 36 if first else 26
	var w := Ui.title_font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(Ui.title_font, c + Vector2(-w * 0.5, size_px * 0.34), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Ui.TINTA)

## Aros donde sí se puede soltar y, arriba del dedo, qué traes en la mano.
func _carried() -> void:
	for t: Vector3 in carry["targets"]:
		var c := view.screen(t)
		draw_circle(c, 44, Color(Ui.VERDE, 0.16))
		draw_arc(c, 44 + 3.0 * sin(_t * 7.0), 0, TAU, 36, Ui.VERDE, 5.0, true)
	var text: String = carry["text"]
	var w := Ui.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var at: Vector2 = carry["pos"] + Vector2(-w * 0.5, -88)
	draw_style_box(Ui.box(Color(0, 0, 0, 0.75), 8, 0, 0), Rect2(at + Vector2(-12, -29), Vector2(w + 24, 40)))
	draw_string(Ui.title_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Ui.PAPEL)

func _at(p: Variant) -> Vector2:
	if p is Vector3:
		return view.screen(p)
	if p is Customer:
		return Vector2(view.customer_screen(p).x, 118)
	return trash

## Un dedo que hace el gesto en el lugar exacto, en bucle.
func _finger(from: Vector2, kind: String, to: Vector2) -> void:
	var pulse := fmod(_t, 1.1) / 1.1
	draw_arc(from, 34.0 + 26.0 * pulse, 0, TAU, 40, Color(Ui.FOSFO, 1.0 - pulse), 6.0, true)
	if kind != "wait":
		if not finger and kind in ["tap", "chop"]:
			_pin(from, 1)
			return
		if not next.is_empty():
			_pin(from, 1)
	var tip := from
	var press := 0.0
	match kind:
		"wait":
			return
		"tap":
			press = 1.0 if pulse < 0.35 else 0.0
		"chop":
			press = 1.0 if fmod(_t, 0.32) < 0.13 else 0.0
		"hold":
			press = 1.0
			draw_arc(from, 40, -PI / 2, -PI / 2 + TAU * pulse, 32, Ui.PAPEL, 9.0, true)
		"drag":
			press = 1.0
			var dir := (to - from).normalized()
			draw_dashed_line(from, to, Color(0, 0, 0, 0.55), 13.0, 22.0)
			draw_dashed_line(from, to, Ui.FOSFO, 7.0, 22.0)
			draw_colored_polygon(PackedVector2Array([to + dir * 22, to + dir.orthogonal() * 20 - dir * 12, to - dir.orthogonal() * 20 - dir * 12]), Ui.FOSFO)
			tip = from.lerp(to, smoothstep(0.1, 0.85, fmod(_t, 1.6) / 1.6))
	var r := 25.0 - 5.0 * press
	draw_circle(tip, r + 4.0, Color(0, 0, 0, 0.55))
	draw_circle(tip, r, Color(Ui.PAPEL, 0.95))
	draw_circle(tip, r * 0.55, Ui.NARANJA if press > 0.0 else Color(Ui.NARANJA, 0.45))

func _cook_marks(a: float) -> void:
	var k := shift.kitchen
	for p in k.pieces:
		var c := view.screen(view.held_pos if p == view.held else Layout.pot_slot(p.slot) + Vector3(0, 0.03, 0))
		_ring(c, p, a)
	for i in k.piles.size():
		var pile := k.piles[i]
		if pile.is_empty() or pile.is_chopped(k.chop_bonus()):
			continue
		var c := view.screen(Layout.BLOCK + Layout.PILES[i])
		draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * pile.hits / pile.required_hits(k.chop_bonus()), 40, Color(Ui.FOSFO, a), 6.0, true)
	for i in k.comal.size():
		var t := k.comal[i].t
		var c := view.screen(Layout.comal_slot(i))
		if t < Kitchen.TORTILLA_WARM or k.is_burnt(k.comal[i]):
			continue
		var left := (k.tortilla_burn - t) / (k.tortilla_burn - Kitchen.TORTILLA_WARM)
		if left > 0.45 or k.party or k.fx.has("chalan"):
			draw_circle(c + Vector2(0, -34), 7, Color(Ui.VERDE, a))
		else:                                  # se está pasando: el aro se acaba y parpadea
			var hurry := Ui.ROSA if left < 0.2 else Ui.NARANJA
			var blink := 0.55 + 0.45 * absf(sin(_t * (12.0 if left < 0.2 else 6.0)))
			draw_arc(c, 40, -PI / 2, -PI / 2 + TAU * left / 0.45, 32, Color(hurry, blink), 8.0, true)

func _ring(c: Vector2, p: MeatPiece, a: float) -> void:
	var good := "bien_dorada" if p.meat == "tripa" else "jugoso_sellado"
	var w := CookModel.window(p.meat, good)
	var total := w.y * 1.25
	var r := 58.0
	draw_arc(c, r, 0, TAU, 48, Color(0, 0, 0, 0.45 * a), 9.0, true)
	draw_arc(c, r, -PI / 2 + TAU * w.x / total, -PI / 2 + TAU * w.y / total, 24, Color(Ui.VERDE, a), 9.0, true)
	if p.meat == "tripa":
		var s := CookModel.window("tripa", "suave")
		draw_arc(c, r, -PI / 2 + TAU * s.x / total, -PI / 2 + TAU * s.y / total, 24, Color(Ui.PAPEL, a), 9.0, true)
	var t := -PI / 2 + TAU * minf(p.cook / total, 1.0)
	draw_line(c + Vector2.from_angle(t) * (r - 11), c + Vector2.from_angle(t) * (r + 11), Color(1, 1, 1, a), 5.0, true)
