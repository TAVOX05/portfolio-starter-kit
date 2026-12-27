class_name ShopScreen
extends PanelContainer
## Entre turnos: en qué gastar la ganancia y qué día abrir. Un día ya pasado se puede repetir
## para sacarle sus tres estrellas. Cuatro pestañas: lo que agranda el puesto, el equipo, las
## canciones y a cómo salen los insumos.

signal opened(day: int)
signal back
signal songs_changed

const TABS := [["puesto", "El puesto"], ["equipo", "Equipo"], ["rolas", "Rolas"], ["insumos", "Insumos"]]
const DISC := {"fiesta_en_la_esquina": Color("ff5fa2"), "sabor_del_comal": Color("f0a030"), "fuego_en_el_asfalto": Color("e23b2a"), "noche_en_san_felipe": Color("5a78e0"), "el_sazon_de_la_esquina": Color("6fbf45")}

var career: Career
var day := 1
var tab := "puesto"
var _body: VBoxContainer
var _cards: ScrollContainer
var _days: ScrollContainer
var _at := 0                  ## por dónde iba el carrusel antes de rehacer la pantalla
var _open_button: Button
var _teach: BuyLesson         ## la lección de compra, mientras dura
var _gift := 0                ## lo que puso el compadre para la primera compra

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.93), 0, 96, 18))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_stop_preview)

## La que andabas oyendo sin comprar se queda en la tienda.
func _stop_preview() -> void:
	if not visible and career != null and Sfx.song() not in career.playlist():
		Sfx.next_song()

## Si ya le alcanza y nunca ha comprado, se le enseña cómo. `gift` es lo que le completó el compadre.
func open(p_career: Career, gift := 0) -> void:
	career = p_career
	day = career.day
	_at = 0
	_gift = gift
	visible = true
	if _teach != null:
		_teach.queue_free()
		_teach = null
	if career.first_buy() != "":
		tab = Db.upgrades[career.first_buy()]["tipo"]
		_teach = BuyLesson.new()
	rebuild()

func rebuild() -> void:
	if _body != null:
		_body.queue_free()
	_body = Ui.vbox(12)
	add_child(_body)
	_body.add_child(_top())
	_body.add_child(_goods())
	_body.add_child(_bottom())
	if _teach != null:
		if _teach.get_parent() != null:
			remove_child(_teach)
		add_child(_teach)            # siempre encima de lo recién hecho
		_guide()
	_show_places.call_deferred()

## Primero la compra, luego abrir el día. Con eso ya sabe todo lo que hay que saber de esta pantalla.
func _guide() -> void:
	var head := "Tutorial · lección %d de %d" % [Practice.LESSONS.size(), Practice.LESSONS.size()] if career.is_new() else "Tu primera compra"
	var id := career.first_buy()
	if id != "":
		var paid := "Tu compadre te completa con %s para la primera. " % Ui.money(_gift) if _gift > 0 else ""
		_teach.say(find_child("compra_" + id, true, false), head, Practice.LESSONS[-1][0], "Con lo que ganas compras lo que hace crecer el puesto. %s\nToca el precio." % paid)
	else:
		_teach.say(_open_button, head, "¡Ya es tuya!", "Los refrescos ya salen en tu barra. Gana estrellas: abren el día que sigue y compras más grandes.")

func _show_places() -> void:
	_cards.scroll_horizontal = _at
	_days.scroll_horizontal = 100000 if day == career.day else maxi(0, (day - 2) * 122)

func _top() -> Control:
	var h := Ui.hbox(14)
	h.add_child(Ui.button("Inicio", func() -> void: back.emit(), 26, Ui.PAPEL, Vector2(120, 60)))
	for t: Array in TABS:
		var b := Ui.button(t[1], _show_tab.bind(t[0]), 30, Ui.FOSFO if t[0] == tab else Color(0.30, 0.28, 0.27), Vector2(0, 60))
		b.name = "tab_" + String(t[0])
		if t[0] != tab:
			for k: String in ["font_color", "font_hover_color"]:
				b.add_theme_color_override(k, Ui.PAPEL)
		h.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	h.add_child(_purse(func(c: Control) -> void: Juice.draw_fame(c, Vector2(21, 33), 20, Career.fame_level(career.fame))))
	var known := Ui.label(Career.fame_name(career.fame), 23, Ui.PAPEL, true)      # en dos renglones: el dinero crece
	known.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	known.custom_minimum_size = Vector2(126, 0)
	known.add_theme_constant_override("line_spacing", -7)
	known.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(known)
	h.add_child(_purse(func(c: Control) -> void: Juice.draw_star(c, Vector2(22, 33), 19, true)))
	h.add_child(Ui.label("%d" % career.total_stars(), 34, Ui.PAPEL, true))
	h.add_child(_purse(func(c: Control) -> void: Juice.draw_coin(c, Vector2(24, 34), 21)))
	h.add_child(Ui.label(Ui.money(career.money), 60, Juice.GOLD, true))
	return h

func _show_tab(id: String) -> void:
	tab = id
	_at = 0
	rebuild()

func _purse(paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(42, 62)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint.bind(c))
	return c

## Primero lo que falta, de barato a caro; lo que ya tienes queda al final.
func _goods() -> Control:
	_cards = ScrollContainer.new()
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_cards.scroll_deadzone = 12
	var row := Ui.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.add_child(row)
	match tab:
		"insumos":
			row.add_child(_tacos_table())
			row.add_child(_supplies_table())
		"rolas":
			var ids := Db.songs.keys()
			var mine := career.playlist()
			ids.sort_custom(func(a: String, b: String) -> bool: return float(Db.songs[a]["precio"]) + 1e6 * int(a in mine) < float(Db.songs[b]["precio"]) + 1e6 * int(b in mine))
			for id: String in ids:
				row.add_child(_song_card(id))
		_:
			var ids := Db.upgrades.keys().filter(func(id: String) -> bool: return Db.upgrades[id]["tipo"] == tab)
			ids.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
			for id: String in ids:
				row.add_child(_card(id))
	return _cards

func _rank(id: String) -> float:
	return 1e6 if career.is_maxed(id) else career.price(id)

func _paper(bright: bool, icon: UpgradeIcon, title: String, desc: String) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(266, 470)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER      # en tableta no se estiran
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", Ui.box(Ui.PAPEL if bright else Color("a39d92"), 12, 14, 12))
	var v := Ui.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(icon)
	for spec: Array in [[title, 29, true], [desc, 22, false]]:
		if spec[0] == "":
			continue
		var l := _ink(spec[0], spec[1], Ui.TINTA, spec[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(238, 0)
		l.add_theme_constant_override("line_spacing", -4)
		v.add_child(l)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	return [p, v]

static func _ink(text: String, px: int, color := Ui.TINTA, bold := false) -> Label:
	var l := Ui.label(text, px, color, bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## Botón que deja arrastrar el carrusel desde encima.
func _pay_button(id: String, text: String, can: bool, color: Color, act: Callable) -> Button:
	var b := Ui.button(text, act, 36, color if can else Color("6d6861"), Vector2(0, 62))
	b.name = id
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.disabled = not can
	return b

func _card(id: String) -> Control:
	var u: Dictionary = Db.upgrades[id]
	var mine := career.is_maxed(id)
	var can := career.can_buy(id)
	var made := _paper(can or mine, UpgradeIcon.new(id), u["nombre"], u["desc"][mini(career.level_of(id), Career.max_level(id) - 1)])
	var v: VBoxContainer = made[1]
	if Career.max_level(id) > 1:
		v.add_child(_levels(id))
		v.move_child(v.get_child(-1), 2)
	var gain := ""
	if u.has("carne"):
		gain = "Te deja %s por taco" % Ui.cost(_margin(u["carne"]))
	elif id == "hielera":
		gain = "Te deja %s cada uno" % Ui.money(Db.DRINK_PRICE - Costs.each("refresco") * _discount())
	if gain != "":
		v.add_child(_ink(gain, 22, Color("2f7a2a"), true))
	if mine:
		v.add_child(_ink("Ya es tuyo", 30, Color("2f7a2a"), true))
	elif career.is_locked(id):
		v.add_child(_ink("Primero: %s" % Db.upgrades[u["pide"]]["nombre"], 22, Color("9c2f1c")))
	else:
		if career.total_stars() < career.stars_needed(id):
			v.add_child(_star_price(career.stars_needed(id)))
		v.add_child(_pay_button("compra_" + id, Ui.money(career.price(id)), can, Ui.VERDE, _buy.bind(id)))
	return made[0]

## Un punto por nivel; los llenos ya son tuyos.
func _levels(id: String) -> Control:
	var c := Control.new()
	var n := Career.max_level(id)
	c.custom_minimum_size = Vector2(238, 24)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		for i in n:
			var at := Vector2(c.size.x * 0.5 + (i - (n - 1) * 0.5) * 30.0, 12)
			c.draw_circle(at, 9.0, Ui.TINTA, true, -1.0, true)
			c.draw_circle(at, 6.5, Color("3da035") if i < career.level_of(id) else Ui.PAPEL, true, -1.0, true))
	return c

## Lo grande pide estrellas además de dinero.
func _star_price(n: int) -> Control:
	var h := Ui.hbox(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void: Juice.draw_star(icon, Vector2(15, 16), 13, true))
	h.add_child(icon)
	h.add_child(_ink("Pide %d (llevas %d)" % [n, career.total_stars()], 23, Color("9c2f1c"), true))
	return h

func _discount() -> float:
	return float(career.effects().get("insumos", 1.0))

func _margin(meat: String) -> float:
	return Order.price_of(meat) - Costs.full_taco(meat) * _discount()

## Se puede oír antes de comprarla.
func _song_card(id: String) -> Control:
	var song: Dictionary = Db.songs[id]
	var mine := id in career.playlist()
	var can := career.money >= float(song["precio"])
	var disc := UpgradeIcon.new("cancion")
	disc.tint = DISC.get(id, disc.tint)
	var made := _paper(can or mine, disc, song["nombre"], "Suena en tu puesto." if mine else "Óyela antes de comprarla.")
	var v: VBoxContainer = made[1]
	var hear := Ui.button("Suena ahora" if Sfx.song() == id and Sfx.music_on else "Escuchar", _hear.bind(id), 26, Ui.TINTA, Vector2(0, 54))
	hear.name = "oye_" + id
	hear.mouse_filter = Control.MOUSE_FILTER_PASS
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		hear.add_theme_color_override(k, Ui.PAPEL)
	v.add_child(hear)
	if mine:
		v.add_child(_ink("Ya es tuya", 30, Color("2f7a2a"), true))
	else:
		v.add_child(_pay_button("compra_" + id, Ui.money(song["precio"]), can, Ui.VERDE, _buy_song.bind(id)))
	return made[0]

func _hear(id: String) -> void:
	if not Sfx.music_on:
		Sfx.set_music(true)
	Sfx.music(-9.0, id)
	_at = _cards.scroll_horizontal
	rebuild()

func _buy_song(id: String) -> void:
	if career.buy_song(id):
		songs_changed.emit()
		Sfx.music(-9.0, id)
		_celebrate("¡Tuya!", Db.songs[id]["nombre"])

func _buy(id: String) -> void:
	if career.buy_upgrade(id):
		_celebrate("¡Tuyo!", Db.upgrades[id]["nombre"])

func _celebrate(title: String, what: String) -> void:
	_at = _cards.scroll_horizontal
	Sfx.play("cash", -2.0, 1.0)
	Sfx.play("star", -5.0, 1.0)
	Ajustes.buzz(50)
	rebuild()
	var j := Juice.new()
	get_parent().add_child(j)
	j.shout(title, what, Ui.VERDE, 120, 1.1)
	j.confetti(70)
	get_tree().create_timer(3.5).timeout.connect(j.queue_free)

# --- Insumos --------------------------------------------------------------------

func _table(title: String, note: String, columns: int, wide: float) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(wide, 470)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", Ui.box(Ui.PAPEL, 12, 24, 14))
	var v := Ui.vbox(6)
	p.add_child(v)
	v.add_child(Ui.label(title, 32, Ui.TINTA, true))
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	var l := Ui.label(note, 20, Color(Ui.TINTA, 0.75))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(wide - 60.0, 0)
	v.add_child(l)
	return [p, g]

static func _cell(g: GridContainer, text: String, right := false, color := Ui.TINTA, bold := false) -> void:
	var l := Ui.label(text, 22, color, bold)
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(l)

## Lo que deja cada taco, ya con tortilla, verdura y gas.
func _tacos_table() -> Control:
	var made := _table("Lo que te deja cada taco", "Con cebolla, cilantro, manteca y gas. La copia pone otra tortilla: %s." % Ui.cost(Costs.tortilla(false) * _discount()), 4, 556)
	for h: String in ["", "Vendes", "Te cuesta", "Te deja"]:
		_cell(made[1], h, h != "", Color(Ui.TINTA, 0.6))
	for m: String in ["suadero", "longaniza", "campechano", "pastor", "tripa", "cabeza", "lengua"]:
		var own := m in career.menu(maxi(2, career.day))
		var c := Ui.TINTA if own else Color(Ui.TINTA, 0.55)
		_cell(made[1], String(Db.meats[m]["nombre"]) + ("" if own else " (no tienes)"), false, c, own)
		_cell(made[1], Ui.money(Order.price_of(m)), true, c)
		_cell(made[1], Ui.cost(Costs.full_taco(m) * _discount()), true, c)
		_cell(made[1], Ui.cost(_margin(m)), true, Color("2f7a2a") if own else c, own)
	var cold := "hielera" in career.upgrades
	var c := Ui.TINTA if cold else Color(Ui.TINTA, 0.55)
	_cell(made[1], "Refresco" + ("" if cold else " (no tienes)"), false, c, cold)
	_cell(made[1], Ui.money(Db.DRINK_PRICE), true, c)
	_cell(made[1], Ui.money(Costs.each("refresco") * _discount()), true, c)
	_cell(made[1], Ui.money(Db.DRINK_PRICE - Costs.each("refresco") * _discount()), true, Color("2f7a2a") if cold else c, cold)
	return made[0]

func _supplies_table() -> Control:
	var note := "Precios de referencia en CDMX, diciembre de 2026." + (" Tu marchante te rebaja %d %%." % roundi(100.0 - 100.0 * _discount()) if _discount() < 1.0 else "")
	var made := _table("A cómo compras", note, 4, 832)
	var ids := Db.supplies.keys()
	var half := ceili(ids.size() / 2.0)
	for i in half:
		for j: int in [i, i + half]:
			if j < ids.size():
				var d: Dictionary = Db.supplies[ids[j]]
				_cell(made[1], d["nombre"])
				var price := float(d["precio"])
				_cell(made[1], "%s %s" % ["$%.2f" % price if fmod(price, 1.0) > 0.0 else Ui.money(price), {"kilo": "el kilo", "pieza": "la pieza", "orden": "por orden"}[d["por"]]], true)
	return made[0]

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
	_open_button = Ui.button("Abrir día %d" % day, func() -> void: opened.emit(day), 46, Ui.FOSFO, Vector2(310, 104))
	h.add_child(_open_button)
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
	var fresh: Array = ["campechanos: suadero y longaniza revueltos"] if day == 2 else []
	var goals: Array = level["estrellas"]
	if not fresh.is_empty():
		v.add_child(Ui.label("Nuevo: %s" % " y ".join(fresh), 25, Ui.VERDE))
	elif career.best_of(day) > 0:
		v.add_child(Ui.label("Tu récord: %s" % Ui.money(career.best_of(day)), 25, Ui.VERDE))
	v.add_child(Ui.label("Estrellas por ganancia: %s, %s y %s" % [Ui.money(goals[0]), Ui.money(goals[1]), Ui.money(goals[2])], 25))
	return v
