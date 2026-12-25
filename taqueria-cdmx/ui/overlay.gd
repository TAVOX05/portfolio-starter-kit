class_name CookOverlay
extends Control
## Anillos de cocción y avisos sobre la comida. Se desvanecen con el nivel:
## día 1-2 completos, día 3 tenues, día 4 en adelante no existen.

var view: PuestoView
var shift: Shift

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if shift == null or view == null:
		return
	var a := float(shift.level["anillo"])
	if a <= 0.0:
		return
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
		if k.comal[i].t >= Kitchen.TORTILLA_WARM and k.comal[i].t < Kitchen.TORTILLA_BURN:
			draw_circle(view.screen(Layout.comal_slot(i)) + Vector2(0, -34), 7, Color(Ui.VERDE, a))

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
