class_name ResultScreen
extends PanelContainer
## Fin de turno: primero la tentación («la última y nos vamos»), luego el corte.

signal encore_chosen(go: bool)
signal next_day
signal restart

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.95), 14, 44, 30))

func _reset() -> VBoxContainer:
	for c in get_children():
		c.queue_free()
	var v := Ui.vbox(10)
	add_child(v)
	visible = true
	return v

func _process(_dt: float) -> void:
	if visible:
		reset_size()
		position = (get_viewport_rect().size - size) * 0.5

func ask_encore(s: Shift) -> void:
	var v := _reset()
	var now := s.tips * float(Shift.ENCORE_MULT[s.encore])
	var then := s.tips * float(Shift.ENCORE_MULT[s.encore + 1])
	v.add_child(Ui.label("¿La última y nos vamos?", 62, Ui.FOSFO, true))
	v.add_child(Ui.label("El bote trae %s. Si aguantas otros %d segundos, se vuelve %s y más lo que caiga." % [Ui.money(now), int(Shift.ENCORE_SEC), Ui.money(then)], 27))
	v.add_child(Ui.label("Si se te van %d clientes, se rompe el bote y te quedas sin propinas." % Shift.ENCORE_MAX_LOST, 27, Ui.NARANJA))
	var left: Array[String] = []
	for m: String in s.level["carnes"]:
		if m != "campechano" and int(s.kitchen.stock.get(m, 0)) > 0:
			left.append("%d de %s" % [int(s.kitchen.stock[m]), m])
	v.add_child(Ui.label("Te queda: " + (", ".join(left) if not left.is_empty() else "nada de carne") + ".", 24, Color(Ui.PAPEL, 0.75)))
	var h := Ui.hbox(16)
	h.add_child(Ui.button("Échale, la última", func() -> void: visible = false; encore_chosen.emit(true), 34, Ui.NARANJA, Vector2(330, 74)))
	h.add_child(Ui.button("Cerrar y contar", func() -> void: visible = false; encore_chosen.emit(false), 34, Ui.PAPEL, Vector2(300, 74)))
	v.add_child(h)

func show_report(r: Dictionary, over: bool) -> void:
	var v := _reset()
	v.add_child(Ui.label("Corte de caja, día %d" % int(r["dia"]), 52, Ui.FOSFO, true))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 60)
	var lines: Array = [["Ventas", r["ventas"]], ["Propinas" + (" (se rompió el bote)" if r["bote_roto"] else ""), r["propinas"]], ["Cuota del lugar", -r["cuota"]]]
	if r["sueldo"] > 0.0:
		lines.append(["Sueldo del chalán", -r["sueldo"]])
	if r["multas"] > 0.0:
		lines.append(["Multas y «refrescos»", -r["multas"]])
	if r.has("abono"):
		lines.append(["Abono al compadre", -r["abono"]])
	for l: Array in lines:
		var name_l := Ui.label(l[0], 27)
		name_l.custom_minimum_size = Vector2(400, 0)
		g.add_child(name_l)
		var n := Ui.label(Ui.money(l[1]), 30, Ui.PAPEL if l[1] >= 0.0 else Ui.ROJO, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.custom_minimum_size = Vector2(150, 0)
		g.add_child(n)
	v.add_child(g)
	v.add_child(Ui.label("Merma: %s en carne y tortilla que nadie pagó." % Ui.money(r["merma"]), 24, Color(Ui.PAPEL, 0.75)))
	v.add_child(Ui.label("%d tacos, %d pedidos sin error, %d clientes perdidos, mejor racha %d." % [r["tacos"], r["perfectos"], r["perdidos"], r["mejor_racha"]], 24, Color(Ui.PAPEL, 0.75)))
	if r["de_menos"] > 0:
		v.add_child(Ui.label("Cobraste %s de menos. Nadie te avisó." % Ui.money(r["de_menos"]), 24, Ui.NARANJA))
	v.add_child(Ui.label("Te quedan %s" % Ui.money(r["saldo"]), 44, Ui.PAPEL if r["saldo"] >= 0.0 else Ui.ROJO, true))
	if r.get("prestamo", false):
		v.add_child(Ui.label("No alcanzó. El compadre te prestó $800; le vas a pagar $1000. No hay segunda vez.", 24, Ui.NARANJA))
	if over:
		v.add_child(Ui.label("Tronó el puesto.", 40, Ui.ROJO, true))
		v.add_child(Ui.button("Empezar de nuevo", func() -> void: visible = false; restart.emit(), 34, Ui.FOSFO, Vector2(300, 70)))
	else:
		v.add_child(Ui.button("Al mercado", func() -> void: visible = false; next_day.emit(), 34, Ui.FOSFO, Vector2(300, 70)))
