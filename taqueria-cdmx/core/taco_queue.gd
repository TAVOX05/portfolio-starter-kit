class_name TacoQueue
extends RefCounted
## Los tacos que siguen, en el orden en que llegaron los clientes. Descuenta lo que ya
## está armado en los platos. Es la lista «Siguen» y también decide a dónde va cada toque.
##
## Renglón: {customer, item, served, missing, extras, deliver}
##   served  = ya tiene carne en el plato; missing = verdura que todavía le falta
##   deliver = todo listo: solo falta llevarlo (y los extras que diga)

static func build(s: Shift, limit := 5) -> Array[Dictionary]:
	var pool: Array = []
	for pi in s.kitchen.plates.size():
		for t in s.kitchen.plates[pi].tacos:
			if t.is_filled():
				pool.append([t, pi])
	var rows: Array[Dictionary] = []
	for c in s.customers:
		if c.phase != Customer.Phase.WAITING:
			continue
		var plate := -1
		var open := 0
		for u in c.order.pending:
			var pick := _best(pool, u)
			var missing := u.toppings.duplicate()
			if pick >= 0:
				var t: Taco = pool[pick][0]
				plate = pool[pick][1]
				pool.remove_at(pick)
				missing = missing.filter(func(x: String) -> bool: return x not in t.toppings)
				if missing.is_empty():
					continue
			rows.append({"customer": c, "item": u, "served": pick >= 0, "missing": missing, "extras": [], "deliver": false})
			open += 1
		var extras := c.order.extras.filter(func(x: String) -> bool: return plate < 0 or x not in s.kitchen.plates[plate].extras)
		if open > 0:
			rows[-1]["extras"] = extras
		elif plate >= 0:
			rows.append({"customer": c, "item": null, "served": true, "missing": [], "extras": extras, "deliver": true})
		if rows.size() >= limit:
			break
	return rows.slice(0, limit)

static func _best(pool: Array, u: Order.Item) -> int:
	var best := -1
	var low := INF
	for i in pool.size():
		var t: Taco = pool[i][0]
		if t.meat != u.meat or u.meat == "tripa" and t.state != u.state:
			continue
		var cost := 2.0 * float(t.tortilla != u.tortilla)
		for x: String in Taco.TOPPINGS:
			cost += 3.0 * float(x in t.toppings and x not in u.toppings) - 1.0 * float(x in t.toppings and x in u.toppings)
		if cost < low:
			low = cost
			best = i
	return best

## Montón donde conviene poner esta carne: junta el campechano si eso es lo que falta.
static func pile_for(s: Shift, meat: String) -> int:
	var k := s.kitchen
	var rows := build(s, 99).filter(func(r: Dictionary) -> bool: return not r["served"])
	var asks := func(m: String) -> bool: return rows.any(func(r: Dictionary) -> bool: return r["item"].meat == m)
	if meat in ["suadero", "longaniza"] and asks.call("campechano") and not asks.call(meat):
		for p in k.piles.size():
			if not k.piles[p].is_empty() and k.piles[p].accepts(meat):
				return p
	return k.best_pile(meat)

## Tortilla libre para esta carne: plato activo primero, y la que coincida con el pedido.
static func taco_for(s: Shift, meat: String, plate := -1) -> Taco:
	var k := s.kitchen
	var want := ""
	for r in build(s, 99):
		if not r["served"] and r["item"].meat == meat:
			want = r["item"].tortilla
			break
	var order: Array = [plate] if plate >= 0 else [k.active_plate] + range(k.plates.size())
	for exact: bool in [true, false]:
		for pi: int in order:
			for t in k.plates[pi].tacos:
				if not t.is_filled() and (t.tortilla == want or not exact):
					return t
	return null
