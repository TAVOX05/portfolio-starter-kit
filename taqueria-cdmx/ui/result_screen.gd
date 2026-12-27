class_name ResultScreen
extends Control
## Fin de turno: primero la tentación («la última y nos vamos»), luego el corte de caja: lo que se
## vendió, lo que se fue en insumos y la ganancia, con sus estrellas y lo que falta para lo que sigue.

signal encore_chosen(go: bool)
signal shop
signal again

const TITLES := ["¡Casi, casi!", "¡Ya salió el día!", "¡Qué turno!", "¡Taquería de culto!"]
const STAR_AT := [0.35, 0.75, 1.15]
const COUNT := [1.5, 2.7]        ## de cuándo a cuándo corre la cuenta

var _panel: PanelContainer
var _juice := Juice.new()
var _r := {}
var _t := 0.0
var _seen := 0                   ## estrellas que ya cayeron
var _ticks := 0
var _stars: Control
var _total: Label
var _late: Array[Control] = []   ## lo que sale cuando acaba la cuenta
var _rows: Array[Control] = []   ## los renglones de la nota
var _bar: ProgressBar
var _next_cost := 0.0

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

func _reset(gap := 10) -> VBoxContainer:
	if _panel != null:
		_panel.queue_free()
	if _juice.get_parent() != null:
		remove_child(_juice)
	_r = {}
	_late.clear()
	_juice.clear()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.95), 18, 48, 24))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	add_child(_juice)
	var v := Ui.vbox(gap)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(v)
	visible = true
	return v

static func _center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func ask_encore(s: Shift) -> void:
	var v := _reset(6)
	var now := s.tips * int(Shift.ENCORE_MULT[s.encore])
	var then := s.tips * int(Shift.ENCORE_MULT[s.encore + 1])
	v.add_child(_center(Ui.label("¿La última y nos vamos?", 66, Ui.FOSFO, true)))
	v.add_child(_center(Ui.label("Aguanta %d segundos más y tu bote crece" % int(Shift.ENCORE_SEC), 30)))
	var h := Ui.hbox(26)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(Ui.label(Ui.money(now), 64, Ui.PAPEL, true))
	h.add_child(Ui.label("»", 64, Ui.NARANJA, true))
	h.add_child(Ui.label(Ui.money(then), 96, Juice.GOLD, true))
	v.add_child(h)
	v.add_child(_center(Ui.label("Si se te van %d clientes, se rompe el bote." % Shift.ENCORE_MAX_LOST, 27, Ui.NARANJA)))
	var row := Ui.hbox(18)
	row.add_child(Ui.button("¡Échale, la última!", func() -> void: visible = false; encore_chosen.emit(true), 38, Ui.NARANJA, Vector2(380, 84)))
	row.add_child(Ui.button("Cerrar y contar", func() -> void: visible = false; encore_chosen.emit(false), 34, Ui.PAPEL, Vector2(290, 84)))
	v.add_child(row)

func show_report(r: Dictionary, career: Career) -> void:
	var v := _reset(8)
	_r = r
	_t = 0.0
	_seen = 0
	_ticks = 0
	var won := int(r["estrellas"])
	var sides := Ui.hbox(40)
	sides.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(sides)
	var left := Ui.vbox(6)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	sides.add_child(left)
	sides.add_child(_ticket(r))
	left.add_child(_center(Ui.label(TITLES[won], 60, Ui.FOSFO if won > 0 else Ui.NARANJA, true)))
	_stars = Control.new()
	_stars.custom_minimum_size = Vector2(500, 118)
	_stars.draw.connect(_draw_stars)
	left.add_child(_stars)
	left.add_child(_center(Ui.label("Ganancia", 28, Color(Ui.PAPEL, 0.8))))
	_total = _center(Ui.label("$0", 92, Juice.GOLD if int(r["total"]) >= 0 else Ui.ROJO.lightened(0.25), true))
	_total.add_theme_constant_override("line_spacing", -20)
	left.add_child(_total)
	left.add_child(_later(_center(Ui.label("%d tacos  ·  combo x%d  ·  %d %s" % [r["tacos"], r["mejor_combo"], r["fiestas"], "fiesta" if int(r["fiestas"]) == 1 else "fiestas"], 25, Color(Ui.PAPEL, 0.8)))))
	left.add_child(_later(_fame(r)))
	if int(r["total"]) < 0:
		left.add_child(_later(_center(Ui.label("Hoy ni para los insumos.\nLo que tenías guardado no se toca.", 25, Ui.NARANJA))))
	elif won == 0:
		left.add_child(_later(_center(Ui.label("Te faltaron %s para la estrella.\nLo ganado es tuyo." % Ui.money(r["falta"]), 25, Ui.NARANJA))))
	_add_goal(v, career)
	var row := Ui.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var to_shop := Ui.button("Mejorar el puesto", func() -> void: visible = false; shop.emit(), 36, Ui.FOSFO if won > 0 else Ui.PAPEL, Vector2(330, 78))
	var redo := Ui.button("Otra vez", func() -> void: visible = false; again.emit(), 36 if won == 0 else 30, Ui.PAPEL if won > 0 else Ui.FOSFO, Vector2(330 if won == 0 else 190, 78))
	for b: Button in [to_shop, redo] if won > 0 else [redo, to_shop]:
		row.add_child(b)
	v.add_child(_later(row))

## La fama: en qué escalón va el puesto, cuánto se movió hoy y qué tanto salió en su punto.
func _fame(r: Dictionary) -> Control:
	var was := float(r["fama_antes"])
	var now := float(r["fama"])
	var level := Career.fame_level(now)
	var c := Control.new()
	c.custom_minimum_size = Vector2(500, 58)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var up := now >= was
	var move := "sube" if up else "baja"
	var name_l := Ui.label(Career.fame_name(now), 27, Ui.PAPEL, true)
	name_l.position = Vector2(62, -4)
	var note := Ui.label("%d %% en su punto  ·  la fama %s %d" % [int(r["en_punto"]), move, maxi(1, absi(roundi(now) - roundi(was)))], 21, Ui.PUNTO[Punto.VERDE] if up else Ui.ROJO.lightened(0.2))
	note.position = Vector2(62, 34)
	c.add_child(name_l)
	c.add_child(note)
	c.draw.connect(func() -> void:
		Juice.draw_fame(c, Vector2(28, 28), 25, level)
		var bar := Rect2(62, 27, 430, 9)
		c.draw_style_box(Ui.box(Color(1, 1, 1, 0.16), 5, 0, 0), bar)
		var k := Career.fame_progress(now)
		c.draw_style_box(Ui.box(Ui.PUNTO[Punto.VERDE] if up else Ui.ROJO, 5, 0, 0), Rect2(bar.position, Vector2(maxf(10.0, bar.size.x * (k if up else maxf(k, Career.fame_progress(was) if Career.fame_level(was) == level else 1.0))), 9)))
		var old := k if not up else (Career.fame_progress(was) if Career.fame_level(was) == level else 0.0)
		if old > 0.02:
			c.draw_style_box(Ui.box(Ui.PAPEL, 5, 0, 0), Rect2(bar.position, Vector2(maxf(10.0, bar.size.x * old), 9))))
	return c

## La nota: entra, sale y lo que queda. Los renglones van cayendo antes de que corra la cuenta.
func _ticket(r: Dictionary) -> Control:
	_rows.clear()
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(500, 0)
	p.add_theme_stylebox_override("panel", Ui.box(Ui.PAPEL, 4, 24, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Ui.vbox(0)
	p.add_child(v)
	var jar := "Propinas"
	if r["bote_roto"]:
		jar = "Propinas (se rompió el bote)"
	elif int(r["bote_x"]) > 1:
		jar = "Propinas %s x%d" % [Ui.money(r["bote"]), int(r["bote_x"])]
	_row(v, "Vendiste", int(r["venta_tacos"]) + int(r["venta_refrescos"]) + int(r["propinas"]) + int(r["premios"]), true)
	_row(v, "%d %s" % [r["tacos"], "taco" if int(r["tacos"]) == 1 else "tacos"], r["venta_tacos"])
	if int(r["refrescos"]) > 0:
		_row(v, "%d %s" % [r["refrescos"], "refresco" if int(r["refrescos"]) == 1 else "refrescos"], r["venta_refrescos"])
	_row(v, jar, r["propinas"])
	if int(r["premios"]) > 0:
		_row(v, "Premios", r["premios"])
	_row(v, "Gastaste", -int(r["gastado"]), true)
	for g: String in Costs.GROUPS:
		if int(r["insumos"][g]) > 0:
			_row(v, Costs.GROUPS[g], -int(r["insumos"][g]))
	if int(r["regado"]) > 0:
		_row(v, "Lo que regaste", -int(r["regado"]), false, Color("b3261e"))
	_row(v, "Te quedan", r["total"], true, Color("2f7a2a") if int(r["total"]) >= 0 else Color("b3261e"))
	return p

func _row(v: VBoxContainer, what: String, amount: int, head := false, color := Ui.TINTA) -> void:
	if head and v.get_child_count() > 0:
		var line := ColorRect.new()
		line.color = Color(Ui.TINTA, 0.35)
		line.custom_minimum_size = Vector2(0, 2)
		v.add_child(line)
	var h := Ui.hbox(10)
	var a := Ui.label(what if head else "   " + what, 27 if head else 23, color, head)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Ui.label(Ui.money(amount), 27 if head else 23, color, head))
	h.modulate.a = 0.0
	v.add_child(h)
	_rows.append(h)

## Qué tan cerca queda la siguiente mejora: con lo que hoy cayó, la barra avanza a la vista.
func _add_goal(v: VBoxContainer, career: Career) -> void:
	_bar = null
	var id := career.next_upgrade()
	if id == "":
		return
	var u: Dictionary = Db.upgrades[id]
	_next_cost = float(u["precio"])
	var text := "¡Ya te alcanza!  %s" % u["nombre"] if career.money >= _next_cost else "Te faltan %s para: %s" % [Ui.money(_next_cost - career.money), u["nombre"]]
	v.add_child(_later(_center(Ui.label(text, 28, Ui.VERDE if career.money >= _next_cost else Ui.PAPEL))))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.max_value = _next_cost
	_bar.add_theme_stylebox_override("background", Ui.box(Color(1, 1, 1, 0.15), 8, 0, 0))
	_bar.add_theme_stylebox_override("fill", Ui.box(Ui.VERDE, 8, 0, 0))
	v.add_child(_later(_bar))

func _later(c: Control) -> Control:
	c.modulate.a = 0.0
	_late.append(c)
	return c

## Quien ya tiene prisa toca y ve todo de una vez.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not _r.is_empty():
		_t = maxf(_t, COUNT[1])

func _process(dt: float) -> void:
	if not visible or _panel == null:
		return
	_panel.reset_size()
	_panel.position = (size - _panel.size) * 0.5
	if _r.is_empty():
		return
	_t += dt
	var won := int(_r["estrellas"])
	while _seen < won and _t >= STAR_AT[_seen]:
		_seen += 1
		Sfx.play("star", -2.0, pow(2.0, [0, 4, 7][_seen - 1] / 12.0))
		Ajustes.buzz(40)
		_juice.confetti(26 * _seen)
	var k := clampf((_t - COUNT[0]) / (COUNT[1] - COUNT[0]), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 2.4)
	_total.text = ("+" if int(_r["total"]) > 0 else "") + Ui.money(float(_r["total"]) * eased)
	for i in _rows.size():
		_rows[i].modulate.a = clampf((_t - 0.3 - 0.1 * i) * 6.0, 0.0, 1.0)
	if int(k * 14.0) > _ticks and k < 1.0:
		_ticks = int(k * 14.0)
		Sfx.play("tick", -8.0, 1.0 + 0.5 * k)
	if k >= 1.0 and _late[0].modulate.a == 0.0:
		Sfx.play("cash", -2.0, 1.0)
		if _r["record"]:
			_juice.shout("¡Récord!", "", Ui.ROSA, 120, 1.4)
			_juice.confetti(80)
	if k >= 1.0:
		for c in _late:
			c.modulate.a = move_toward(c.modulate.a, 1.0, maxf(dt, 0.001) * 5.0)
	if _bar != null:
		_bar.value = float(_r["antes"]) + maxf(0.0, _r["total"]) * clampf((_t - COUNT[1]) / 0.8, 0.0, 1.0)
	_stars.queue_redraw()

func _draw_stars() -> void:
	for i in 3:
		var at := Vector2(_stars.size.x * 0.5 + (i - 1) * 150.0, 66.0 - (12.0 if i == 1 else 0.0))
		var r := 56.0 if i == 1 else 46.0
		Juice.draw_star(_stars, at, r, false)
		if i < _seen:
			var age: float = _t - STAR_AT[i]
			Juice.draw_star(_stars, at, r * (1.0 + 1.6 * exp(-age * 9.0) * cos(age * 12.0)), true)
