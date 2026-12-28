class_name Coach
extends RefCounted
## El compadre. Mira la cocina y a toda la fila, y dice qué sigue: el punto 1 es lo que
## toca ahorita, el 2 y el 3 lo que viene. Todo lo que señala se hace con un toque.
##
## Un paso es {text, kind, at, to}: kind = tap | chop | drag | wait; `at` y `to`
## son un punto del mostrador (Vector3), un Customer o "basura".

const TOPPING := {"cebolla": "Toca la cebolla: cae sola donde la pidieron.", "cilantro": "Toca el cilantro: cae solo donde lo pidieron.", "pina": "Toca la piña: cae sola donde la pidieron."}
const EXTRA := {"limon": "Toca los limones y van al plato.", "salsa_verde": "Toca la salsa verde y va al plato.", "salsa_roja": "Toca la salsa roja y va al plato.", "salsa_arbol": "Toca la salsa de árbol y va al plato."}
const UP := Vector3(0, 0.05, 0)

## La ayuda va prendida mientras el jugador quiera; sin ella solo sale en la práctica y
## cuando piden una carne que nunca ha preparado.
static func is_on(s: Shift) -> bool:
	return s is Practice or s.career.help or is_lesson(s)

static func is_lesson(s: Shift) -> bool:
	return s is Practice or TacoQueue.waiting(s).any(func(c: Customer) -> bool:
		return c.order.pending.any(func(u: Order.Item) -> bool: return u.meat not in s.career.learned))

static func step(s: Shift) -> Dictionary:
	var all := steps(s)
	return all[0] if not all.is_empty() else {}

static func steps(s: Shift, limit := 3) -> Array[Dictionary]:
	TacoQueue.hold(true)
	var out := _steps(s, limit)
	TacoQueue.hold(false)
	return out

static func _steps(s: Shift, limit: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_on(s) or s.event != "" or s.busy > 0.0 or not s.kitchen.gas_on:
		return out
	TacoQueue.assign(s)
	for p: Dictionary in _hot(s) + _plates(s) + _block(s) + _start(s):
		if not out.any(func(o: Dictionary) -> bool: return is_same(o["at"], p["at"]) or o["at"] is Vector3 and p["at"] is Vector3 and o["at"].is_equal_approx(p["at"])):
			out.append(p)
		if out.size() >= limit:
			break
	if out.is_empty():
		out = _wait(s)
	return out

static func _p(text: String, kind: String, at: Variant, to: Variant = null) -> Dictionary:
	return {"text": Idioma.t(text), "kind": kind, "at": at, "to": to}

static func _pile(i: int) -> Vector3:
	return Layout.BLOCK + Layout.PILES[i]

## Lo que se pasa si no lo haces ya: piña en el aire, carne en su punto, pastor dorado.
static func _hot(s: Shift) -> Array:
	var k := s.kitchen
	var out := []
	if k.pina_flight >= 0.0:
		return [_p("¡Ahí viene! Toca el plato para cacharla.", "tap", Layout.PLATES[k.active_plate] + UP)]
	for i in k.comal.size():
		if k.is_burnt(k.comal[i]):
			out.append(_p("Esa tortilla ya se quemó. Tócala para tirarla.", "tap", Layout.comal_slot(i)))
			break
	for i in k.comal.size():               # antes que nada: se está pasando y alguien la pidió
		var t := k.comal[i]
		var g := Punto.green(k.tortilla_window())
		if not k.is_burnt(t) and t.t > (k.ripe_from(k.tortilla_window()) if k.perfect > 0.0 else lerpf(g.x, g.y, 0.4)) and TacoQueue.plate_for_tortilla(s, t.copia) >= 0:
			out.push_front(_p("¡Tortilla en su punto! Tócala y pasa al plato." if t.t < g.y else "¡La tortilla se está pasando! Tócala ya.", "tap", Layout.comal_slot(i)))
			break
	var goal := TacoQueue.tripa_goal(s)
	for p in k.pieces:
		var at := Layout.pot_slot(p.slot)
		if p.is_ruined():
			out.append(_p("Esa ya se pasó. Tócala para tirarla.", "tap", at))
		elif p.is_ready(goal) and p.cook >= k.ripe_from(p.window(goal)) and TacoQueue.pile_for(s, p.meat, p.phase()) >= 0:
			if p.punto() == Punto.ROJO:
				out.push_front(_p("¡Se está pasando! Toca la carne ya.", "tap", at))
				continue
			out.append(_p("¡En su punto! Toca la carne y pasa al tronco." if p.meat != "tripa" else ("¡Ya está suave! Toca la carne y pasa al tronco." if p.phase() == "suave" else "¡Ya doró! Toca la carne y pasa al tronco."), "tap", at))
	if TacoQueue.wanted_taco(s, "pastor", "dorado") != null and k.trompo.front_state() == "dorado":
		out.append(_p("¡Dorado! Toca el trompo y cae en la tortilla.", "tap", Layout.TROMPO + Vector3(0, 0.30, 0)))
	elif TacoQueue.wanted_taco(s, "pastor", "dorado") != null and k.trompo.front_state() == "quemada":
		out.append(_p("Esa cara se quemó. Toca el trompo para quitarla.", "tap", Layout.TROMPO + Vector3(0, 0.30, 0)))
	return out

## Platos que ya tienen su carne: verdura, salsas, refresco y a entregar.
static func _plates(s: Shift) -> Array:
	var out := []
	for c in TacoQueue.waiting(s):
		var pi := TacoQueue.plate_of(s, c)
		if pi < 0 or c.order.pending.is_empty() or not TacoQueue.unserved(s, c).is_empty():
			continue
		if TacoQueue.is_ready(s, pi):
			out.push_front(_p("¡Listo! Toca el plato y se entrega.", "tap", Layout.PLATES[pi] + UP))
			continue
		var m := TacoQueue.matched(c, s.kitchen.plates[pi])
		for x: String in TOPPING:
			if m.keys().any(func(t: Taco) -> bool: return x in m[t].toppings and x not in t.toppings):
				out.append(_p(TOPPING[x], "tap", Layout.BOWLS[x] + UP))
		for x in TacoQueue.extras_left(s, c):
			out.append(_p(Idioma.t("Pidió refresco de %s. Toca la botella.") % Idioma.t(Db.DRINKS[x]) if x in Db.DRINKS else EXTRA[x], "tap", Layout.extra_at(x)))
	return out

## Servir, picar, juntar y limpiar el tronco.
static func _block(s: Shift) -> Array:
	var k := s.kitchen
	var out := []
	var kinds := {}
	for j in TacoQueue.jobs(s):
		kinds[j["meat"]] = true
	var mix := TacoQueue.wants_mix(s)
	for i in k.piles.size():
		var pile := k.piles[i]
		if pile.is_empty():
			continue
		if not pile.is_good():
			out.append(_p("Esa carne ya no sirve. Tócala para tirarla.", "tap", _pile(i)))
		elif pile.is_chopped(k.chop_bonus()):
			if TacoQueue.wanted_taco(s, pile.kind(), pile.state) != null:
				out.push_front(_p("Toca la carne picada y se sirve en las tortillas.", "tap" if pile.clock - pile.last_hit > TouchInput.CHOP_REST else "wait", _pile(i)))
		elif kinds.has(pile.kind()) and not (mix and pile.kind() in TacoQueue.FAMILY):
			out.append(_p("Pica con ritmo sobre la carne: tac, tac, tac.", "chop", _pile(i)))
	if mix:
		var su := _pile_of(k, "suadero")
		var lo := _pile_of(k, "longaniza")
		if su >= 0 and lo >= 0:
			out.append(_p("Campechano: arrastra un montón sobre el otro para revolverlos.", "drag", _pile(lo), _pile(su)))
	if k.piles.all(func(p: ChopPile) -> bool: return not p.is_empty()):
		var trash := TacoQueue.useless_pile(s)
		if trash >= 0:
			out.append(_p("Nadie pidió esa carne y estorba. Arrástrala a la basura.", "drag", _pile(trash), "basura"))
	return out

static func _pile_of(k: Kitchen, kind: String) -> int:
	for i in k.piles.size():
		if k.piles[i].kind() == kind and k.piles[i].is_good():
			return i
	return -1

## Tortillas y carne para los que tienen plato y para el que sigue.
static func _start(s: Shift) -> Array:
	var k := s.kitchen
	var out := []
	var tortilla := []
	for i in k.comal.size():
		var t := k.comal[i]
		if k.tortilla_punto(t) in [Punto.VERDE, Punto.ROJO] and t.t >= k.ripe_from(k.tortilla_window()) and TacoQueue.plate_for_tortilla(s, t.copia) >= 0:
			out.append(_p("¡En su punto! Toca una tortilla y pasan al plato.", "tap", Layout.comal_slot(i)))
	var lacking := TacoQueue.tortillas_short(s)
	if not lacking.is_empty() and k.comal.size() < Kitchen.COMAL_SLOTS:
		tortilla.append(_p("Toca el montón: salen justo las de este pedido." if true not in lacking else "Toca el montón: «con copia» salen dobles.", "tap", Layout.STACK + UP))
	var short := TacoQueue.to_start(s, k.plates.size() + 1)
	var room := k.piles.filter(func(p: ChopPile) -> bool: return p.is_empty()).size()
	var cooking := {}
	for p in k.pieces:
		if TacoQueue.on_block(k, p.meat) == 0:
			cooking[p.meat] = true
	room -= cooking.size()
	var mix := TacoQueue.wants_mix(s)
	for m: String in Kitchen.FRY:
		var n := int(short.get(m, 0))
		if n <= 0 or k.pieces.size() >= k.fry_capacity():
			continue
		if room <= 0 and not cooking.has(m) and TacoQueue.on_block(k, m) == 0 and not (mix and m in TacoQueue.FAMILY):
			continue
		var text := Idioma.t("Toca la charola de %s, junto al cazo.") % Idioma.t(m)
		if mix and m in TacoQueue.FAMILY:
			text = Idioma.t("Campechano: suadero y longaniza por igual. Echa %s.") % Idioma.t(m)
		elif n > 1:
			text = Idioma.t("Faltan %d de %s. Toca la charola y cae la tanda.") % [n, Idioma.t(m)]
		out.append(_p(text, "tap", Layout.TRAYS[m] + UP))
	var steam := false
	for m: String in ["cabeza", "lengua"]:
		if int(short.get(m, 0)) <= 0 or TacoQueue.pile_for(s, m) < 0:
			continue
		steam = true
		if not k.vaporera.open and not k.vaporera.can_open():
			continue
		if not k.vaporera.open:
			out.append(_p("La cabeza está al vapor. Toca el plástico para destapar." if m == "cabeza" else "La lengua está al vapor. Toca el plástico para destapar.", "tap", Layout.STEAMER + Vector3(0, Layout.STEAM_TOP, 0)))
		else:
			out.append(_p("Toca la cabeza para pasarla al tronco." if m == "cabeza" else "Toca la lengua para pasarla al tronco.", "tap", Layout.STEAMER + Vector3(-0.10 if m == "cabeza" else 0.10, Layout.STEAM_TOP, 0.045)))
	if k.vaporera.open and not steam:
		out.append(_p("Tapa la carne con el plástico, que se va el vapor.", "tap", Layout.LID_OPEN))
	if k.trompo.low_flame and TacoQueue.wanted_taco(s, "pastor", "dorado") != null:
		out.append(_p("Toca la lumbre del trompo para subirla.", "tap", Layout.TROMPO + Vector3(0.11, 0.33, -0.27)))
	return out + tortilla

## No hay nada que tocar: qué estás esperando.
static func _wait(s: Shift) -> Array[Dictionary]:
	var k := s.kitchen
	if TacoQueue.waiting(s).is_empty():
		return []
	for p in k.pieces:
		var text := "Espera el verde: ahí está en su punto."
		var w := p.window(TacoQueue.tripa_goal(s))
		if Punto.of(p.cook, w) == Punto.AMARILLO:
			text = "Amarillo: medio cruda. Ya merito se pone verde."
		elif k.perfect > 0.0:
			text = "Espera la franja brillante: ahí queda perfecta."
		elif p.meat == "tripa":
			text = "Tripa suave: sácala en cuanto se ponga verde." if w.x < 10.0 else "Bien dorada: espera a que truene agudo, en verde."
		return [_p(text, "wait", Layout.pot_slot(p.slot))]
	if TacoQueue.wanted_taco(s, "pastor", "dorado") != null:
		return [_p("Espera a que quede al frente una cara dorada.", "wait", Layout.TROMPO + Vector3(0, 0.35, 0))]
	if not k.comal.is_empty():
		return [_p("Espera a que el aro de la tortilla se ponga verde.", "wait", Layout.comal_slot(0))]
	return []
