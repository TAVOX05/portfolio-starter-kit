class_name Practice
extends Shift
## Tutorial: tres clientes con toda la paciencia del mundo y sin reloj, pero ya pagan. Los dos
## primeros llenan el medidor y el tercero llega a media Fiesta. Al final, con lo ganado, la primera compra. La carne no se quema y lo que no va con el pedido se corrige solo.

const ORDERS := [
	{"meat": "suadero", "tortilla": "sencilla", "toppings": ["cebolla", "cilantro"], "extras": [], "qty": 1},
	{"meat": "longaniza", "tortilla": "con_copia", "toppings": ["cebolla"], "extras": ["limon", "salsa_verde"], "qty": 2},
	{"meat": "suadero", "tortilla": "sencilla", "toppings": ["cebolla", "cilantro"], "extras": [], "qty": 3},
]

## Cómo se llama cada lección y qué se aprende.
const LESSONS := [["Tu primer taco", "Uno de suadero con todo"], ["Copia, limones y salsa", "Dos de longaniza"], ["¡La Fiesta!", "Te dejan más propina: córrele"], ["Haz crecer tu puesto", "Tu primera compra"]]      ## la última es en la tienda (ui/buy_lesson.gd)

signal lesson(n: int)

var tasks: Array = []                ## [clave, texto, hecho] de la lección que corre
var _next := 0
var _pause_left := 1.0

func _init(p_career: Career) -> void:
	var lv: Dictionary = Db.level(1).duplicate(true)
	lv["seg"] = 100000
	lv["carnes"] = ["suadero", "longaniza"]
	lv["refrescos"] = false
	super(p_career, lv, 7)
	kitchen.strict = true
	arrivals_open = false

func is_finished() -> bool:
	return _next >= ORDERS.size() and customers.is_empty()

func tick(dt: float) -> void:
	if is_party():                       # dura lo que haga falta para probarla
		party_left = maxf(party_left, 2.0 if _next >= ORDERS.size() and customers.is_empty() else 6.0)
	super(dt)
	for c in customers:
		c.patience = c.patience_max
		c.eat_left = minf(c.eat_left, 2.0)
	for p in kitchen.pieces:
		p.cook = minf(p.cook, Punto.hold(p.window()))
	for t in kitchen.comal:
		t.t = minf(t.t, Punto.hold(kitchen.tortilla_window()))
	for p in kitchen.piles:
		p.age = minf(p.age, 20.0)
	for pl in kitchen.plates:
		for t in pl.tacos:
			t.age = minf(t.age, 20.0)
	if customers.is_empty():
		_pause_left -= dt
		if _pause_left <= 0.0 and _next < ORDERS.size():
			_bring_next()
	else:
		_check_tasks(customers[0])
		if customers[0].phase == Customer.Phase.WAITING:
			_correct(customers[0].order.items[0])

func lesson_n() -> int:
	return _next

## Va palomeando lo que ya hizo. Lo palomeado no se despalomea.
func _check_tasks(c: Customer) -> void:
	var it: Order.Item = c.order.items[0]
	var done := c.phase != Customer.Phase.WAITING
	var k := kitchen
	var tacos := []
	for pl in k.plates:
		tacos += pl.tacos
	var filled := tacos.filter(func(t: Taco) -> bool: return t.is_filled())
	var on_block := k.piles.filter(func(p: ChopPile) -> bool: return not p.is_empty())
	var state := {
		"carne": not k.pieces.is_empty() or not on_block.is_empty() or not filled.is_empty(),
		"sacar": not on_block.is_empty() or not filled.is_empty(),
		"picar": on_block.any(func(p: ChopPile) -> bool: return p.is_chopped(k.chop_bonus())) or not filled.is_empty(),
		"tortilla": k.comal.any(func(t: Kitchen.Tortilla) -> bool: return k.tortilla_punto(t) >= Punto.VERDE) or not tacos.is_empty(),
		"servir": filled.size() >= it.qty,
		"verdura": filled.size() >= it.qty and filled.all(func(t: Taco) -> bool: return it.toppings.all(func(x: String) -> bool: return x in t.toppings)),
		"extras": k.plates.any(func(pl: Plate) -> bool: return c.order.extras.all(func(x: String) -> bool: return x in pl.extras)),
		"entregar": false,
	}
	for t: Array in tasks:
		if not t[2] and (done or state[t[0]]):
			t[2] = true

## Aquí no se juntan estrellas.
func _check_stars() -> void:
	pass

## Ni se gana ni se pierde fama.
func _rate(_score: float) -> void:
	pass

## Cada pedido llena medio medidor: al segundo se arma la Fiesta. No depende del reloj del turno.
func _fill_party(_k: float) -> void:
	if not is_party():
		party += 0.5
		if party >= 1.0:
			start_party()

func _bring_next() -> void:
	kitchen.pieces.clear()
	kitchen.comal.clear()
	for p in kitchen.piles:
		p.clear()
	for p in kitchen.plates:
		p.clear()
	var spec: Dictionary = ORDERS[_next]
	_next += 1
	_pause_left = 1.2
	var it := Order.Item.new()
	it.meat = spec["meat"]
	it.qty = spec["qty"]
	it.state = CookModel.default_state(it.meat)
	it.tortilla = spec["tortilla"]
	it.toppings.assign(spec["toppings"])
	var o := Order.new()
	o.id = "PRACTICA_%d" % _next
	o.items.append(it)
	o.extras.assign(spec["extras"])
	o.build_pending()
	o.dialogue = orders.speak(o, Db.archetypes["vecina"])
	var sua := it.meat == "suadero"
	tasks = [["carne", "Echa el suadero al cazo" if sua else "Echa la longaniza al cazo", false], ["sacar", "Sácalo cuando el aro esté en verde" if sua else "Sácala cuando el aro esté en verde", false],
		["picar", "Pícalo en el tronco" if sua else "Pícala en el tronco", false], ["tortilla", "Calienta la tortilla hasta el verde" if it.qty == 1 else "Calienta las tortillas hasta el verde", false], ["servir", "Sirve la carne", false],
		["verdura", "Ponle cebolla y cilantro" if it.toppings.size() > 1 else "Ponle cebolla", false]]
	if not o.extras.is_empty():
		tasks.append(["extras", "Pon los limones y la salsa", false])
	tasks.append(["entregar", "Toca el plato y cobra", false])
	var c := Customer.new("vecina", o, 1, 1.0)
	customers.append(c)
	customer_arrived.emit(c)
	lesson.emit(_next)

## Aprendiendo no se cobra lo que se riega.
func spill(_cost: float, _why: String) -> void:
	pass

## Quita lo que no pidió el cliente y dice por qué, en vez de castigar.
func _correct(want: Order.Item) -> void:
	for p: MeatPiece in kitchen.pieces.duplicate():
		if p.meat != want.meat:
			kitchen.pieces.erase(p)
			kitchen.said.emit(Idioma.t("Esa no: te pidió %s.") % Idioma.t(want.meat))
	for pl in kitchen.plates:
		for t in pl.tacos:
			for x: String in t.toppings.duplicate():
				if t.is_filled() and x not in want.toppings:
					t.toppings.erase(x)
					kitchen.said.emit(Idioma.t("Lo pidió sin %s.") % Idioma.thing(x))
