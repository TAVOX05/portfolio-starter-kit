class_name Coach
extends RefCounted
## El compadre. Mira la cocina, dice el siguiente paso y señala dónde.
## Acompaña el tutorial, los primeros tacos del día 1 y el estreno de cada carne.
##
## Un paso es {text, kind, at, to}: kind = tap | hold | chop | drag | wait; `at` y `to`
## son un punto del mostrador (Vector3), un Customer o "basura".

const TOPPING := {"cebolla": "la cebolla", "cilantro": "el cilantro", "pina": "la piña"}
const EXTRA := {"limon": "los limones", "salsa_verde": "la salsa verde", "salsa_roja": "la salsa roja", "salsa_arbol": "la salsa de árbol"}
const UP := Vector3(0, 0.05, 0)
const FIRST_TACOS := 8

static func step(s: Shift) -> Dictionary:
	if s.event != "" or s.busy > 0.0:
		return {}
	var full := s is Practice or int(s.level["dia"]) == 1 and s.served < FIRST_TACOS
	var c: Customer = null
	for w in s.customers:
		if full and w.phase == Customer.Phase.PAYING:
			return _p("Ya terminó. Toca al cliente y se cobra solo.", "tap", w)
		if w.phase != Customer.Phase.WAITING or c != null and w.patience >= c.patience:
			continue
		if full or w.order.pending.any(func(u: Order.Item) -> bool: return u.meat not in s.career.learned):
			c = w
	return _guide(s.kitchen, c) if c != null else {}

static func _p(text: String, kind: String, at: Variant, to: Variant = null) -> Dictionary:
	return {"text": text, "kind": kind, "at": at, "to": to}

static func _pile(i: int) -> Vector3:
	return Layout.BLOCK + Layout.PILES[i]

static func _guide(k: Kitchen, c: Customer) -> Dictionary:
	var pi := k.active_plate
	var pl := k.plates[pi]
	var plate: Vector3 = Layout.PLATES[pi] + UP
	if k.pina_flight >= 0.0:
		return _p("¡Ahí viene! Toca el plato para cacharla.", "tap", plate)
	# Qué falta y qué ya está servido en el plato.
	var need: Array = c.order.pending.duplicate()
	var done := {}
	for t in pl.tacos:
		for u: Order.Item in need:
			if t.is_filled() and u.meat == t.meat:
				done[t] = u
				need.erase(u)
				break
	need = need.slice(0, Plate.CAPACITY - done.size())
	var wants := func(meat: String) -> int: return need.filter(func(u: Order.Item) -> bool: return u.meat == meat).size()
	var camp: int = wants.call("campechano")
	# Lo que ya no sirve.
	for p in k.pieces:
		if p.phase() == "quemada":
			return _p("Se quemó. Arrástrala a la basura.", "drag", Layout.pot_slot(p.slot), "basura")
	for i in k.piles.size():
		if not k.piles[i].is_empty() and (k.piles[i].state not in ChopPile.GOOD_STATES or k.piles[i].is_cold()):
			return _p("Esa carne ya no sirve. Arrástrala a la basura.", "drag", _pile(i), "basura")
	# Lo que ya está en su punto.
	for p in k.pieces:
		var state := _tripa_state(c) if p.meat == "tripa" else "jugoso_sellado"
		if p.cook < CookModel.window(p.meat, state).x + 0.2:
			continue
		var to := k.best_pile(p.meat)
		if camp > 0 and int(wants.call(p.meat)) == 0:
			for i in k.piles.size():
				if not k.piles[i].is_empty() and k.piles[i].accepts(p.meat):
					to = i
		if to >= 0:
			var what := "¡Ya está! " if p.meat != "tripa" else ("¡Ya está suave! " if state == "suave" else "¡Ya doró! ")
			return _p(what + "Sostén la carne, llévala al tronco y suelta.", "drag", Layout.pot_slot(p.slot), _pile(to))
	if need.is_empty() and not done.is_empty():
		return _finish(k, c, pi, done)
	# Echar lo que falta a la manteca.
	for m: String in ["tripa", "longaniza", "suadero"]:
		var want := int(wants.call(m)) + ceili(camp / 2.0) * int(m != "tripa")
		var have := 0
		for p in k.pieces:
			have += p.portions if p.meat == m else 0
		for p in k.piles:
			have += p.left if p.kind() == m or p.kind() == "campechano" and camp > 0 else 0
		if have < want and int(k.stock.get(m, 0)) > 0 and k.pieces.size() < k.fry_capacity():
			var text := "Toca la charola de %s, junto al cazo." % m
			if camp > 0 and int(wants.call(m)) == 0:
				text = "Campechano: suadero y longaniza por igual. Echa %s." % m
			elif want > 1:
				text = "Son %d de %s: toca la charola %s." % [want, m, "%d veces" % want if have == 0 else "otra vez"]
			return _p(text, "tap", Layout.TRAYS[m] + UP)
	# Vaporera.
	for m: String in ["cabeza", "lengua"]:
		var have := 0
		for p in k.piles:
			have += p.left if p.kind() == m else 0
		if have >= int(wants.call(m)) or int(k.stock.get(m, 0)) <= 0:
			continue
		if not k.vaporera.open:
			return _p("La %s está al vapor. Toca la tapa para abrir." % m, "tap", Layout.STEAMER + Vector3(0, 0.15, 0))
		return _p("Toca la %s para pasarla al tronco." % m, "tap", Layout.STEAMER + Vector3(-0.1 if m == "cabeza" else 0.1, 0.15, 0))
	if k.vaporera.open:
		return _p("Tapa la vaporera, que se va el vapor.", "tap", Layout.LID_OPEN)
	# Picar y servir.
	for i in k.piles.size():
		var pile := k.piles[i]
		var kind := pile.kind()
		if pile.is_empty() or int(wants.call(kind)) == 0:
			continue
		if not pile.is_chopped(k.chop_bonus()):
			return _p("Pica con ritmo sobre la carne: tac, tac, tac.", "chop", _pile(i))
		var j := _open_taco(pl, need, kind)
		if j >= 0:
			return _p("Arrastra la carne picada a la tortilla.", "drag", _pile(i), Layout.taco_slot(pi, j) + UP)
	# Tortillas.
	for copia: bool in [false, true]:
		var want := need.filter(func(u: Order.Item) -> bool: return (u.tortilla == "con_copia") == copia).size()
		want -= pl.tacos.filter(func(t: Taco) -> bool: return not t.is_filled() and (t.tortilla == "con_copia") == copia).size()
		if want <= 0:
			continue
		var warming := 0
		for i in k.comal.size():
			if k.comal[i].copia != copia or k.comal[i].t >= Kitchen.TORTILLA_BURN:
				continue
			if k.comal[i].t >= Kitchen.TORTILLA_WARM + 0.1:
				return _p("Ya está caliente. Tócala y pasa al plato.", "tap", Layout.comal_slot(i))
			warming += 1
		if warming < want and k.comal.size() < Kitchen.COMAL_SLOTS and int(k.stock.get("tortilla", 0)) > 1:
			if copia:
				return _p("«Con copia» son dos tortillas: sostén el dedo en el montón.", "hold", Layout.STACK + UP)
			return _p("Toca el montón para calentar una tortilla.", "tap", Layout.STACK + UP)
	# Pastor.
	var pastor := _open_taco(pl, need, "pastor") if int(wants.call("pastor")) > 0 and k.trompo.portions > 0 else -1
	if pastor >= 0:
		if k.trompo.front_state() == "dorado":
			return _p("¡Dorado! Desliza el dedo recto hacia abajo por el trompo.", "drag", Layout.TROMPO + Vector3(0, 0.50, 0), Layout.TROMPO + Vector3(0, 0.14, 0))
		if k.trompo.low_flame:
			return _p("Toca la lumbre del trompo para subirla.", "tap", Layout.TROMPO + Vector3(0.11, 0.33, -0.27))
		return _p("Espera a que quede al frente una cara dorada.", "wait", Layout.TROMPO + Vector3(0, 0.35, 0))
	for p in k.pieces:
		var text := "Espera a que la aguja blanca entre en lo verde."
		if p.meat == "tripa":
			text = "Tripa suave: sácala en la franja clara." if _tripa_state(c) == "suave" else "Bien dorada: espera a que truene agudo, en lo verde."
		return _p(text, "wait", Layout.pot_slot(p.slot))
	if not k.comal.is_empty():
		return _p("Espera a que se caliente la tortilla: sale un punto verde.", "wait", Layout.comal_slot(0))
	return {}

## Verdura, salsas y entrega.
static func _finish(k: Kitchen, c: Customer, pi: int, done: Dictionary) -> Dictionary:
	var pl := k.plates[pi]
	for x: String in ["cebolla", "cilantro", "pina"]:
		for i in range(pl.tacos.size() - 1, -1, -1):
			var u: Order.Item = done.get(pl.tacos[i])
			if u == null or x not in u.toppings or x in pl.tacos[i].toppings:
				continue
			var text := "Arrastra %s hasta %s." % [TOPPING[x], "los tacos" if done.size() > 1 else "el taco"]
			if u.toppings.size() == 1 and x == "cebolla":
				text = "Pidió pura cebolla: arrástrala y no toques el cilantro."
			return _p(text, "drag", Layout.BOWLS[x] + UP, Layout.taco_slot(pi, i) + UP)
	for x in c.order.extras:
		if x not in pl.extras:
			return _p("Lleva %s al plato." % EXTRA[x], "drag", Layout.EXTRAS[x] + UP, Layout.PLATES[pi] + UP)
	return _p("Listo. Arrastra el plato hasta el cliente.", "drag", Layout.PLATES[pi] + UP, c)

static func _tripa_state(c: Customer) -> String:
	for u in c.order.pending:
		if u.meat == "tripa":
			return u.state
	return "bien_dorada"

## Tortilla libre para esa carne; primero la que coincide con sencilla o con copia.
static func _open_taco(pl: Plate, need: Array, meat: String) -> int:
	for exact: bool in [true, false]:
		for u: Order.Item in need:
			for j in pl.tacos.size():
				if u.meat == meat and not pl.tacos[j].is_filled() and (pl.tacos[j].tortilla == u.tortilla or not exact):
					return j
	return -1
