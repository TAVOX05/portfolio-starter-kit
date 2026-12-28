class_name ResultScreen
extends Control
## Fin del día: las estrellas que ganaste, el dinero que dejó y cuánto llevas juntado de cada cosa.
## La nota de lo vendido y lo gastado, y la fama, solo salen con «Ver cuentas».

signal shop
signal again
signal finale                    ## sacó el último día con su puesto completo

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
var _books: Control              ## la nota y la fama; escondidas hasta que las pidan
var _books_button: Button
var _bar: ProgressBar
var _counts := true              ## la barra es de dinero y va subiendo con la ganancia

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.12)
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
	_books = Ui.vbox(10)
	_books.visible = false
	_books.add_child(_ticket(r))
	_books.add_child(_fame(r))
	sides.add_child(_books)
	left.add_child(_center(Ui.label("¡Taquería de leyenda!" if r.get("final", false) else TITLES[won], 60, Ui.FOSFO if won > 0 else Ui.NARANJA, true)))
	_stars = Control.new()
	_stars.custom_minimum_size = Vector2(500, 118)
	_stars.draw.connect(_draw_stars.bind(_stars))
	left.add_child(_stars)
	left.add_child(_center(Ui.label("Ganancia de hoy", 28, Color(Ui.PAPEL, 0.8))))
	_total = _center(Ui.label("$0", 92, Juice.GOLD if int(r["total"]) >= 0 else Ui.ROJO.lightened(0.25), true))
	_total.add_theme_constant_override("line_spacing", -20)
	left.add_child(_total)
	left.add_child(_later(_savings(r, career)))
	if int(r["total"]) < 0:
		left.add_child(_later(_center(Ui.label("Hoy ni para los insumos.\nLo que tenías guardado no se toca.", 25, Ui.NARANJA))))
	elif won == 0:
		left.add_child(_later(_center(Ui.label(Idioma.t("Te faltaron %s para la estrella.\nLo ganado es tuyo.") % Ui.money(r["falta"]), 25, Ui.NARANJA))))
	_add_goal(v, career)
	var row := Ui.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var to_shop := Ui.button("Mejorar el puesto", func() -> void: visible = false; shop.emit(), 36, Ui.FOSFO if won > 0 else Ui.PAPEL, Vector2(330, 78))
	var redo := Ui.button("Otra vez", func() -> void: visible = false; again.emit(), 36 if won == 0 else 30, Ui.PAPEL if won > 0 else Ui.FOSFO, Vector2(330 if won == 0 else 190, 78))
	if r.get("final", false):
		to_shop = Ui.button("Ver el final", func() -> void: visible = false; finale.emit(), 36, Ui.ROSA, Vector2(330, 78))
	if r.get("final", false):
		redo.visible = false
	for b: Button in [to_shop, redo] if won > 0 else [redo, to_shop]:
		row.add_child(b)
	_books_button = Ui.button("Ver cuentas", _toggle_books, 28, Color("4a4648"), Vector2(230, 78))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_books_button.add_theme_color_override(state, Ui.PAPEL)
	row.add_child(_books_button)
	v.add_child(_later(row))

func _toggle_books() -> void:
	_books.visible = not _books.visible
	_books_button.text = "Ocultar cuentas" if _books.visible else "Ver cuentas"

## Lo juntado hasta hoy: las estrellas de todos los días y el dinero guardado.
func _savings(r: Dictionary, career: Career) -> Control:
	var h := Ui.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(Ui.label("Llevas", 30, Color(Ui.PAPEL, 0.8)))
	var n := career.total_stars()
	for t: Array in [[func(c: Control) -> void: Juice.draw_star(c, Vector2(20, 24), 19, true), "%s%s" % [Idioma.t("%d estrella" if n == 1 else "%d estrellas") % n, " (+%d)" % int(r["nuevas"]) if int(r["nuevas"]) > 0 else ""]],
		[func(c: Control) -> void: Juice.draw_coin(c, Vector2(20, 24), 18), Ui.money(career.money)]]:
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(40, 48)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.draw.connect((t[0] as Callable).bind(icon))
		h.add_child(icon)
		h.add_child(Ui.label(t[1], 42, Ui.PAPEL, true))
	return h

## La fama: en qué escalón va el puesto, cuánto se movió hoy y qué tanto salió en su punto.
func _fame(r: Dictionary) -> Control:
	var was := float(r["fama_antes"])
	var now := float(r["fama"])
	var level := Career.fame_level(now)
	var c := Control.new()
	c.custom_minimum_size = Vector2(500, 58)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var up := now >= was
	var name_l := Ui.label(Career.fame_name(now), 27, Ui.PAPEL, true)
	name_l.position = Vector2(62, -4)
	var note := Ui.label(Idioma.t("%d %% en su punto  ·  la fama sube %d" if up else "%d %% en su punto  ·  la fama baja %d") % [int(r["en_punto"]), maxi(1, absi(roundi(now) - roundi(was)))], 21, Ui.PUNTO[Punto.VERDE] if up else Ui.ROJO.lightened(0.2))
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

## La nota: entra, sale y lo que queda.
func _ticket(r: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(500, 0)
	p.add_theme_stylebox_override("panel", Ui.box(Ui.PAPEL, 4, 24, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Ui.vbox(0)
	p.add_child(v)
	_row(v, "Vendiste", int(r["venta_tacos"]) + int(r["venta_refrescos"]) + int(r["propinas"]) + int(r["premios"]), true)
	_row(v, Idioma.t("%d taco" if int(r["tacos"]) == 1 else "%d tacos") % r["tacos"], r["venta_tacos"])
	if int(r["refrescos"]) > 0:
		_row(v, Idioma.t("%d refresco" if int(r["refrescos"]) == 1 else "%d refrescos") % r["refrescos"], r["venta_refrescos"])
	_row(v, "Propinas", r["propinas"])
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
	var a := Ui.label(Idioma.t(what) if head else "   " + Idioma.t(what), 27 if head else 23, color, head)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Ui.label(Ui.money(amount), 27 if head else 23, color, head))
	v.add_child(h)

## Qué tan cerca queda la siguiente mejora: con lo que hoy cayó, la barra avanza a la vista.
func _add_goal(v: VBoxContainer, career: Career) -> void:
	_bar = null
	var gate := career.missing()
	if not gate.is_empty() and career.gate_buy() == "":      # lo que falta para seguir son estrellas
		var short := int(gate["estrellas"]) - career.total_stars()
		var say := Idioma.t("Para abrir el día %d te falta 1 estrella") % career.day if short == 1 else Idioma.t("Para abrir el día %d te faltan %d estrellas") % [career.day, short]
		_goal_line(v, say, Juice.GOLD, float(gate["estrellas"]), Juice.GOLD)
		_bar.value = career.total_stars()
		_counts = false
		return
	var id := career.next_upgrade()
	if id == "":
		return
	var name_s := Idioma.t(Db.upgrades[id]["nombre"])
	var cost := career.price(id)
	var stars := career.stars_needed(id) - career.total_stars()
	var text := Idioma.t("Te faltan %s para: %s") % [Ui.money(cost - career.money), name_s]
	if not gate.is_empty():
		text = Idioma.t("Para abrir el día %d: %s") % [career.day, name_s] + ("" if career.money >= cost else "  ·  " + Idioma.t("te faltan %s") % Ui.money(ceilf(cost - career.money)))
	elif career.can_buy(id):
		text = Idioma.t("¡Ya te alcanza!  %s") % name_s
	elif stars > 0:
		text = Idioma.t("Te falta 1 estrella para: %s") % name_s if stars == 1 else Idioma.t("Te faltan %d estrellas para: %s") % [stars, name_s]
	_goal_line(v, text, Ui.VERDE if career.can_buy(id) else Ui.PAPEL, cost, Ui.VERDE)
	_counts = true

func _goal_line(v: VBoxContainer, text: String, ink: Color, top: float, fill: Color) -> void:
	v.add_child(_later(_center(Ui.label(text, 28, ink))))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.max_value = top
	_bar.add_theme_stylebox_override("background", Ui.box(Color(1, 1, 1, 0.15), 8, 0, 0))
	_bar.add_theme_stylebox_override("fill", Ui.box(fill, 8, 0, 0))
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
	if _bar != null and _counts:
		_bar.value = float(_r["antes"]) + maxf(0.0, _r["total"]) * clampf((_t - COUNT[1]) / 0.8, 0.0, 1.0)
	_stars.queue_redraw()

func _draw_stars(on: Control) -> void:
	for i in 3:
		var at := Vector2(on.size.x * 0.5 + (i - 1) * 150.0, 66.0 - (12.0 if i == 1 else 0.0))
		var r := 56.0 if i == 1 else 46.0
		Juice.draw_star(on, at, r, false)
		if i < _seen:
			var age: float = _t - STAR_AT[i]
			Juice.draw_star(on, at, r * (1.0 + 1.6 * exp(-age * 9.0) * cos(age * 12.0)), true)
