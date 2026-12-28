class_name TacoQueue
extends RefCounted
## Quién sigue y qué le falta. Reparte los platos entre los clientes en orden de llegada y,
## con eso, sabe a dónde va cada toque: el jugador solo toca lo que quiere mover.
## La usan la lista «Siguen», los puntos numerados (Coach) y TouchInput.

const FAMILY := ["suadero", "longaniza"]     ## lo que se revuelve para el campechano

## Las pistas, la lista y el avance de los platos preguntan lo mismo decenas de veces seguidas. Mientras se
## arman nada cambia: entre hold(true) y hold(false) cada respuesta se calcula una vez. Quien mueva algo
## de la cocina no debe estar entre los dos.
static var _held := {}
static var _holding := 0

static func hold(on: bool) -> void:
	_holding += 1 if on else -1
	if _holding <= int(on):              # recién empieza o ya acabó
		_held.clear()

static func waiting(s: Shift) -> Array[Customer]:
	if _holding and _held.has("line"):
		return _held["line"]
	var line: Array[Customer] = s.customers.filter(func(c: Customer) -> bool: return c.phase == Customer.Phase.WAITING)
	if _holding:
		_held["line"] = line
	return line

# --- Un plato por cliente ------------------------------------------------------

## Conserva el dueño de cada plato mientras siga esperando; el libre es del que sigue.
static func assign(s: Shift) -> void:
	if _holding:
		if _held.has("assigned"):
			return
		_held["assigned"] = true
	var plates := s.kitchen.plates
	var line := waiting(s)
	for pl in plates:
		if pl.owner != null and (pl.owner not in line or _filled(pl) > 0 and matched(pl.owner, pl).is_empty()):
			pl.owner = null
	for c in line:
		if plate_of(s, c) >= 0:
			continue
		var best: Plate = null
		var high := -INF
		for i in plates.size():
			if plates[i].owner != null:
				continue
			var hits := matched(c, plates[i]).size()
			var score := 2.0 * hits - (_filled(plates[i]) - hits) + (0.5 if i == s.kitchen.active_plate else 0.0)
			if score > high:
				high = score
				best = plates[i]
		if best == null:
			return
		best.owner = c

static func plate_of(s: Shift, c: Customer) -> int:
	for i in s.kitchen.plates.size():
		if s.kitchen.plates[i].owner == c:
			return i
	return -1

static func _filled(pl: Plate) -> int:
	return pl.tacos.filter(func(t: Taco) -> bool: return t.is_filled()).size()

## taco servido -> renglón del pedido que cumple.
static func matched(c: Customer, pl: Plate) -> Dictionary:
	var pool := pl.tacos.filter(func(t: Taco) -> bool: return t.is_filled())
	var out := {}
	for u in c.order.pending:
		var i := _best(pool, u)
		if i >= 0:
			out[pool[i]] = u
			pool.remove_at(i)
	return out

static func _best(pool: Array, u: Order.Item) -> int:
	var best := -1
	var low := INF
	for i in pool.size():
		var t: Taco = pool[i]
		if t.meat != u.meat or u.meat == "tripa" and t.state != u.state:
			continue
		var cost := 2.0 * float(t.tortilla != u.tortilla)
		for x: String in Taco.TOPPINGS:
			cost += 3.0 * float(x in t.toppings and x not in u.toppings) - 1.0 * float(x in t.toppings and x in u.toppings)
		if cost < low:
			low = cost
			best = i
	return best

## Lo que todavía no tiene carne en el plato de este cliente.
static func unserved(s: Shift, c: Customer) -> Array[Order.Item]:
	if _holding and _held.has(c):
		return _held[c]
	var pi := plate_of(s, c)
	var done: Array = [] if pi < 0 else matched(c, s.kitchen.plates[pi]).values()
	var left: Array[Order.Item] = c.order.pending.filter(func(u: Order.Item) -> bool: return u not in done)
	if _holding and _held.has("assigned"):
		_held[c] = left
	return left

static func extras_left(s: Shift, c: Customer) -> Array[String]:
	var pi := plate_of(s, c)
	return c.order.extras.filter(func(x: String) -> bool:
		return (pi < 0 or x not in s.kitchen.plates[pi].extras))

## ¿El plato ya trae todo lo que pidió su dueño?
static func is_ready(s: Shift, pi: int) -> bool:
	var c := s.kitchen.plates[pi].owner
	if c == null or c.order.pending.is_empty() or not unserved(s, c).is_empty() or not extras_left(s, c).is_empty():
		return false
	var m := matched(c, s.kitchen.plates[pi])
	return m.keys().all(func(t: Taco) -> bool: return m[t].toppings.all(func(x: String) -> bool: return x in t.toppings))

## Lo que sí va con el dueño del plato: tacos servidos y las tortillas que va a ocupar.
static func useful(s: Shift, pi: int) -> Array:
	var pl := s.kitchen.plates[pi]
	if pl.owner == null:
		return pl.tacos.duplicate()
	var keep := matched(pl.owner, pl).keys()
	for u in unserved(s, pl.owner):
		for t in pl.tacos:
			if not t.is_filled() and t not in keep and t.tortilla == u.tortilla:
				keep.append(t)
				break
	return keep

# --- La lista «Siguen» -----------------------------------------------------------

## Renglón: {customer, item, served, missing, extras, deliver}
##   served  = ya tiene carne en el plato; missing = verdura que todavía le falta
##   deliver = todo listo: solo falta llevarlo (y los extras que diga)
static func build(s: Shift, limit := 5) -> Array[Dictionary]:
	assign(s)
	var rows: Array[Dictionary] = []
	for c in waiting(s):
		var pi := plate_of(s, c)
		var m := {} if pi < 0 else matched(c, s.kitchen.plates[pi])
		var open := 0
		for u in c.order.pending:
			var t: Taco = m.find_key(u)
			var missing := u.toppings.filter(func(x: String) -> bool: return t == null or x not in t.toppings)
			if t != null and missing.is_empty():
				continue
			rows.append({"customer": c, "item": u, "served": t != null, "missing": missing, "extras": [], "deliver": false})
			open += 1
		if open > 0:
			rows[-1]["extras"] = extras_left(s, c)
		elif not c.order.pending.is_empty():
			rows.append({"customer": c, "item": null, "served": true, "missing": [], "extras": extras_left(s, c), "deliver": true})
		if rows.size() >= limit:
			break
	return rows.slice(0, limit)

# --- Carne -----------------------------------------------------------------------

## Encargos sin servir en orden de llegada: {meat, state, n}. En cada pedido el campechano
## va al último, para no revolver la carne que se pidió sola.
static func jobs(s: Shift, customers := 99) -> Array[Dictionary]:
	if _holding and _held.has(customers):
		return _held[customers]
	assign(s)
	var out: Array[Dictionary] = []
	for c in waiting(s).slice(0, customers):
		var mine := {}
		for u in unserved(s, c):
			var key := u.meat + "|" + u.state
			if not mine.has(key):
				mine[key] = {"meat": u.meat, "state": u.state, "n": 0}
			mine[key]["n"] += 1
		var list := mine.values()
		out.append_array(list.filter(func(j: Dictionary) -> bool: return j["meat"] != "campechano"))
		out.append_array(list.filter(func(j: Dictionary) -> bool: return j["meat"] == "campechano"))
	if _holding:
		_held[customers] = out
	return out

## Raciones servibles de esa carne sobre el tronco.
static func on_block(k: Kitchen, kind: String, state := "") -> int:
	var n := 0
	for p in k.piles:
		if p.kind() == kind and p.is_good() and (state == "" or p.state == state):
			n += p.left
	return n

static func in_pot(k: Kitchen, meat: String) -> int:
	var n := 0
	for p in k.pieces:
		if p.meat == meat and not p.is_ruined():
			n += p.portions
	return n

## Raciones que conviene echar o sacar de la olla ahora mismo: carne -> cuántas.
static func to_start(s: Shift, customers: int) -> Dictionary:
	var k := s.kitchen
	var out := {}
	var have := {}
	for m: String in FAMILY:
		have[m] = on_block(k, m) + in_pot(k, m)
	var mixed := on_block(k, "campechano")
	var camp := 0
	var pure_waits := false      # hay campechano a medio armar: que nadie más use esa carne
	var camp_waits := false      # hay carne pedida sola: primero sale esa
	var tripa := {}
	var tripa_pot := in_pot(k, "tripa")
	var goal := ""
	for j in jobs(s, customers):
		var m: String = j["meat"]
		var n: int = j["n"]
		if m in FAMILY:
			camp_waits = true
			if pure_waits:
				continue
			var take := mini(n, int(have[m]))
			have[m] -= take
			out[m] = int(out.get(m, 0)) + n - take
		elif m == "campechano":
			var take := mini(n, mixed)
			mixed -= take
			if n > take:
				pure_waits = true
				camp += 0 if camp_waits else n - take
		elif m == "tripa":
			if not tripa.has(j["state"]):
				tripa[j["state"]] = on_block(k, "tripa", j["state"])
			var take := mini(n, int(tripa[j["state"]]))
			tripa[j["state"]] -= take
			if n == take:
				continue
			# Dos términos distintos no se cuecen juntos: primero el que llegó primero.
			goal = j["state"] if goal == "" else goal
			if goal != j["state"]:
				continue
			var pot := mini(n - take, tripa_pot)
			tripa_pot -= pot
			out[m] = int(out.get(m, 0)) + n - take - pot
		elif m in ["cabeza", "lengua"]:
			have[m] = have.get(m, on_block(k, m))
			var take := mini(n, int(have[m]))
			have[m] -= take
			out[m] = int(out.get(m, 0)) + n - take
	if camp > 0:
		var half := maxi(ceili(camp / 2.0), maxi(have["suadero"], have["longaniza"]))
		for m: String in FAMILY:
			out[m] = int(out.get(m, 0)) + half - int(have[m])
	return out

## Término que hay que darle a la tripa que está en la manteca.
static func tripa_goal(s: Shift) -> String:
	var have := {}
	for j in jobs(s):
		if j["meat"] == "tripa":
			have[j["state"]] = int(have.get(j["state"], on_block(s.kitchen, "tripa", j["state"]))) - int(j["n"])
			if have[j["state"]] < 0:
				return j["state"]
	return "bien_dorada"

## ¿Lo que toca armar con suadero y longaniza es un campechano?
static func wants_mix(s: Shift) -> bool:
	var mixed := on_block(s.kitchen, "campechano")
	for j in jobs(s):
		if j["meat"] in FAMILY:
			return false
		if j["meat"] == "campechano":
			mixed -= int(j["n"])
			if mixed < 0:
				return true
	return false

## Montón donde conviene poner esta carne: junta el campechano si eso es lo que toca,
## y nunca revuelve dos términos ni carne buena con carne pasada.
static func pile_for(s: Shift, meat: String, state := "") -> int:
	var k := s.kitchen
	if meat in FAMILY and wants_mix(s):
		var other: String = FAMILY[1 - FAMILY.find(meat)]
		for kind: String in [other, meat, "campechano"]:
			for i in k.piles.size():
				if k.piles[i].kind() == kind and k.piles[i].is_good():
					return i
	for i in k.piles.size():
		if k.piles[i].kind() == meat and k.piles[i].is_good() and (state == "" or k.piles[i].state == state):
			return i
	for i in k.piles.size():
		if k.piles[i].is_empty():
			return i
	return -1

## Montón que nadie de la fila está pidiendo; -1 si todos sirven.
static func useless_pile(s: Shift) -> int:
	var kinds := {}
	for j in jobs(s):
		kinds[j["meat"]] = true
		if j["meat"] == "campechano":
			kinds.merge({"suadero": true, "longaniza": true})
	for i in s.kitchen.piles.size():
		var p := s.kitchen.piles[i]
		if not p.is_empty() and not kinds.has(p.kind()):
			return i
	return -1

# --- A dónde va cada toque -------------------------------------------------------

## Tortilla que está esperando justo esa carne; null si nadie la ocupa.
static func wanted_taco(s: Shift, meat: String, state: String) -> Taco:
	assign(s)
	for c in waiting(s):
		var pi := plate_of(s, c)
		if pi < 0:
			continue
		for u in unserved(s, c):
			if u.meat == meat and (meat != "tripa" or u.state == state):
				for t in s.kitchen.plates[pi].tacos:
					if not t.is_filled() and t.tortilla == u.tortilla:
						return t
	return null

## Igual, pero si nadie la espera se conforma con cualquier tortilla libre.
static func taco_for(s: Shift, meat: String, state: String, plate := -1) -> Taco:
	var k := s.kitchen
	var t := wanted_taco(s, meat, state)
	if t != null and (plate < 0 or t in k.plates[plate].tacos):
		return t
	for pi: int in [plate] if plate >= 0 else [k.active_plate] + range(k.plates.size()):
		t = k.plates[pi].first_unfilled()
		if t != null:
			return t
	return null

## Cuántas tortillas de este tipo le faltan todavía al plato de ese cliente.
static func tortillas_left(s: Shift, c: Customer, copia: bool) -> int:
	var kind := "con_copia" if copia else "sencilla"
	var n := unserved(s, c).filter(func(u: Order.Item) -> bool: return u.tortilla == kind).size()
	var pi := plate_of(s, c)
	if pi < 0:
		return 0
	return maxi(0, n - s.kitchen.plates[pi].tacos.filter(func(t: Taco) -> bool: return not t.is_filled() and t.tortilla == kind).size())

## Tortillas que le faltan al primer pedido que todavía no las tiene ni en su plato ni en el
## comal: una entrada por taco, `true` si va con copia. Ni una de más.
static func tortillas_short(s: Shift) -> Array[bool]:
	assign(s)
	var have := {false: 0, true: 0}
	for t in s.kitchen.comal:
		have[t.copia] += int(not s.kitchen.is_burnt(t))
	var out: Array[bool] = []
	for c in waiting(s):
		for copia: bool in have:
			var need := tortillas_left(s, c, copia)
			var ready := mini(need, have[copia])
			have[copia] -= ready
			for _i in need - ready:
				out.append(copia)
		if not out.is_empty():
			break
	return out

## Cómo va el pedido de ese plato, para dibujarlo abajo:
##   tacos  = por cada uno, 0 nada, 1 tortilla, 2 carne, 3 completo
##   extras = [cuál, ¿ya está en el plato?]
static func progress(s: Shift, pi: int) -> Dictionary:
	var pl := s.kitchen.plates[pi]
	var c := pl.owner
	if c == null or c.phase != Customer.Phase.WAITING or c.order.pending.is_empty():
		return {}
	var m := matched(c, pl)
	var tacos: Array[int] = []
	for _i in c.eaten:                  # los que ya se le entregaron
		tacos.append(3)
	for t: Taco in m:
		tacos.append(3 if m[t].toppings.all(func(x: String) -> bool: return x in t.toppings) else 2)
	var bare := {"sencilla": 0, "con_copia": 0}
	for t in pl.tacos:
		if not t.is_filled():
			bare[t.tortilla] += 1
	for u in c.order.pending:
		if u not in m.values():
			tacos.append(int(bare[u.tortilla] > 0))
			bare[u.tortilla] -= 1
	tacos.sort()
	tacos.reverse()
	return {"tacos": tacos, "done": tacos.count(3), "extras": c.order.extras.map(func(x: String) -> Array: return [x, x in pl.extras]), "ready": is_ready(s, pi)}

static func plate_for_tortilla(s: Shift, copia: bool) -> int:
	assign(s)
	for c in waiting(s):
		if tortillas_left(s, c, copia) > 0:
			return plate_of(s, c)
	return -1

## Tacos del primer plato que pidió esa verdura y no la tiene: [plato, [índices]] o [].
static func topping_targets(s: Shift, what: String) -> Array:
	assign(s)
	for c in waiting(s):
		var pi := plate_of(s, c)
		if pi < 0:
			continue
		var m := matched(c, s.kitchen.plates[pi])
		var hits: Array[int] = []
		for i in s.kitchen.plates[pi].tacos.size():
			var t := s.kitchen.plates[pi].tacos[i]
			if m.has(t) and what in m[t].toppings and what not in t.toppings:
				hits.append(i)
		if not hits.is_empty():
			return [pi, hits]
	return []

static func plate_for_extra(s: Shift, what: String) -> int:
	assign(s)
	for c in waiting(s):
		if plate_of(s, c) >= 0 and what in extras_left(s, c):
			return plate_of(s, c)
	return -1
