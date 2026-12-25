class_name MarketScreen
extends PanelContainer
## Antes de abrir: el mandado y las mejoras. Lo que no compres, no lo vendes;
## lo que compres de más, se echa a perder.

signal opened(basket: Dictionary)
signal tutorial
signal back

var career: Career
var level: Dictionary
var basket := {}
var _body: HBoxContainer

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.94), 0, 34, 22))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func open(p_career: Career) -> void:
	career = p_career
	level = Db.level(career.day)
	basket = {}
	var advice := Career.forecast(level, 4 + int(career.effects().get("lugares", 0)))
	for m: String in advice:
		basket[m] = maxi(0, int(advice[m]) - int(career.carry.get(m, 0)))
	while Career.basket_cost(basket) > career.money and Career.basket_cost(basket) > 0.0:
		for m: String in basket:
			basket[m] = int(basket[m] * 0.8)
	visible = true
	rebuild()

func rebuild() -> void:
	if _body != null:
		_body.queue_free()
	_body = Ui.hbox(30)
	add_child(_body)
	_body.add_child(_left())
	_body.add_child(_shopping())
	_body.add_child(_upgrades())

func _left() -> Control:
	var v := Ui.vbox(6)
	v.custom_minimum_size = Vector2(330, 0)
	v.add_child(Ui.label("Día %d" % career.day, 30, Ui.PAPEL, true))
	var t := Ui.label(level["titulo"], 54, Ui.FOSFO, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(330, 0)
	t.add_theme_constant_override("line_spacing", -14)
	v.add_child(t)
	v.add_child(Ui.label({"manana": "Abres de 8 de la mañana a 1 de la tarde", "tarde": "Abres de 2 a 6:30 de la tarde", "noche": "Abres de 8 de la noche a 1 de la mañana", "antro": "Abres de 1 a 4:30 de la mañana"}[level["turno"]], 24))
	(v.get_child(2) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var before: Array = Db.level(career.day - 1)["carnes"] if career.day > 1 else []
	var fresh: Array = (level["carnes"] as Array).filter(func(m: String) -> bool: return m not in before)
	if career.day == Db.DRINKS_FROM_DAY:
		fresh.append("refrescos")
	if career.day > 1 and not fresh.is_empty():
		var n := Ui.label("Nuevo hoy: %s. Te digo cómo en cuanto lo pidan." % " y ".join(fresh), 24, Ui.VERDE)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size = Vector2(330, 0)
		v.add_child(n)
	var air := Control.new()
	air.custom_minimum_size = Vector2(0, 14)
	v.add_child(air)
	var again := Ui.button("Practicar (tutorial)", func() -> void: tutorial.emit(), 24, Ui.PAPEL, Vector2(230, 56))
	var home := Ui.button("Inicio", func() -> void: back.emit(), 24, Ui.PAPEL, Vector2(110, 56))
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := Ui.hbox(10)
	row.add_child(home)
	row.add_child(again)
	v.add_child(row)
	var help := Ui.button("Puntos de ayuda: %s" % ("sí" if career.help else "no"), func() -> void: career.help = not career.help; rebuild(), 24, Ui.FOSFO if career.help else Ui.PAPEL, Vector2(230, 56))
	help.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(help)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	v.add_child(Ui.label("Traes %s" % Ui.money(career.money), 46, Ui.PAPEL, true))
	if career.debt > 0.0:
		v.add_child(Ui.label("Le debes %s al compadre" % Ui.money(career.debt), 24, Ui.ROJO))
	v.add_child(Ui.label("Cuota del lugar hoy: %s" % Ui.money(level["cuota"]), 24))
	v.add_child(Ui.label("Fama en el barrio: %d" % career.reputation, 24))
	if career.has_dog():
		v.add_child(Ui.label("El Firulais ya cuida el puesto", 24, Ui.VERDE))
	return v

func _shopping() -> Control:
	var v := Ui.vbox(7)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Ui.label("El mandado", 38, Ui.PAPEL, true))
	v.add_child(Ui.label("La marchanta ya te apartó lo de hoy. Cámbiale si quieres." if career.day < 3 else "La marchanta ya te apartó lo de hoy. El pastor no aguanta a mañana.", 22, Color(Ui.PAPEL, 0.75)))
	for m: String in basket:
		v.add_child(_row(m))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var cost := Career.basket_cost(basket)
	var foot := Ui.hbox(20)
	var l := Ui.label("Total %s" % Ui.money(cost), 40, Ui.PAPEL if cost <= career.money else Ui.ROJO, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(l)
	var go := Ui.button("Abrir el puesto", func() -> void: opened.emit(basket), 34, Ui.FOSFO, Vector2(260, 70))
	go.disabled = cost > career.money
	foot.add_child(go)
	v.add_child(foot)
	return v

func _row(m: String) -> Control:
	var h := Ui.hbox(8)
	var unit := Db.unit_cost(m)
	var name_l := Ui.label(Db.item_name(m), 28)
	name_l.custom_minimum_size = Vector2(118, 0)
	h.add_child(name_l)
	var info := Ui.label("$%.2f c/u%s" % [unit, "" if m == "tortilla" else ", se vende a $%d" % Db.price(m)], 21, Color(Ui.PAPEL, 0.7))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var kept := int(career.carry.get(m, 0))
	if kept > 0:
		h.add_child(Ui.label("+%d de ayer" % kept, 21, Ui.VERDE))
	var step := 10 if m == "tortilla" else 2
	h.add_child(Ui.button("–", _add.bind(m, -step), 30, Ui.PAPEL, Vector2(58, 50)))
	var n := Ui.label(str(basket[m]), 32, Ui.PAPEL, true)
	n.custom_minimum_size = Vector2(52, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(n)
	h.add_child(Ui.button("+", _add.bind(m, step), 30, Ui.PAPEL, Vector2(58, 50)))
	return h

func _add(m: String, d: int) -> void:
	basket[m] = maxi(0, int(basket[m]) + d)
	rebuild()

func _upgrades() -> Control:
	var v := Ui.vbox(8)
	v.custom_minimum_size = Vector2(430, 0)
	v.add_child(Ui.label("Para el puesto", 38, Ui.PAPEL, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := Ui.vbox(12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for id: String in Db.upgrades:
		var u: Dictionary = Db.upgrades[id]
		var h := Ui.hbox(10)
		var text := Ui.vbox(0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(Ui.label(u["nombre"], 25))
		var d := Ui.label(u["desc"], 20, Color(Ui.PAPEL, 0.7))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(270, 0)
		text.add_child(d)
		h.add_child(text)
		if id in career.upgrades:
			h.add_child(Ui.label("Tuyo", 26, Ui.VERDE, true))
		else:
			var b := Ui.button(Ui.money(u["precio"]), func() -> void: career.buy_upgrade(id); rebuild(), 26, Ui.FOSFO, Vector2(110, 52))
			b.disabled = career.money < float(u["precio"])
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
		list.add_child(h)
	v.add_child(sc)
	return v
