class_name NextList
extends PanelContainer
## «Siguen»: los próximos cinco tacos de un vistazo, sin leer los globos.
## El color de la franja es el mismo que trae el globo del cliente.

const ROWS := 5
const WIDTH := 214.0
const SEAT_COLOR := [Color("4fc3f7"), Color("ff8a1f"), Color("ff6fa5"), Color("7ddc6a"), Color("c79bff"), Color("ffe04a")]
const MEAT_NAME := {"campechano": "Campechano", "pastor": "Pastor", "suadero": "Suadero", "longaniza": "Longaniza", "tripa": "Tripa", "cabeza": "Cabeza", "lengua": "Lengua"}
const EXTRA := {"limon": "limón", "salsa_verde": "salsa verde", "salsa_roja": "salsa roja", "salsa_arbol": "de árbol"}

var _box := Ui.vbox(4)
var _sig := ""
var _s: Shift
var _t := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_stylebox_override("panel", Ui.box(Color(0.05, 0.047, 0.05, 0.86), 10, 9, 7))
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)

## Con la banda encima, el encabezado dice cuántos faltan y se va gastando.
func _draw() -> void:
	if _s == null or not _s.is_rush():
		return
	var hurry := _s.rush_left < 6.0
	var beat := 0.5 + 0.5 * sin(_t * (13.0 if hurry else 6.5))
	var c := (Ui.ROJO if hurry else Ui.NARANJA).lerp(Ui.FOSFO, 0.35 * beat)
	var r := Rect2(0, 0, size.x, 40)
	draw_style_box(Ui.box(c.darkened(0.55), 10, 0, 0), r)
	draw_style_box(Ui.box(c, 10, 0, 0), Rect2(r.position, Vector2(maxf(20.0, r.size.x * clampf(_s.rush_left / _s.rush_time(), 0.0, 1.0)), r.size.y)))

func _process(dt: float) -> void:
	_t += dt
	if _s != null and _s.is_rush():
		queue_redraw()

func refresh(s: Shift) -> void:
	_s = s
	var rows := TacoQueue.build(s, ROWS)
	visible = not rows.is_empty() or s.is_rush()
	var lines: Array = rows.map(_text)
	var left := s.rush_pending() if s.is_rush() else -1
	var sig := str(lines, left)
	if sig == _sig:
		return
	_sig = sig
	for n in _box.get_children():
		_box.remove_child(n)
		n.queue_free()
	_box.add_child(Ui.label("Siguen", 24, Ui.FOSFO, true) if left < 0 else Ui.label("La banda: faltan %d" % left if left > 1 else "La banda: ¡el último!", 25, Ui.TINTA, true))
	queue_redraw()
	for i in lines.size():
		_box.add_child(_row(lines[i], i == 0))
	reset_size()

## [asiento, título, detalle, ¿ya va avanzado?]
static func _text(r: Dictionary) -> Array:
	var extras: Array = r["extras"].filter(func(x: String) -> bool: return x not in Db.DRINKS).map(func(x: String) -> String: return EXTRA[x])
	var plus := "" if extras.is_empty() else "+ " + ", ".join(extras)
	for x: String in r["extras"]:
		if x in Db.DRINKS:
			plus += ("" if plus == "" else "\n") + "+ refresco de " + String(Db.DRINKS[x])
	var seat: int = r["customer"].seat
	if r["deliver"]:
		return [seat, "¡Entrega!" if plus == "" else "Falta en el plato", "Toca su plato" if plus == "" else plus, true]
	var it: Order.Item = r["item"]
	if r["served"]:
		return [seat, MEAT_NAME[it.meat], "Falta " + " y ".join(r["missing"].map(_veg_name)), true]
	var title: String = MEAT_NAME[it.meat]
	if it.meat == "tripa":
		title += " dorada" if it.state == "bien_dorada" else " suave"
	var veg := it.toppings.filter(func(x: String) -> bool: return x != "pina")
	var detail := "Con todo" if veg.size() == 2 else ("Sin verdura" if veg.is_empty() else "Solo " + String(veg[0]))
	if it.meat == "pastor" and "pina" not in it.toppings:
		detail += ", sin piña"
	if it.tortilla == "con_copia":
		detail += ", copia"
	return [seat, title, detail + ("" if plus == "" else "\n" + plus), false]

static func _veg_name(x: String) -> String:
	return "piña" if x == "pina" else x

func _row(line: Array, first: bool) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := Ui.box(Color(1, 1, 1, 0.16 if first else 0.05), 5, 9, 3)
	st.border_width_left = 7
	st.border_color = SEAT_COLOR[int(line[0]) % SEAT_COLOR.size()]
	st.content_margin_left = 15
	p.add_theme_stylebox_override("panel", st)
	var v := Ui.vbox(-5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Ui.label(line[1], 28 if first else 23, Ui.VERDE if line[3] else Ui.PAPEL, true))
	v.add_child(Ui.label(line[2], 20 if first else 18, Color(Ui.PAPEL, 0.95 if first else 0.8)))
	p.add_child(v)
	return p
