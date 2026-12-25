class_name Coach
extends RefCounted
## Voz del compadre el primer día. Mira la cocina y dice el siguiente paso;
## a partir del día 2 se calla.

const TOPPING := {"cebolla": "la cebolla", "cilantro": "el cilantro", "pina": "la piña"}
const EXTRA := {"limon": "los limones", "salsa_verde": "la salsa verde", "salsa_roja": "la salsa roja", "salsa_arbol": "la de árbol"}

static func next_step(s: Shift) -> String:
	if int(s.level["dia"]) > 1 or s.served >= 8:
		return ""
	var k := s.kitchen
	for c in s.customers:
		if c.phase == Customer.Phase.PAYING:
			return "Ya terminó de comer. Toca al cliente para cobrarle."
	var c: Customer = null
	for w in s.customers:
		if w.phase == Customer.Phase.WAITING and (c == null or w.patience < c.patience):
			c = w
	if c == null:
		return ""
	var pl := k.plates[k.active_plate]
	var filled := pl.tacos.filter(func(t: Taco) -> bool: return t.is_filled())
	if filled.size() >= c.order.pending.size():
		for t: Taco in filled:
			for u in c.order.pending:
				if u.meat != t.meat:
					continue
				for x in u.toppings:
					if x not in t.toppings:
						return "Pasa el dedo desde %s por encima de los tacos." % TOPPING[x]
		for x in c.order.extras:
			if x not in pl.extras:
				return "Lleva %s al plato." % EXTRA[x]
		return "Listo. Arrastra el plato hasta el cliente."
	var open_taco := pl.first_unfilled()
	for i in k.piles.size():
		if k.piles[i].is_empty():
			continue
		if not k.piles[i].is_chopped(k.chop_bonus()):
			return "Pica con ritmo sobre el tronco: tac, tac, tac."
		if open_taco != null:
			return "Arrastra la carne picada del tronco a la tortilla."
	for p in k.pieces:
		if p.cook >= CookModel.window(p.meat, "jugoso_sellado").x:
			return "¡Ya está! Sostén la carne con el dedo, llévala al tronco y suelta."
	var free := k.piles.all(func(p: ChopPile) -> bool: return p.is_empty())
	if k.pieces.is_empty() and free:
		return "Toca la charola de %s, junto al cazo." % c.order.pending[0].meat
	if open_taco == null:
		for t in k.comal:
			if t.t >= Kitchen.TORTILLA_WARM:
				return "Tortilla caliente: tócala y pasa al plato."
		if k.comal.is_empty():
			return "Con copia: sostén el dedo en el montón de tortillas." if c.order.pending[0].tortilla == "con_copia" else "Toca el montón de tortillas para calentar una."
	return "Espera a que la aguja de la carne entre en lo verde."
