class_name ShopScreen
extends PanelContainer
## Entre turnos: en qué gastar lo ganado y qué día abrir. Un día ya pasado se puede repetir
## para sacarle sus tres estrellas.

signal opened(day: int)
signal back

var career: Career
var day := 1
var _body: VBoxContainer
var _cards: ScrollContainer
var _days: ScrollContainer
var _at := 0                  ## por dónde iba el carrusel antes de rehacer la pantalla

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.93), 0, 96, 18))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func open(p_career: Career) -> void:
	career = p_career
	day = career.day
	_at = 0
	visible = true
	rebuild()

func rebuild() -> void:
	if _body != null:
		_body.queue_free()
	_body = Ui.vbox(12)
	add_child(_body)
	_body.add_child(_top())
	_body.add_child(_upgrades())
	_body.add_child(_bottom())
	_show_places.call_deferred()

func _show_places() -> void:
	_cards.scroll_horizontal = _at
	_days.scroll_horizontal = 100000 if day == career.day else maxi(0, (day - 2) * 122)

func _top() -> Control:
	var h := Ui.hbox(22)
	h.add_child(Ui.button("Inicio", func() -> void: back.emit(), 26, Ui.PAPEL, Vector2(120, 60)))
	h.add_child(Ui.label("Mejora tu puesto", 56, Ui.FOSFO, true))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	h.add_child(_purse(func(c: Control) -> void: Juice.draw_star(c, Vector2(22, 33), 19, true)))
	h.add_child(Ui.label("%d de %d" % [career.total_stars(), career.day * 3], 34, Ui.PAPEL, true))
	h.add_child(_purse(func(c: Control) -> void: Juice.draw_coin(c, Vector2(24, 34), 21)))
	h.add_child(Ui.label(Ui.money(career.money), 60, Juice.GOLD, true))
	return h

func _purse(paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(42, 62)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint.bind(c))
	return c

## Primero lo que falta, de barato a caro; lo que ya tienes queda al final.
func _upgrades() -> Control:
	_cards = ScrollContainer.new()
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_cards.scroll_deadzone = 12
	var row := Ui.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.add_child(row)
	var ids := Db.upgrades.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	for id: String in ids:
		row.add_child(_card(id))
	return _cards

func _rank(id: String) -> float:
	return float(Db.upgrades[id]["precio"]) + (1000000.0 if id in career.upgrades else 0.0)

func _card(id: String) -> Control:
	var u: Dictionary = Db.upgrades[id]
	var mine := id in career.upgrades
	var can := career.money >= float(u["precio"])
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(266, 470)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER      # en tableta no se estiran
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", Ui.box(Ui.PAPEL if can or mine else Color("a39d92"), 12, 14, 12))
	var v := Ui.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(UpgradeIcon.new(id))
	for spec: Array in [[u["nombre"], 29, true], [u["desc"], 22, false]]:
		var l := Ui.label(spec[0], spec[1], Ui.TINTA, spec[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(238, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("line_spacing", -4)
		v.add_child(l)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	if mine:
		var l := Ui.label("Ya es tuya", 30, Color("2f7a2a"), true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	else:
		var b := Ui.button(Ui.money(u["precio"]), _buy.bind(id), 36, Ui.VERDE if can else Color("6d6861"), Vector2(0, 62))
		b.mouse_filter = Control.MOUSE_FILTER_PASS     # deja arrastrar el carrusel desde el botón
		b.disabled = not can
		v.add_child(b)
	return p

func _buy(id: String) -> void:
	if not career.buy_upgrade(id):
		return
	_at = _cards.scroll_horizontal
	Sfx.play("cash", -2.0, 1.0)
	Sfx.play("star", -5.0, 1.0)
	Input.vibrate_handheld(50)
	rebuild()
	var j := Juice.new()
	get_parent().add_child(j)
	j.shout("¡Tuya!", Db.upgrades[id]["nombre"], Ui.VERDE, 120, 1.1)
	j.confetti(70)
	get_tree().create_timer(3.5).timeout.connect(j.queue_free)

func _bottom() -> Control:
	var h := Ui.hbox(18)
	_days = ScrollContainer.new()
	_days.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_days.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_days.custom_minimum_size = Vector2(360, 104)
	_days.scroll_deadzone = 12
	var row := Ui.hbox(10)
	_days.add_child(row)
	for d in range(1, career.day + 1):
		row.add_child(_day_button(d))
	h.add_child(_days)
	h.add_child(_about())
	h.add_child(Ui.button("Abrir día %d" % day, func() -> void: opened.emit(day), 46, Ui.FOSFO, Vector2(310, 104)))
	return h

func _day_button(d: int) -> Button:
	var b := Ui.button("%d\n" % d, func() -> void: day = d; _at = _cards.scroll_horizontal; rebuild(), 38, Ui.NARANJA if d == day else Color(0.30, 0.28, 0.27), Vector2(112, 104))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if d != day:
		for k: String in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(k, Ui.PAPEL)
	b.draw.connect(func() -> void:
		for i in 3:
			Juice.draw_star(b, Vector2(28 + i * 28, 78), 11, career.stars_of(d) > i))
	return b

## Qué toca ese día: título, lo nuevo y cuánto pide cada estrella.
func _about() -> Control:
	var level := Db.level(day)
	var v := Ui.vbox(-2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Ui.label(level["titulo"], 38, Ui.FOSFO, true))
	var before: Array = Db.level(day - 1)["carnes"] if day > 1 else level["carnes"]
	var fresh: Array = (level["carnes"] as Array).filter(func(m: String) -> bool: return m not in before)
	if day == Db.DRINKS_FROM_DAY:
		fresh.append("refrescos")
	var goals: Array = level["estrellas"]
	if not fresh.is_empty():
		v.add_child(Ui.label("Nuevo: %s" % " y ".join(fresh), 25, Ui.VERDE))
	elif career.best_of(day) > 0:
		v.add_child(Ui.label("Tu récord: %s" % Ui.money(career.best_of(day)), 25, Ui.VERDE))
	v.add_child(Ui.label("Estrellas: %s, %s y %s" % [Ui.money(goals[0]), Ui.money(goals[1]), Ui.money(goals[2])], 25))
	return v
