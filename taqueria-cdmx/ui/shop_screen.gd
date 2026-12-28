class_name ShopScreen
extends PanelContainer
## Entre turnos: en qué gastar la ganancia y qué día abrir. Un día ya pasado se puede repetir
## para sacarle sus tres estrellas. Seis pestañas: el camino con sus etapas (cada una pide un accesorio
## y estrellas para abrirse), lo que agranda el puesto, el equipo, la ropa
## del taquero, las canciones y a cómo salen los insumos.

signal opened(day: int)
signal back
signal songs_changed
signal bought(id: String)     ## una mejora: quien escucha la enseña ya puesta en el puesto
signal dressed                ## cambió la ropa del taquero
signal tour                   ## quiere ver su puesto

const EDGE := 96              ## margen a los lados: lo que se toca no va en la orilla
const TABS := [["camino", "Camino"], ["puesto", "Puesto"], ["equipo", "Equipo"], ["taquero", "Taquero"], ["rolas", "Rolas"], ["insumos", "Insumos"]]
const PIECES := {"mandil": "Mandil", "camisa": "Camisa", "pantalon": "Pantalón", "cabeza": "Sombrero"}
const DISC := {"fiesta_en_la_esquina": Color("ff5fa2"), "sabor_del_comal": Color("f0a030"), "fuego_en_el_asfalto": Color("e23b2a"), "noche_en_san_felipe": Color("5a78e0"), "el_sazon_de_la_esquina": Color("6fbf45"),
	"sabor_y_herencia": Color("b56be0"), "odore_tomodachi": Color("3fd0c9")}

var career: Career
var day := 1
var tab := "puesto"
var _body: VBoxContainer
var _cards: Carousel
var _days: ScrollContainer
var _at := 0                  ## por dónde iba el carrusel antes de rehacer la pantalla
var _open_button: Button
var _focus := ""              ## la tarjeta a la que hay que llevar el carrusel
var _teach: BuyLesson         ## la lección de compra, mientras dura
var piece := "mandil"         ## qué se está escogiendo en la pestaña del taquero
var _trying := {}             ## pieza -> prenda que se está probando sin comprar
var _mirror: DressingRoom
var _gift := 0                ## lo que puso el compadre para la primera compra
var _liked := ""              ## la canción de la que ya se oyó toda la muestra

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Color(0.050, 0.047, 0.052), 0, EDGE, 18))      # tapa todo: el puesto de atrás ni se dibuja (Ahorro)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hidden.connect(Sfx.stop_taste)       # la muestra se queda en la tienda
	hidden.connect(_let_go)
	Sfx.taste_over.connect(_tasted)

## Si ya le alcanza y nunca ha comprado, se le enseña cómo. `gift` es lo que le completó el compadre.
func open(p_career: Career, gift := 0) -> void:
	career = p_career
	day = career.day
	_at = 0
	_gift = gift
	_trying.clear()
	visible = true
	_focus = ""
	if not career.missing().is_empty():       # hay candado: lo primero es ver qué falta
		_seek()
	if _teach != null:
		_teach.queue_free()
		_teach = null
	if career.first_buy() != "":
		tab = Db.upgrades[career.first_buy()]["tipo"]
		_teach = BuyLesson.new()
	rebuild()

## Regresa de ver lo que compró, a donde andaba.
func resume() -> void:
	visible = true
	rebuild()

func rebuild() -> void:
	if _mirror != null and _mirror.get_parent() != null:
		_mirror.get_parent().remove_child(_mirror)      # el probador no se vuelve a armar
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
	var head := Idioma.t("Tutorial · lección %d de %d") % [Practice.LESSONS.size(), Practice.LESSONS.size()] if career.is_new() else "Tu primera compra"
	var id := career.first_buy()
	if id != "":
		var paid := Idioma.t("Tu compadre te completa con %s para la primera. ") % Ui.money(_gift) if _gift > 0 else ""
		_teach.say(find_child("compra_" + id, true, false), head, Practice.LESSONS[-1][0], Idioma.t("Con lo que ganas compras lo que hace crecer el puesto. %s\nToca el precio.") % paid)
	else:
		_teach.say(_open_button, head, "¡Ya es tuya!", "Los refrescos ya salen en tu barra. Gana estrellas: abren el día que sigue y compras más grandes.")

func _show_places() -> void:
	var card := _body.find_child(_focus, true, false) as Control if _focus != "" else null
	if card != null:
		_at = maxi(0, int(card.position.x) - 40)
	_focus = ""
	_cards.at = _at
	_days.scroll_horizontal = 100000 if day == career.day else maxi(0, (day - 2) * 122)

func _top() -> Control:
	var h := Ui.hbox(14)
	h.add_child(Ui.button("Inicio", func() -> void: back.emit(), 26, Ui.PAPEL, Vector2(120, 60)))
	var names := " ".join(TABS.map(func(t: Array) -> String: return Idioma.t(t[1])))
	var px := Ui.fit(Ui.title_font, names, 30, 485.0)
	for t: Array in TABS:
		var b := Ui.button(t[1], _show_tab.bind(t[0]), px, Ui.FOSFO if t[0] == tab else Color(0.30, 0.28, 0.27), Vector2(0, 60))
		b.name = "tab_" + String(t[0])
		if t[0] != tab:
			for k: String in ["font_color", "font_hover_color"]:
				b.add_theme_color_override(k, Ui.PAPEL)
		h.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	h.add_child(_purse(func(c: Control) -> void: Juice.draw_fame(c, Vector2(21, 33), 20, Career.fame_level(career.fame))))
	var rank := Idioma.t(Career.fame_name(career.fame))
	var known := Ui.label(rank, Ui.fit_words(Ui.title_font, rank, 23, 124.0), Ui.PAPEL, true)      # en dos renglones: el dinero crece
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

## Con la tienda cerrada el probador y las fotos no ocupan memoria: se vuelven a cargar al abrirla.
func _let_go() -> void:
	if _mirror != null:
		_mirror.queue_free()
		_mirror = null
	UpgradeIcon._photos.clear()

func _exit_tree() -> void:
	if _mirror != null and _mirror.get_parent() == null:
		_mirror.queue_free()

func _show_tab(id: String) -> void:
	Sfx.stop_taste()
	_liked = ""
	tab = id
	_at = _worn_at() if id == "taquero" else 0
	if id == "camino":
		_focus = "etapa_%d" % _stage_now()
	_trying.clear()
	rebuild()

# --- El camino ------------------------------------------------------------------

## La etapa en la que va, o la que está cerrada enfrente de él.
func _stage_now() -> int:
	return Db.stage_of(career.day)

## Lleva a lo que falta: a la tarjeta si ya le alcanza, y si no, al camino.
func _seek() -> void:
	var id := career.gate_buy()
	if id != "" and career.can_buy(id):
		tab = Db.upgrades[id]["tipo"]
		_focus = "tarjeta_" + id
	else:
		tab = "camino"
		_focus = "etapa_%d" % _stage_now()

## Qué día abre esta compra, si es de las que pide la etapa que sigue; 0 si no.
func _opens(id: String) -> int:
	var s := career.next_stage()
	return int(s["dia"]) if not s.is_empty() and id in career.missing(int(s["dia"])).get("compras", []) else 0

func _ribbon(icon: Control, text: String) -> void:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var px := Ui.fit(Ui.title_font, text, 24, 200.0)
	var w := Ui.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	c.draw.connect(func() -> void:
		c.draw_style_box(Ui.box(Ui.ROSA, 8, 0, 0), Rect2((c.size.x - w) * 0.5 - 14, -4, w + 28, 34))
		c.draw_string(Ui.title_font, Vector2((c.size.x - w) * 0.5, 13 + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Ui.TINTA))
	icon.add_child(c)

## Una etapa: qué días son, qué reto trae, qué pide para abrirse y cómo te fue.
func _stage_card(i: int) -> Control:
	var s: Dictionary = Db.stages[i]
	var from := int(s["dia"])
	var to := int(Db.stages[i + 1]["dia"]) - 1 if i + 1 < Db.stages.size() else from
	var here := i == _stage_now()
	var shut := from >= career.day and not career.missing(from).is_empty()
	var asks := Career.needs(s)
	var all := s["pide"] is String
	var icon := UpgradeIcon.new("taqueria_nocturna" if all else ("cartulina" if asks.is_empty() else String(asks.keys()[0])), 1.0)
	var made := _paper(here or from < career.day, icon, s["nombre"], s["reto"])
	var v: VBoxContainer = made[1]
	(made[0] as Control).name = "etapa_%d" % i
	var when := _ink(Idioma.t("Días %d al %d") % [from, to] if to > from else Idioma.t("Día %d: el final") % from, 24, Color("b0246b"), true)
	v.add_child(when)
	v.move_child(when, 1)
	if from <= career.day and not shut:
		var got: int = range(from, to + 1).reduce(func(a: int, d: int) -> int: return a + career.stars_of(d), 0)
		v.add_child(_star_line("%d / %d" % [got, 3 * (to - from + 1)], Ui.TINTA))
		v.add_child(_ink("Vas aquí" if here else "Ya la pasaste", 30, Color("2f7a2a"), true))
		return made[0]
	if all:
		var left := Career.all_buys() - career.upgrades.size()
		v.add_child(_check(Idioma.t("El puesto completo") + ("" if left <= 0 else " (%d / %d)" % [career.upgrades.size(), Career.all_buys()]), left <= 0))
	else:
		for id: String in asks:
			var level := int(asks[id])
			v.add_child(_check(Idioma.t(Db.upgrades[id]["nombre"]) + ("" if Career.max_level(id) == 1 else Idioma.t(" nivel %d") % level), career.level_of(id) >= level))
	var short := career.total_stars() < int(s["estrellas"])
	v.add_child(_star_line(Idioma.t("Pide %d (llevas %d)") % [int(s["estrellas"]), career.total_stars()], Color("9c2f1c") if short else Color("2f7a2a")))
	return made[0]

func _star_line(text: String, color: Color) -> Control:
	var h := Ui.hbox(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void: Juice.draw_star(icon, Vector2(15, 16), 13, true))
	h.add_child(icon)
	h.add_child(_ink(text, 23, color, true))
	return h

## Un renglón de lo que pide: palomeado si ya lo tienes, con su cuadrito vacío si no.
func _check(text: String, done: bool) -> Control:
	var h := Ui.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Control.new()
	box.custom_minimum_size = Vector2(22, 24)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void:
		box.draw_rect(Rect2(1, 3, 19, 19), Ui.TINTA, false, 2.5)
		if done:
			box.draw_polyline(PackedVector2Array([Vector2(3, 11), Vector2(10, 18), Vector2(23, 0)]), Color("2f7a2a"), 5.0, true))
	h.add_child(box)
	var l := _ink(text, 21, Color("2f7a2a") if done else Color("9c2f1c"))
	if Ui.fit(Ui.text_font, text, 21, 208.0) < 21:      # en dos renglones antes que en letra chiquita
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(196, 0)
		l.add_theme_constant_override("line_spacing", -5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(l)
	return h

func _purse(paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(42, 62)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint.bind(c))
	return c

## Primero lo que falta, de barato a caro; lo que ya tienes queda al final.
func _goods() -> Control:
	if tab == "taquero":
		return _wardrobe()
	_cards = Carousel.new(EDGE)
	var row := _cards.row
	match tab:
		"camino":
			for i in Db.stages.size():
				row.add_child(_stage_card(i))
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

# --- La ropa del taquero ----------------------------------------------------------

## El taquero en el probador, las cuatro piezas y las prendas de la que escogiste.
func _wardrobe() -> Control:
	var h := Ui.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _mirror == null:
		_mirror = DressingRoom.new()
	h.add_child(_mirror)
	_dress_mirror()
	var side := Ui.vbox(10)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for p: String in PIECES:
		var b := Ui.button("", _show_piece.bind(p), 26, Ui.FOSFO if p == piece else Color(0.30, 0.28, 0.27), Vector2(150, 110))
		b.name = "pieza_" + p
		b.draw.connect(_draw_piece.bind(b, p))
		side.add_child(b)
	h.add_child(side)
	_cards = Carousel.new(EDGE, false)
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids := Db.outfits.keys().filter(func(id: String) -> bool: return Db.outfits[id]["pieza"] == piece)
	for id: String in ids:
		_cards.row.add_child(_garment(id))
	h.add_child(_cards)
	return h

## La fila arranca en lo que trae puesto: a la derecha queda lo que sigue.
func _worn_at() -> int:
	var ids := Db.outfits.keys().filter(func(id: String) -> bool: return Db.outfits[id]["pieza"] == piece)
	return int(ids.find(career.wearing(piece)) * (Carousel.CARD.x + Carousel.GAP))

func _dress_mirror() -> void:
	var look := career.look()
	look.merge(_trying, true)
	_mirror.show_look(look, piece if not _trying.is_empty() else "")

func _show_piece(p: String) -> void:
	piece = p
	_at = _worn_at()
	_trying.clear()
	rebuild()

## Botón de pieza: lo que trae puesto y cómo se llama.
func _draw_piece(b: Button, p: String) -> void:
	var tex := UpgradeIcon.garment(career.wearing(p))
	b.draw_texture_rect(tex, Rect2(26, 2, 98, 77), false)
	var word := Idioma.t(PIECES[p])
	var px := Ui.fit(Ui.title_font, word, 25, b.size.x - 16.0)
	var w := Ui.title_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	b.draw_string(Ui.title_font, Vector2((b.size.x - w) * 0.5, 100), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Ui.TINTA if p == piece else Ui.PAPEL)

func _garment(id: String) -> Control:
	var g: Dictionary = Db.outfits[id]
	var mine := career.owns(id)
	var on := career.wearing(piece) == id
	var can := career.can_buy_outfit(id)
	var made := _paper(mine or can, UpgradeIcon.new("ropa/" + id), g["nombre"], g["desc"])
	var v: VBoxContainer = made[1]
	if not mine and career.total_stars() < int(g["estrellas"]):
		v.add_child(_star_price(int(g["estrellas"])))
	if on and _trying.is_empty():
		v.add_child(_ink("Lo trae puesto", 30, Color("2f7a2a"), true))
	elif mine:
		v.add_child(_pay_button("pone_" + id, "Ponérselo", true, Ui.FOSFO, _put_on.bind(id)))
	else:
		var here: bool = _trying.get(piece, "") == id
		var see := Ui.button("Se lo prueba" if here else "Probar", _try_on.bind(id), 26, Ui.TINTA, Vector2(0, 54))
		see.name = "prueba_" + id
		see.mouse_filter = Control.MOUSE_FILTER_PASS
		for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			see.add_theme_color_override(k, Ui.FOSFO if here else Ui.PAPEL)
		v.add_child(see)
		v.add_child(_pay_button("compra_" + id, Ui.money(g["precio"]), can, Ui.VERDE, _buy_garment.bind(id)))
	return made[0]

func _try_on(id: String) -> void:
	_trying = {piece: id}
	_at = _cards.at
	Sfx.play("whoosh", -12.0)
	rebuild()

func _put_on(id: String) -> void:
	career.wear(id)
	_trying.clear()
	_at = _cards.at
	Sfx.play("whoosh", -8.0)
	dressed.emit()
	rebuild()

func _buy_garment(id: String) -> void:
	if career.buy_outfit(id):
		_trying.clear()
		dressed.emit()
		_celebrate("¡Qué elegancia!" if int(Db.outfits[id]["estrellas"]) >= 12 else "¡Tuyo!", Idioma.t("%s  ·  +1 %% de propina") % Idioma.t(Db.outfits[id]["nombre"]))

func _rank(id: String) -> float:
	return 1e6 if career.is_maxed(id) else career.price(id)

func _paper(bright: bool, icon: UpgradeIcon, title: String, desc: String) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = Carousel.CARD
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
	(made[0] as Control).name = "tarjeta_" + id
	var opens := _opens(id)
	if opens > 0:
		_ribbon(v.get_child(0), Idioma.t("Abre el día %d") % opens)
	if Career.max_level(id) > 1:
		v.add_child(_levels(id))
		v.move_child(v.get_child(-1), 2)
	var gain := ""
	if u.has("carne"):
		gain = Idioma.t("Te deja %s por taco") % Ui.cost(_margin(u["carne"]))
	elif id == "hielera":
		gain = Idioma.t("Te deja %s cada uno") % Ui.money(Db.DRINK_PRICE - Costs.each("refresco") * _discount())
	if gain != "":
		v.add_child(_ink(gain, 22, Color("2f7a2a"), true))
	if mine:
		v.add_child(_ink("Ya es tuyo", 30, Color("2f7a2a"), true))
	elif career.is_locked(id):
		v.add_child(_ink(Idioma.t("Primero: %s") % Idioma.t(Db.upgrades[u["pide"]]["nombre"]), 22, Color("9c2f1c")))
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
	return _star_line(Idioma.t("Pide %d (llevas %d)") % [n, career.total_stars()], Color("9c2f1c"))

func _discount() -> float:
	return float(career.effects().get("insumos", 1.0))

func _margin(meat: String) -> float:
	return Order.price_of(meat) - Costs.full_taco(meat) * _discount()

## De la que no es tuya solo se oye una muestra; la tuya se pone completa.
func _song_card(id: String) -> Control:
	var song: Dictionary = Db.songs[id]
	var mine := id in career.playlist()
	var can := career.money >= float(song["precio"])
	var disc := UpgradeIcon.new("cancion")
	disc.tint = DISC.get(id, disc.tint)
	var made := _paper(can or mine, disc, song["nombre"], "Suena en tu puesto." if mine else _pitch(id))
	var v: VBoxContainer = made[1]
	v.get_child(2).name = "frase_" + id
	var hear := Ui.button(("Suena ahora" if Sfx.song() == id and Sfx.music_on else "Escuchar") if mine else _hear_word(id), _hear.bind(id) if mine else _taste.bind(id), 26, Ui.TINTA, Vector2(0, 54))
	if not mine:
		hear.draw.connect(_draw_taste.bind(hear, id))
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
	_at = _cards.at
	rebuild()

## Tocarla otra vez la calla.
func _taste(id: String) -> void:
	_liked = ""
	if Sfx.tasting() == id:
		Sfx.stop_taste()
	else:
		Sfx.taste(id)
	_say_song(id)

func _hear_word(id: String) -> String:
	return "Sonando…" if Sfx.tasting() == id else "Oír muestra"

## Con la muestra recién oída es cuando se antoja: ahí se dice cómo hacerla tuya.
func _pitch(id: String) -> String:
	if id != _liked:
		return "Dale una probadita. Si la compras, suena completa."
	var left := float(Db.songs[id]["precio"]) - career.money
	return "¿Te gustó? Cómprala y suena completa en tu puesto." if left <= 0.0 else Idioma.t("¿Te gustó? Te faltan %s para que sea tuya.") % Ui.money(ceilf(left))

## Cambia nada más esa tarjeta: rehacer la pantalla le quitaría el dedo a quien la está recorriendo.
func _say_song(id: String) -> void:
	var hear := _body.find_child("oye_" + id, true, false) as Button
	if hear != null:
		hear.text = Idioma.t(_hear_word(id))
		(_body.find_child("frase_" + id, true, false) as Label).text = Idioma.t(_pitch(id))
		hear.queue_redraw()

func _tasted(id: String, done: bool) -> void:
	if not visible or tab != "rolas" or id in career.playlist():
		return
	_liked = id if done else ""
	_say_song(id)
	var pay := _body.find_child("compra_" + id, true, false) as Button
	if done and pay != null and not pay.disabled:
		pay.pivot_offset = pay.size * 0.5
		var tw := pay.create_tween().set_loops(3).set_trans(Tween.TRANS_SINE)
		tw.tween_property(pay, "scale", Vector2.ONE * 1.10, 0.22)
		tw.tween_property(pay, "scale", Vector2.ONE, 0.26)

## Una rayita que se va llenando: se ve que es un pedacito y cuánto falta.
func _draw_taste(b: Button, id: String) -> void:
	if Sfx.tasting() != id:
		return
	var r := Rect2(14, b.size.y - 11.0, b.size.x - 28.0, 5)
	b.draw_rect(r, Color(1, 1, 1, 0.22))
	b.draw_rect(Rect2(r.position, Vector2(r.size.x * Sfx.taste_share(), r.size.y)), Ui.FOSFO)

func _process(_dt: float) -> void:
	if visible and Sfx.tasting() != "":
		var b := _body.find_child("oye_" + Sfx.tasting(), true, false) as Button
		if b != null:
			b.queue_redraw()

func _buy_song(id: String) -> void:
	if career.buy_song(id):
		songs_changed.emit()
		Sfx.music(-9.0, id)
		_celebrate("¡Tuya!", Db.songs[id]["nombre"])

func _buy(id: String) -> void:
	if career.buy_upgrade(id):
		if bought.get_connections().is_empty():
			_celebrate("¡Tuyo!", Db.upgrades[id]["nombre"])
		else:                        # se cierra tantito la tienda para verlo ya en su lugar
			_at = _cards.at
			bought.emit(id)

func _celebrate(title: String, what: String) -> void:
	_at = _cards.at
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
	var made := _table("Lo que te deja cada taco", Idioma.t("Con cebolla, cilantro, manteca y gas. La copia pone otra tortilla: %s.") % Ui.cost(Costs.tortilla(false) * _discount()), 4, 556)
	for h: String in ["", "Vendes", "Te cuesta", "Te deja"]:
		_cell(made[1], h, h != "", Color(Ui.TINTA, 0.6))
	for m: String in ["suadero", "longaniza", "campechano", "pastor", "tripa", "cabeza", "lengua"]:
		var own := m in career.menu(maxi(2, career.day))
		var c := Ui.TINTA if own else Color(Ui.TINTA, 0.55)
		_cell(made[1], Idioma.t(Db.meats[m]["nombre"]) + ("" if own else Idioma.t(" (no tienes)")), false, c, own)
		_cell(made[1], Ui.money(Order.price_of(m)), true, c)
		_cell(made[1], Ui.cost(Costs.full_taco(m) * _discount()), true, c)
		_cell(made[1], Ui.cost(_margin(m)), true, Color("2f7a2a") if own else c, own)
	var cold := "hielera" in career.upgrades
	var c := Ui.TINTA if cold else Color(Ui.TINTA, 0.55)
	_cell(made[1], Idioma.t("Refresco") + ("" if cold else Idioma.t(" (no tienes)")), false, c, cold)
	_cell(made[1], Ui.money(Db.DRINK_PRICE), true, c)
	_cell(made[1], Ui.money(Costs.each("refresco") * _discount()), true, c)
	_cell(made[1], Ui.money(Db.DRINK_PRICE - Costs.each("refresco") * _discount()), true, Color("2f7a2a") if cold else c, cold)
	return made[0]

func _supplies_table() -> Control:
	var note := Idioma.t("Precios de referencia en CDMX, diciembre de 2026.") + (Idioma.t(" Tu marchante te rebaja %d %%.") % roundi(100.0 - 100.0 * _discount()) if _discount() < 1.0 else "")
	var made := _table("A cómo compras", note, 4, 832)
	var ids := Db.supplies.keys()
	var half := ceili(ids.size() / 2.0)
	for i in half:
		for j: int in [i, i + half]:
			if j < ids.size():
				var d: Dictionary = Db.supplies[ids[j]]
				_cell(made[1], d["nombre"])
				var price := float(d["precio"])
				_cell(made[1], Idioma.t({"kilo": "%s el kilo", "pieza": "%s la pieza", "orden": "%s por orden"}[d["por"]]) % ("$%.2f" % price if fmod(price, 1.0) > 0.0 else Ui.money(price)), true)
	return made[0]

func _bottom() -> Control:
	var h := Ui.hbox(18)
	_days = ScrollContainer.new()
	_days.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_days.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_days.custom_minimum_size = Vector2(404 if career.day > 3 else 360, 104)      # con más de tres se asoma otro
	_days.scroll_deadzone = 12
	var row := Ui.hbox(10)
	_days.add_child(row)
	for d in range(1, career.day + 1):
		row.add_child(_day_button(d))
	h.add_child(_days)
	var shut := day == career.day and not career.missing().is_empty()
	h.add_child(_what_lacks() if shut else _about())
	var look := Idioma.t("Ver mi\npuesto")
	var see := Ui.button(look, func() -> void: _at = _cards.at; tour.emit(), Ui.fit_words(Ui.title_font, look, 28, 140.0, "\n"), Ui.PAPEL, Vector2(132, 104))
	see.name = "ver_puesto"
	h.add_child(see)
	var go := Idioma.t("Abrir día %d") % day
	var act := func() -> void: opened.emit(day)
	if shut:
		var again := _day_to_repeat()
		var buy := career.gate_buy()
		if buy != "" and career.can_buy(buy):
			go = Idioma.t("Comprar") + " " + Ui.money(career.price(buy))
			act = func() -> void: tab = Db.upgrades[buy]["tipo"]; _focus = "tarjeta_" + buy; _buy(buy)
		else:
			go = Idioma.t("Repetir día %d") % again
			act = func() -> void: opened.emit(again)
	_open_button = Ui.button(go, act, Ui.fit(Ui.title_font, go, 46, 278.0), Ui.NARANJA if shut else Ui.FOSFO, Vector2(310, 104))
	h.add_child(_open_button)
	return h

## Sin estrellas suficientes: el primero que no tiene las tres, que ahora con mejor equipo ya se deja.
## Si lo que falta es dinero: el más reciente, que es el que más deja.
func _day_to_repeat() -> int:
	if int(career.missing().get("estrellas", 0)) > 0:
		for d in range(1, career.day):
			if career.stars_of(d) < 3:
				return d
	return maxi(1, career.day - 1)

## El día que sigue está cerrado: qué hace falta para abrirlo.
func _what_lacks() -> Control:
	var m := career.missing()
	var v := Ui.vbox(-2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.name = "falta"
	v.add_child(Ui.label(Idioma.t("El día %d pide:") % career.day, 34, Ui.NARANJA, true))
	var buys: Array = m["compras"]
	if not buys.is_empty():
		var id := career.gate_buy()
		if id == "":
			id = buys[0]
		var text := Idioma.t(Db.upgrades[id]["nombre"]) + (Idioma.t(" y %d compras más") % (buys.size() - 1) if buys.size() > 1 else "")
		if career.money < career.price(id):
			text += "  ·  " + Idioma.t("te faltan %s") % Ui.money(ceilf(career.price(id) - career.money))
		v.add_child(Ui.label(text, Ui.fit(Ui.text_font, text, 25, 450.0), Ui.PAPEL))
	if int(m["estrellas"]) > 0:
		var say := Idioma.t("%d estrellas: llevas %d. Repite un día para juntar.") % [int(m["estrellas"]), career.total_stars()]
		v.add_child(Ui.label(say, Ui.fit(Ui.text_font, say, 25, 450.0), Juice.GOLD))
	return v

func _day_button(d: int) -> Button:
	var b := Ui.button("%d\n" % d, func() -> void: day = d; _at = _cards.at; rebuild(), 38, Ui.NARANJA if d == day else Color(0.30, 0.28, 0.27), Vector2(112, 104))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if d != day:
		for k: String in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(k, Ui.PAPEL)
	if d == career.day and not career.missing().is_empty():
		b.text = ""
		b.draw.connect(func() -> void:       # el candado
			var ink := Ui.TINTA if d == day else Ui.PAPEL
			b.draw_arc(Vector2(56, 42), 15, PI, TAU, 16, ink, 7.0, true)
			b.draw_style_box(Ui.box(ink, 6, 0, 0), Rect2(34, 42, 44, 36))
			b.draw_circle(Vector2(56, 60), 6.0, Ui.NARANJA if d == day else Color(0.30, 0.28, 0.27)))
		return b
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
	var fresh := day == 2
	var goals: Array = level["estrellas"]
	if fresh:
		v.add_child(Ui.label("Nuevo: campechanos, suadero y longaniza revueltos", 25, Ui.VERDE))
	elif Db.rushes(level) > 1:
		var kind := Db.kind_name(level)
		v.add_child(Ui.label(Idioma.t("La banda cae %d veces") % Db.rushes(level) if kind == "" else Idioma.t("%s: la banda cae %d veces") % [Idioma.t(kind), Db.rushes(level)], 25, Ui.ROSA))
	elif career.best_of(day) > 0:
		v.add_child(Ui.label(Idioma.t("Tu récord: %s") % Ui.money(career.best_of(day)), 25, Ui.VERDE))
	v.add_child(Ui.label(Idioma.t("Estrellas por ganancia: %s, %s y %s") % [Ui.money(goals[0]), Ui.money(goals[1]), Ui.money(goals[2])], 25))
	return v
