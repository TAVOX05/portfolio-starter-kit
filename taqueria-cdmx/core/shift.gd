class_name Shift
extends RefCounted
## Un turno completo: llegadas, paciencia, entregas, cobro, eventos y corte de caja.

signal customer_arrived(c: Customer)
signal customer_left(c: Customer, happy: bool)
signal spoke(c: Customer, text: String)
signal event_started(id: String)
signal event_ended(id: String, ok: bool)
signal streak_changed(n: int)
signal money_changed

const CLOCKS := {"manana": [8.0, 13.0], "tarde": [14.0, 18.5], "noche": [20.0, 25.0], "antro": [25.0, 28.5]}
const ENCORE_MULT := [1.0, 1.5, 2.0, 2.5, 3.0]
const ENCORE_SEC := 45.0
const ENCORE_MAX_LOST := 2
const EAT_SEC := 7.0
const FETCH_CHANGE_SEC := 6.0
const FINE := 350.0
const BRIBE := 100.0

var level: Dictionary
var career: Career
var kitchen: Kitchen
var cash := CashBox.new()
var rng := RandomNumberGenerator.new()
var orders: OrderGenerator
var customers: Array[Customer] = []
var time := 0.0
var arrivals_open := true
var next_arrival := 2.0
var streak := 0
var best_streak := 0
var tips := 0.0
var reputation := 0
var fines := 0.0
var waste_cost := 0.0
var waste_log := {}
var served := 0              ## tacos cobrados
var drinks_sold := 0
var lost := 0                ## clientes que se fueron enojados
var perfects := 0
var busy := 0.0              ## fuiste por cambio o guardaste el puesto: manos ocupadas
var event := ""
var event_left := 0.0
var event_progress := 0
var gas_steps := 0           ## cierra, cambia, prende: lo avanzado no se pierde
var blackout := 0.0
var encore := 0
var encore_left := 0.0
var encore_lost := 0
var jar_broken := false
var _float := 0
var _schedule: Array = []
var _wet_left := 0.0

func _init(p_career: Career, p_level: Dictionary, stock: Dictionary, seed_value: int) -> void:
	career = p_career
	level = p_level
	rng.seed = seed_value
	orders = OrderGenerator.new(rng)
	kitchen = Kitchen.new(stock, career.effects())
	kitchen.gentle = int(level["dia"]) == 1
	kitchen.wasted.connect(_on_wasted)
	cash.fill_starting_float()
	_float = cash.total()
	_plan_events()

func seats() -> int:
	return 4 + int(kitchen.fx.get("lugares", 0))

func _plan_events() -> void:
	var pool: Array = level["eventos"].duplicate()
	var length := float(level["seg"])
	var n := mini(pool.size(), 1 + int(length / 70.0))
	for i in n:
		var id: String = pool.pop_at(rng.randi() % pool.size())
		_schedule.append({"id": id, "at": length * (0.2 + 0.7 * (i + rng.randf() * 0.7) / n)})

func is_open() -> bool:
	return arrivals_open and time < float(level["seg"]) or encore_left > 0.0

## Ya cerró y no queda nadie en la barra: toca decidir si va «la última».
func is_finished() -> bool:
	return not is_open() and customers.is_empty()

func clock_text() -> String:
	var c: Array = CLOCKS[level["turno"]]
	var h := lerpf(c[0], c[1], clampf(time / float(level["seg"]), 0.0, 1.0))
	return "%02d:%02d" % [int(h) % 24, int(fmod(h, 1.0) * 60.0)]

func tick(dt: float) -> void:
	time += dt
	busy = maxf(0.0, busy - dt)
	blackout = maxf(0.0, blackout - dt)
	if _wet_left > 0.0:
		_wet_left -= dt
		kitchen.wet = _wet_left > 0.0
	if encore_left > 0.0:
		encore_left = maxf(0.0, encore_left - dt)
	kitchen.tick(dt)
	if kitchen.fx.has("chalan"):
		_serve_drinks()
	_tick_arrivals(dt)
	_tick_event(dt)
	for c: Customer in customers.duplicate():
		c.tick(dt)
		if c.patience <= 0.0 and c.phase != Customer.Phase.EATING:
			_walk_out(c)

func _tick_arrivals(dt: float) -> void:
	if not is_open():
		return
	next_arrival -= dt
	if next_arrival > 0.0 or customers.size() >= seats():
		return
	var progress := clampf(time / float(level["seg"]), 0.0, 1.0)
	# Hora pico al 60 % del turno; la fama del puesto trae más fila.
	var rush := 1.0 - 0.45 * exp(-pow((progress - 0.6) / 0.18, 2.0))
	var fame := 1.0 - 0.25 * clampf(career.reputation / 600.0, 0.0, 1.0)
	var burst := int(level["dia"]) >= 4 and rng.randf() < 0.18
	next_arrival = float(level["llegada_seg"]) * rush * fame * rng.randf_range(0.7, 1.3)
	if burst:
		next_arrival = 1.5
	if encore > 0:
		next_arrival *= 0.7
	spawn_customer(burst)

func spawn_customer(burst := false) -> Customer:
	var pool: Array[String] = []
	for id: String in Db.archetypes:
		var a: Dictionary = Db.archetypes[id]
		if level["turno"] in a["turnos"] and (not a["vip"] or career.reputation >= 60):
			for _i in int(a["peso"]):
				pool.append(id)
	var arch: String = pool[rng.randi() % pool.size()]
	var taken := customers.map(func(c: Customer) -> int: return c.seat)
	var seat := 0
	while seat in taken:
		seat += 1
	var mult := float(level.get("paciencia", 1.0)) * (0.85 if encore > 0 else 1.0)
	var c := Customer.new(arch, orders.make(level, Db.archetypes[arch], burst, _drinks_free()), seat, mult)
	c.rain = _wet_left > 0.0
	customers.append(c)
	customer_arrived.emit(c)
	return c

## El chalán pone los refrescos en cuanto hay plato para ese cliente.
func _serve_drinks() -> void:
	TacoQueue.assign(self)
	for c in TacoQueue.waiting(self):
		var pi := TacoQueue.plate_of(self, c)
		if pi >= 0 and not kitchen.plates[pi].tacos.is_empty():
			for x in TacoQueue.extras_left(self, c):
				if x in Db.DRINKS:
					kitchen.add_extra(pi, x)

## Refrescos que no están apalabrados: nadie pide uno que ya no hay.
func _drinks_free() -> int:
	var n := int(kitchen.stock.get("refresco", 0))
	for pl in kitchen.plates:
		n += pl.extras.filter(func(x: String) -> bool: return x in Db.DRINKS).size()
	for c in customers:
		if c.phase == Customer.Phase.WAITING:
			n -= c.order.extras.filter(func(x: String) -> bool: return x in Db.DRINKS).size()
	return n

# --- Entrega ---------------------------------------------------------------

func deliver(plate_i: int, c: Customer) -> Dictionary:
	var plate := kitchen.plates[plate_i]
	if c.phase != Customer.Phase.WAITING or plate.tacos.is_empty():
		return {}
	var res := OrderEvaluator.evaluate(c.order, plate)
	for spec: Order.Item in res["accepted"]:
		c.order.pending.erase(spec)
		career.learn(spec.meat)
		c.due += Order.price_of(spec.meat, spec.tortilla)
		c.eaten += 1
	for t: Taco in (res["rejected"] as Array) + (res["unasked"] as Array):
		_on_wasted(t.meat if t.is_filled() else "tortilla", t.cost(), "Taco devuelto")
	# Lo que ya se le dio no se vuelve a pedir; el refresco se cobra al entregarlo.
	kitchen.return_drinks(plate_i, c.order.extras)
	for x in plate.extras:
		if x in c.order.extras:
			c.order.extras.erase(x)
			if x in Db.DRINKS:
				c.drinks += 1
				c.due += Db.DRINK_PRICE
	c.tip_mult *= res["tip_mult"]
	reputation += int(res["reputation"])
	if res["complete"] and not res["perfect"] and (res["rejected"] as Array).is_empty():
		reputation += 4   # salió con detalles, pero salió
	if res["breaks_streak"]:
		c.flawless = false
		_set_streak(0)
	for q: String in res["quotes"]:
		spoke.emit(c, q)
	plate.clear()
	if c.order.pending.is_empty():
		c.phase = Customer.Phase.EATING
		c.eat_left = EAT_SEC
		if c.flawless:
			perfects += 1
			# De memoria vale doble: preguntar de nuevo cumple, pero no luce.
			_set_streak(streak + (1 if c.asked_repeat else 2))
	else:
		c.patience = minf(c.patience + 3.0 * (res["accepted"] as Array).size(), c.patience_max)
	return res

func ask_repeat(c: Customer) -> void:
	if c.phase == Customer.Phase.WAITING:
		c.repeat_order()
		spoke.emit(c, c.order.dialogue)

## «Ya no hay, joven»: quita del pedido lo que de plano se acabó. Duele poco si
## lo dices pronto; callártelo termina en cliente perdido.
func is_missing_stock(c: Customer) -> bool:
	return c.phase == Customer.Phase.WAITING and c.order.pending.any(func(u: Order.Item) -> bool: return _is_gone(c, u))

## Se acabó esa carne, o la tortilla para servirla.
func _is_gone(c: Customer, u: Order.Item) -> bool:
	if _on_plate(c, u):
		return false
	var pi := TacoQueue.plate_of(self, c)
	var bare := pi >= 0 and kitchen.plates[pi].first_unfilled() != null
	return not kitchen.can_still_make(u.meat) or not bare and kitchen.out_of_tortillas(u.tortilla == "con_copia")

func _on_plate(c: Customer, u: Order.Item) -> bool:
	return kitchen.plates.any(func(p: Plate) -> bool: return u in TacoQueue.matched(c, p).values())

func say_sold_out(c: Customer) -> int:
	if c.phase != Customer.Phase.WAITING:
		return 0
	var gone := c.order.pending.filter(func(u: Order.Item) -> bool: return _is_gone(c, u))
	if gone.is_empty():
		return 0
	for u: Order.Item in gone:
		c.order.pending.erase(u)
	reputation -= 1
	c.tip_mult *= 0.85
	c.flawless = false
	if c.order.pending.is_empty():
		if c.eaten > 0:
			c.phase = Customer.Phase.EATING
			c.eat_left = EAT_SEC
		else:
			reputation -= 1
			spoke.emit(c, "¿Cómo que ya no hay? Ni modo, jefe.")
			_leave(c, false)
	return gone.size()

func streak_mult() -> float:
	return 1.0 + 0.08 * mini(streak, 15)

# --- Cobro -----------------------------------------------------------------

## Un toque y listo: tú haces la cuenta de cabeza y das el cambio que traes en la caja.
## Devuelve "ok", "sin_feria" (pagó con uno grande y no alcanza el cambio) o "".
func collect(c: Customer) -> String:
	if c.phase != Customer.Phase.PAYING:
		return ""
	if c.bill == 0:
		c.bill = _pick_bill(c)
		_pay_in(c.bill)
	var change := cash.make_change(c.bill - c.due)
	if change.has("imposible") and kitchen.fx.has("chalan"):
		fetch_change()
		change = cash.make_change(c.bill - c.due)
	if change.has("imposible"):
		return "sin_feria"
	cash.give(change)
	_finish_payment(c)
	return "ok"

## Los primeros tres días nadie llega con un billete que no puedas cambiar.
func _pick_bill(c: Customer) -> int:
	var bills: Array = c.data["billetes"].filter(func(b: float) -> bool: return b >= c.due)
	if int(level["dia"]) <= 3:
		bills = bills.filter(func(b: float) -> bool: return cash.can_change(int(b) - c.due))
	return int(bills[rng.randi() % bills.size()]) if not bills.is_empty() else _round_bill(c.due)

static func _round_bill(amount: int) -> int:
	return ceili(amount / 100.0) * 100

func _pay_in(bill: int) -> void:
	for d: int in CashBox.DENOMS:
		while bill >= d:
			cash.add(d)
			bill -= d

## Sin feria: hay que correr a la tienda. Con chalán, va él.
func fetch_change() -> void:
	if not kitchen.fx.has("chalan"):
		busy = FETCH_CHANGE_SEC
	for d: int in [500, 200, 100]:
		if int(cash.count[d]) > 0:
			cash.count[d] -= 1
			var rest := d
			for pair: Array in [[50, 1], [20, 2], [10, 3], [5, 2], [2, 3], [1, 4]]:
				var n := mini(int(pair[1]), rest / int(pair[0]))
				cash.add(pair[0], n)
				rest -= n * int(pair[0])
			for x: int in [100, 50, 20, 10, 5, 2, 1]:
				while rest >= x:
					cash.add(x)
					rest -= x
			return

func _finish_payment(c: Customer) -> void:
	served += c.eaten
	drinks_sold += c.drinks
	var tip := roundf(c.due * float(c.data["propina"]) * c.tip_mult * streak_mult())
	tips += tip
	if c.flawless and c.data["vip"]:
		reputation += 15
	_leave(c, true)

func _walk_out(c: Customer) -> void:
	lost += 1
	encore_lost += 1
	reputation -= 5
	_set_streak(0)
	if c.phase == Customer.Phase.PAYING and c.bill > 0:
		_refund(c)
		spoke.emit(c, "Mejor deme mi billete, ya me voy.")
	elif c.phase == Customer.Phase.PAYING:
		spoke.emit(c, "Nadie me cobró… ahí nos vidrios.")
	elif c.eaten > 0:
		spoke.emit(c, "Ya no, jefe, con estos quedo.")
	else:
		spoke.emit(c, "Mejor voy con el de enfrente.")
	_leave(c, false)

## Se cansó de esperar su cambio: recoge su billete y no pagó nada.
func _refund(c: Customer) -> void:
	var pieces := cash.make_change(c.bill)
	if pieces.has("imposible") or not cash.give(pieces):
		fines += c.bill

func _leave(c: Customer, happy: bool) -> void:
	c.phase = Customer.Phase.GONE
	customers.erase(c)
	customer_left.emit(c, happy)
	money_changed.emit()

func _set_streak(n: int) -> void:
	if n == streak:
		return
	streak = n
	best_streak = maxi(best_streak, n)
	streak_changed.emit(n)

func _on_wasted(what: String, cost: float, why: String) -> void:
	waste_cost += cost
	waste_log[why] = float(waste_log.get(why, 0.0)) + cost

# --- Eventos ---------------------------------------------------------------

func _tick_event(dt: float) -> void:
	if event != "":
		event_left -= dt
		if event_left <= 0.0:
			_resolve_event(false)
		return
	if not _schedule.is_empty() and time >= float(_schedule[0]["at"]):
		start_event(_schedule.pop_front()["id"])
	elif kitchen.on_floor > 0 and rng.randf() < 0.02 * dt * 60.0:
		kitchen.on_floor = 0
		start_event("perro")

func start_event(id: String) -> void:
	match id:
		"cambio_pedido":
			if _change_order():
				event_started.emit(id)
			return
		"apagon":
			if not kitchen.fx.has("sin_apagon"):
				blackout = float(Db.events[id]["dura"])
				event_started.emit(id)
			return
		"perro":
			if career.has_dog():
				return
		"inspector":
			if kitchen.fx.has("papeles"):
				reputation += 5
				event_ended.emit(id, true)
				return
	event = id
	event_progress = 0
	if id == "gas":
		gas_steps = 0
	event_left = float(Db.events[id]["seg"]) * (float(kitchen.fx.get("gas_tiempo", 1.0)) if id == "gas" else 1.0)
	event_started.emit(id)

func needs_tank() -> bool:
	return event == "gas" or event == "" and not kitchen.gas_on

## Un gesto del jugador contra el evento en curso. `choice` solo aplica al inspector.
func event_action(choice := "") -> void:
	if needs_tank():
		gas_steps += 1
		if gas_steps < int(Db.events["gas"]["veces"]):
			return
		if event == "gas":
			_resolve_event(true)
		else:
			kitchen.relight()      # cambiaste el tanque tarde, pero lo cambiaste
			event_ended.emit("gas", true)
		return
	if event == "":
		return
	if event == "inspector":
		if choice == "mochada":
			fines += BRIBE
			reputation -= 5
		else:
			busy = 12.0
		_resolve_event(true)
		return
	event_progress += 1
	if event_progress >= int(Db.events[event]["veces"]):
		_resolve_event(true)

func _resolve_event(ok: bool) -> void:
	var id := event
	event = ""
	match id:
		"lluvia":
			if ok:
				for c in customers:
					c.patience = minf(c.patience + 10.0, c.patience_max)
				next_arrival = minf(next_arrival, 2.0)
			else:
				_wet_left = float(Db.events[id]["dura"])
				kitchen.wet = true
				kitchen.heat = minf(kitchen.heat, 0.55)
		"gas":
			if not ok:
				kitchen.gas_on = false
		"perro":
			if ok:
				career.dog_meals += 1
			else:
				for pile in kitchen.piles:
					if not pile.is_empty():
						_on_wasted(pile.kind(), float(Db.meats[pile.kind()]["costo"]), "Se lo llevó el perro")
						pile.take_one()
						break
		"inspector":
			if not ok:
				fines += FINE
	event_ended.emit(id, ok)

func _change_order() -> bool:
	for c in customers:
		if c.phase != Customer.Phase.WAITING or c.order.pending.is_empty() or c.heard_ago < 3.0:
			continue
		# Solo cambia lo que todavía no le sirves: lo ya armado se respeta.
		var open := c.order.pending.filter(func(u: Order.Item) -> bool: return not _on_plate(c, u))
		if open.is_empty():
			continue
		var it: Order.Item = open[rng.randi() % open.size()]
		var text := ""
		if it.meat == "tripa":
			it.state = "suave" if it.state == "bien_dorada" else "bien_dorada"
			text = "No, espérame: una de tripa mejor %s." % ("suave" if it.state == "suave" else "bien dorada")
		elif "cebolla" in it.toppings:
			it.toppings.erase("cebolla")
			text = "Oye, jefe, a uno de %s quítale la cebolla." % it.meat
		else:
			it.tortilla = "sencilla" if it.tortilla == "con_copia" else "con_copia"
			text = "Uno de %s mejor %s, ¿no?" % [it.meat, "con copia" if it.tortilla == "con_copia" else "con una tortilla"]
		c.order.dialogue += " " + text
		c.heard_ago = 0.0
		c.patience = minf(c.patience + 6.0, c.patience_max)
		spoke.emit(c, text)
		return true
	return false

# --- La última y nos vamos ---------------------------------------------------

func can_encore() -> bool:
	return is_finished() and encore < ENCORE_MULT.size() - 1 and not jar_broken

## Doble o nada con el bote de propinas: 45 s más, clientes más pesados, bote más gordo.
func start_encore() -> void:
	encore += 1
	encore_lost = 0
	encore_left = ENCORE_SEC
	arrivals_open = false
	next_arrival = 0.5

func check_encore() -> void:
	if encore > 0 and encore_lost >= ENCORE_MAX_LOST:
		jar_broken = true

func close() -> Dictionary:
	check_encore()
	var kept := {}
	for m: String in kitchen.stock:
		if m == "tortilla":
			continue
		var left := int(kitchen.stock[m])
		var keep := left if m == "refresco" else floori(left * float(Db.meats[m]["conserva"]))
		if keep > 0:
			kept[m] = keep
		if left > keep:
			_on_wasted(m, (left - keep) * Db.unit_cost(m), "Sobró y no aguanta a mañana")
	return {
		"dia": level["dia"], "ventas": float(cash.total() - _float),
		"propinas": 0.0 if jar_broken else tips * float(ENCORE_MULT[encore]),
		"bote_roto": jar_broken, "cuota": float(level["cuota"]), "sueldo": float(kitchen.fx.get("sueldo", 0)),
		"multas": fines, "merma": waste_cost, "merma_detalle": waste_log, "reputacion": reputation,
		"mejor_racha": best_streak, "tacos": served, "perfectos": perfects, "perdidos": lost,
		"ultimas": encore, "sobrante": kept,
	}
