class_name Practice
extends Shift
## Tutorial: dos clientes con toda la paciencia del mundo, sin reloj, sin dinero de por
## medio. La carne no se quema y lo que no va con el pedido se corrige solo.

const ORDERS := [
	{"meat": "suadero", "tortilla": "sencilla", "toppings": ["cebolla", "cilantro"], "extras": [], "qty": 1},
	{"meat": "longaniza", "tortilla": "con_copia", "toppings": ["cebolla"], "extras": ["limon", "refresco_cola"], "qty": 2},
]

var _next := 0
var _pause_left := 1.0

func _init(p_career: Career) -> void:
	var lv: Dictionary = Db.level(1).duplicate(true)
	lv["seg"] = 100000
	super(p_career, lv, {"suadero": 20, "longaniza": 20, "tortilla": 60, "refresco": 20}, 7)
	arrivals_open = false

func is_finished() -> bool:
	return _next >= ORDERS.size() and customers.is_empty()

func tick(dt: float) -> void:
	super(dt)
	for c in customers:
		c.patience = c.patience_max
		c.eat_left = minf(c.eat_left, 2.5)
	for m: String in kitchen.stock:
		kitchen.stock[m] = maxi(int(kitchen.stock[m]), 20)
	for p in kitchen.pieces:
		p.cook = minf(p.cook, CookModel.window(p.meat, "jugoso_sellado").y - 1.0)
	for t in kitchen.comal:
		t.t = minf(t.t, Kitchen.TORTILLA_BURN - 2.0)
	for p in kitchen.piles:
		p.age = minf(p.age, 20.0)
	for pl in kitchen.plates:
		for t in pl.tacos:
			t.age = minf(t.age, 20.0)
	if customers.is_empty():
		_pause_left -= dt
		if _pause_left <= 0.0 and _next < ORDERS.size():
			_bring_next()
	elif customers[0].phase == Customer.Phase.WAITING:
		_correct(customers[0].order.items[0])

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
	var c := Customer.new("vecina", o, 1, 1.0)
	customers.append(c)
	customer_arrived.emit(c)

## Quita lo que no pidió el cliente y dice por qué, en vez de castigar.
func _correct(want: Order.Item) -> void:
	for p: MeatPiece in kitchen.pieces.duplicate():
		if p.meat != want.meat:
			kitchen.pieces.erase(p)
			kitchen.stock[p.meat] += p.portions
			kitchen.said.emit("Esa no: te pidió %s." % want.meat)
	for t: Kitchen.Tortilla in kitchen.comal.duplicate():
		if t.copia != (want.tortilla == "con_copia"):
			kitchen.comal.erase(t)
			kitchen.stock["tortilla"] += 2 if t.copia else 1
			kitchen.said.emit("Con copia son dos: sostén el dedo en el montón." if want.tortilla == "con_copia" else "Este va con una sola: toca y suelta rápido.")
	for pl in kitchen.plates:
		for t in pl.tacos:
			for x: String in t.toppings.duplicate():
				if t.is_filled() and x not in want.toppings:
					t.toppings.erase(x)
					kitchen.said.emit("Lo pidió sin %s." % x)
