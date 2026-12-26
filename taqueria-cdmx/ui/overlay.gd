class_name CookOverlay
extends Control
## Anillos de cocción sobre la comida, más tenues con los días, y el dedo del tutorial.

const EXTRA_COLOR := {"limon": Color("a6d93a"), "salsa_verde": Color("4caf3d"), "salsa_roja": Color("e5392c"), "salsa_arbol": Color("ff8a1f"), "refresco_cola": Color("a9643c"), "refresco_toronja": Color("ff7a6b"), "refresco_manzana": Color("e8b53a")}

var view: PuestoView
var shift: Shift
var floor_y := 1.0e6              ## de aquí para abajo es del marcador
var guide := {}                ## paso de Coach que se está señalando
var next: Array = []           ## los puntos 2 y 3
var finger := true             ## en lecciones, el dedo hace el gesto; después basta el número
var trash := Vector2.ZERO
var carry := {}                ## lo que trae el dedo (TouchInput.carry)
var _t := 0.0
var _taps: Array = []          ## destellos de lo que agarró el dedo: [punto, tamaño, edad]

func tapped(at: Vector2, size_px: float) -> void:
	_taps.append([at, size_px, 0.0])

func _process(dt: float) -> void:
	_t += dt
	for t: Array in _taps:
		t[2] += dt
	_taps = _taps.filter(func(t: Array) -> bool: return t[2] < 0.28)
	queue_redraw()

func _draw() -> void:
	if shift == null or view == null:
		return
	var a := float(shift.level["anillo"])
	if a > 0.0:
		_cook_marks(a)
	_owners()
	for t: Array in _taps:                 # se ve qué se tocó aunque el dedo lo tape
		var k: float = t[2] / 0.28
		draw_circle(t[0], t[1], Color(Ui.FOSFO, 0.20 * (1.0 - k)))
		draw_arc(t[0], t[1] * (0.9 + 0.35 * k), 0, TAU, 40, Color(Ui.FOSFO, 0.95 * (1.0 - k)), 5.0, true)
	if not carry.is_empty():
		_carried()
	for i in range(next.size() - 1, -1, -1):
		_pin(_at(next[i]["at"]), i + 2)
	if not guide.is_empty():
		_finger(_at(guide["at"]), guide["kind"], _at(guide["to"]) if guide["to"] != null else Vector2.ZERO)

## Abajo de cada plato, cómo va su pedido: un tramo por taco, que se llena con la tortilla, la
## carne y la verdura, y un punto por cada salsa o refresco. Trae el color de su cliente.
func _owners() -> void:
	for i in shift.kitchen.plates.size():
		var p := TacoQueue.progress(shift, i)
		if p.is_empty():
			continue
		var c := shift.kitchen.plates[i].owner
		var at := view.plate_pos(i) + Vector3(0, 0.01, 0.116)
		var mid := view.screen(at)
		var w := maxf(196.0, view.screen(at + Vector3(0.12, 0, 0)).x - view.screen(at - Vector3(0.12, 0, 0)).x)
		_progress(Rect2(mid.x - w * 0.5, minf(mid.y - 13.0, floor_y - 28.0), w, 26), p, NextList.SEAT_COLOR[c.seat % NextList.SEAT_COLOR.size()])

func _progress(r: Rect2, p: Dictionary, mine: Color) -> void:
	var ready: bool = p["ready"]
	var back := Ui.box(Ui.VERDE if ready else Color(0.05, 0.047, 0.05, 0.92), 9, 0, 0)
	back.border_width_left = 7
	back.border_color = mine
	draw_style_box(back, r)
	if ready:
		_centered("¡Listo! Tócalo", r, 21, Ui.TINTA)
		return
	var tacos: Array = p["tacos"]
	var extras: Array = p["extras"]
	_centered("%d/%d" % [p["done"], tacos.size()], Rect2(r.position + Vector2(9, 0), Vector2(42, r.size.y)), 21, Ui.PAPEL)
	var left := r.position.x + 54.0
	var step := (r.end.x - 7.0 - extras.size() * 19.0 - left) / tacos.size()
	for i in tacos.size():
		var cell := Rect2(left + step * i, r.position.y + 7, step - 4.0, r.size.y - 14)
		draw_rect(cell, Color(1, 1, 1, 0.17))
		var n: int = tacos[i]
		if n > 0:
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * [0.0, 0.34, 0.70, 1.0][n], cell.size.y)), [Color.WHITE, Color("f0d9a8"), Ui.NARANJA, Ui.VERDE][n])
	for i in extras.size():
		var at := Vector2(r.end.x - 13.0 - 19.0 * (extras.size() - 1 - i), r.get_center().y)
		draw_circle(at, 7.5, Color(1, 1, 1, 0.22))
		if extras[i][1]:
			draw_circle(at, 7.5, EXTRA_COLOR[extras[i][0]])
		else:
			draw_arc(at, 6.5, 0, TAU, 20, EXTRA_COLOR[extras[i][0]], 2.5, true)

func _centered(text: String, r: Rect2, px: int, c: Color) -> void:
	var w := Ui.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(Ui.title_font, r.position + Vector2((r.size.x - w) * 0.5, r.size.y * 0.5 + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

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
