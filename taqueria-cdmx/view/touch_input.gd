class_name TouchInput
extends Node
## Traduce dedos en acciones de cocina. Cada dedo lleva su propio gesto, así que se
## puede picar con una mano mientras la otra sostiene la tripa en la pinza.

signal customer_tapped(c: Customer)
signal delivered(c: Customer, result: Dictionary)
signal hint(text: String)
signal pressed(at: Vector2, size: float)      ## qué agarró el dedo, para que la pantalla responda

## Cada cosa del puesto ocupa en pantalla lo que se ve de ella. El dedo agarra la más cercana, aunque
## caiga afuera: así las zonas crecen hasta la mitad del hueco con la vecina y nunca se enciman.
const REACH := 46.0           ## hasta dónde alcanza el dedo desde la orilla (~4.5 mm en un teléfono)
const REACH_HOME := 130.0     ## dentro del cazo, del comal o del tronco se agarra lo más cercano
const LIKELY := 16.0          ## ventaja de lo que ya toca hacer cuando el dedo cae en medio
const CHOP_REST := 0.45       ## tras el último machetazo, un toque ya no pica: sirve
const TAP_SLOP := 42.0        ## el pulgar rueda: hasta aquí sigue siendo un toque
const FLICK := 105.0          ## y si fue rápido, hasta acá
const FLICK_TIME := 0.32

var view: PuestoView
var shift: Shift
var enabled := false
var trash_rect := Rect2()
var favor: Array[Vector2] = []     ## puntos de pantalla que el compadre está señalando
var _fingers := {}
var _clock := 0.0

func _process(dt: float) -> void:
	_clock += dt

func _unhandled_input(e: InputEvent) -> void:
	if shift == null or not enabled:
		return
	if shift.chase != null:                 # con el perro enfrente, tocar es aventar agua
		if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
			shift.chase.throw_at(view.dog_scene.aim((e as InputEventScreenTouch).position))
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			if shift.busy > 0.0:
				hint.emit("Traes las manos ocupadas: %d s" % ceili(shift.busy))
				return
			_down(t.index, t.position)
		elif _fingers.has(t.index):
			if t.canceled:                      # el sistema se llevó el dedo: no se suelta nada
				_let_go(t.index)
			else:
				_up(t.index, t.position)
			_fingers.erase(t.index)
	elif e is InputEventScreenDrag and _fingers.has((e as InputEventScreenDrag).index):
		_move((e as InputEventScreenDrag).index, (e as InputEventScreenDrag).position)

func cancel_all() -> void:
	_fingers.clear()
	view.held = null
	view.drag_plate = -1

func is_dragging() -> bool:
	return _fingers.values().any(func(g: Dictionary) -> bool: return g["kind"] != "" and _is_drag(g, g["last"]))

func _now() -> float:
	return _clock

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# --- Qué hay bajo el dedo --------------------------------------------------------

## Distancia en pixeles del dedo a la orilla de algo redondo de radios `r` (metros en x, z).
## Adentro sale negativa: entre dos cosas encimadas gana la que tenga el centro más cerca.
func _round(pos: Vector2, at: Vector3, r: Vector2) -> float:
	var c := view.screen(at)
	var px := Vector2(view.screen(at + Vector3(r.x, 0, 0)).distance_to(c), view.screen(at + Vector3(0, 0, r.y)).distance_to(c))
	var d := pos - c
	var n := (d / px).length()
	return (n - 1.0) * 20.0 if n <= 1.0 else d.length() * (1.0 - 1.0 / n)

func _square(pos: Vector2, at: Vector3, r: Vector2) -> float:
	var c := view.screen(at)
	var px := Vector2(view.screen(at + Vector3(r.x, 0, 0)).distance_to(c), view.screen(at + Vector3(0, 0, r.y)).distance_to(c))
	var d := (pos - c).abs() - px
	if d.x <= 0.0 and d.y <= 0.0:
		return maxf(d.x / px.x, d.y / px.y) * 20.0
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length()

func _bar(pos: Vector2, a3: Vector3, b3: Vector3, r: float) -> float:
	var a := view.screen(a3)
	var px := view.screen(a3 + Vector3(r, 0, 0)).distance_to(a)
	var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, a, view.screen(b3)))
	return (d / px - 1.0) * 20.0 if d <= px else d - px

## Todo lo que se puede tocar ahorita: {kind, what, at, d, reach}.
func targets(pos: Vector2) -> Array[Dictionary]:
	var k := shift.kitchen
	var sells: Array = shift.level["carnes"]
	var out: Array[Dictionary] = []
	var add := func(kind: String, what: Variant, at: Vector3, d: float, reach := REACH) -> void:
		out.append({"kind": kind, "what": what, "at": at, "d": d, "reach": reach})
	if "pastor" in sells and not _is_on_customer(pos):
		add.call("trompo", null, Layout.TROMPO + Vector3(0, 0.35, 0), _bar(pos, Layout.TROMPO + Vector3(0, 0.12, 0), Layout.TROMPO + Vector3(0, 0.74, 0), 0.165), 24.0)
		add.call("lumbre", null, Layout.TROMPO + Vector3(0.11, 0.33, -0.27), _bar(pos, Layout.TROMPO + Vector3(0.15, 0.18, -0.27), Layout.TROMPO + Vector3(0.15, 0.48, -0.27), 0.05), 12.0)
	if "cabeza" in sells or "lengua" in sells:
		var top := Layout.STEAMER + Vector3(0, Layout.STEAM_TOP, 0)
		if not k.vaporera.open:
			add.call("plastico", null, top, _square(pos, top, Vector2(0.20, 0.165)))
		else:
			add.call("plastico", null, Layout.LID_OPEN, _square(pos, Layout.LID_OPEN, Vector2(0.20, 0.09)))
			var both := "cabeza" in sells and "lengua" in sells
			for m: String in ["cabeza", "lengua"]:
				if m in sells:
					var at := top + Vector3(0.0 if not both else (-0.10 if m == "cabeza" else 0.10), 0, 0.045)
					add.call("vapor", m, at, _square(pos, at, Vector2(0.10 if both else 0.20, 0.11)))
	var on_block := _round(pos, Layout.BLOCK + Vector3(0, 0.118, 0), Vector2.ONE * Layout.BLOCK_R) < 0.0
	for i in k.piles.size():
		if not k.piles[i].is_empty():
			var at: Vector3 = Layout.BLOCK + Layout.PILES[i]
			var busy := k.piles[i].hits > 0 and k.piles[i].clock - k.piles[i].last_hit < 0.7      # picando de corrido no se brinca al de junto
			add.call("pile", i, at, _round(pos, at, Vector2(0.085, 0.085)) - (30.0 if busy else 0.0), REACH_HOME if on_block else REACH)
	var on_pot := _round(pos, Layout.POT + Vector3(0, 0.057, 0), Vector2.ONE * Layout.POT_R) < 0.0
	for p in k.pieces:
		if p != view.held:
			var at := Layout.pot_slot(p.slot)
			var ripe := p.is_ready(TacoQueue.tripa_goal(shift)) or p.is_ruined()
			add.call("piece", p, at, _round(pos, at, Vector2(0.085, 0.085)) - (LIKELY if ripe else 0.0), REACH_HOME if on_pot else REACH)
	for m: String in Layout.TRAYS:
		if m not in sells:
			continue
		var at: Vector3 = Layout.TRAYS[m] + Vector3(0, 0.03, 0)
		add.call("tray", m, at, _square(pos, at, Vector2(0.092, 0.125)))
	for b: String in Layout.BOWLS:
		if b != "pina" or "pastor" in sells:
			var at: Vector3 = Layout.BOWLS[b] + Vector3(0, 0.05, 0)
			add.call("topping", b, at, _round(pos, at, Vector2.ONE * 0.084))
	for x: String in Layout.DRINKS if shift.level["refrescos"] else {}:
		add.call("extra", x, Layout.extra_at(x), _bar(pos, Layout.DRINKS[x] + Vector3(0, 0.03, 0), Layout.DRINKS[x] + Vector3(0, 0.20, 0), 0.05))
	for x: String in Layout.EXTRAS:
		add.call("extra", x, Layout.extra_at(x), _round(pos, Layout.extra_at(x), Vector2(0.076, 0.085)))
	add.call("stack", null, Layout.STACK + Vector3(0, 0.045, 0), _round(pos, Layout.STACK + Vector3(0, 0.045, 0), Vector2(0.075, 0.095)))
	var on_comal := _square(pos, Layout.COMAL + Vector3(0, 0.036, 0), Vector2(0.20, 0.15)) < 0.0
	for i in k.comal.size():
		var warm := k.comal[i].t >= Kitchen.TORTILLA_WARM
		add.call("comal", i, Layout.comal_slot(i), _round(pos, Layout.comal_slot(i), Vector2(0.062, 0.062)) - (LIKELY if warm and on_comal else 0.0), REACH_HOME if on_comal else REACH)
	for i in k.plates.size():
		var at: Vector3 = Layout.PLATES[i] + Vector3(0, 0.02, 0)
		add.call("plate", i, at, _round(pos, at, Vector2(0.165, 0.130)))
	for t in out:
		var c := view.screen(t["at"])
		if favor.any(func(f: Vector2) -> bool: return f.distance_to(c) < 34.0):
			t["d"] -= LIKELY
	return out

## Lo que agarra un dedo en ese punto, o {} si no hay nada a su alcance.
func pick(pos: Vector2) -> Dictionary:
	var best := {}
	for t in targets(pos):
		if t["d"] < t["reach"] and (best.is_empty() or t["d"] < best["d"]):
			best = t
	# Los clientes están detrás de la barra: ceden ante lo que hay encima, salvo que el dedo ande lejos.
	if best.is_empty() or best["kind"] == "extra" and best["d"] > 24.0:
		var c := customer_at(pos)
		if c != null:
			return {"kind": "customer", "what": c, "at": null, "d": 0.0}
	return best

# --- Presionar -----------------------------------------------------------------

func _down(id: int, pos: Vector2) -> void:
	var k := shift.kitchen
	var g := {"kind": "", "start": pos, "t0": _now(), "last": pos}
	_fingers[id] = g
	if k.pina_flight >= 0.0 and _plate_at(pos, 90.0) >= 0:
		if k.catch_pina():
			hint.emit("¡Cachada!")
		return
	var t := pick(pos)
	if t.is_empty():
		return
	if t["at"] != null:
		pressed.emit(view.screen(t["at"]), 52.0 if t["kind"] != "plate" else 96.0)
	match t["kind"]:
		"trompo":
			g["kind"] = "trompo"
			g["pina"] = pos.y < view.screen(Layout.TROMPO + Vector3(0, 0.55, 0)).y
		"lumbre":
			k.trompo.low_flame = not k.trompo.low_flame
			hint.emit("Lumbre del trompo: %s" % ("baja" if k.trompo.low_flame else "alta"))
		"plastico":
			k.toggle_lid()
		"vapor":
			k.steam_take(t["what"])
		"pile":
			var i: int = t["what"]
			g["kind"] = "pile"
			g["pile"] = i
			g["chopped"] = not k.piles[i].is_chopped(k.chop_bonus())
			g["rested"] = k.piles[i].clock - k.piles[i].last_hit > CHOP_REST
			if g["chopped"]:
				_chop(i)
		"piece":
			g["kind"] = "piece"
			g["piece"] = t["what"]
			view.held = t["what"]
			view.held_pos = Layout.pot_slot((t["what"] as MeatPiece).slot)
		"tray":
			_drop_batch(t["what"])
		"topping", "extra":
			g["kind"] = t["kind"]
			g["what"] = t["what"]
		"stack":                                # responde al tocar, no al soltar
			_put_tortillas()
		"comal":
			g["kind"] = "comal"
			_tap_tortilla(t["what"])
		"plate":
			k.active_plate = t["what"]
			g["kind"] = "plate"
			g["plate"] = t["what"]
		"customer":
			g["kind"] = "customer"
			g["customer"] = t["what"]
	if g["kind"] != "pile":
		Ajustes.buzz(8)

## Si la que tocaste sigue fría se va la que esté mejor; si ninguna está, se quedan todas calentando.
func _tap_tortilla(slot: int) -> void:
	var k := shift.kitchen
	if k.comal[slot].t < Kitchen.TORTILLA_WARM:
		var warm := range(k.comal.size()).filter(func(i: int) -> bool: return k.comal[i].t >= Kitchen.TORTILLA_WARM and not k.is_burnt(k.comal[i]))
		if warm.is_empty():
			hint.emit("Todavía está fría. Espera a que el aro se ponga verde.")
			return
		warm.sort_custom(func(a: int, b: int) -> bool: return absi(k.tortilla_punto(k.comal[a]) - Punto.VERDE) < absi(k.tortilla_punto(k.comal[b]) - Punto.VERDE))
		slot = warm[0]
	_plate_tortilla(slot)

## La tortilla se va sola al plato que la está esperando.
func _plate_tortilla(slot: int) -> void:
	var k := shift.kitchen
	if k.is_burnt(k.comal[slot]):
		k.trash_burnt()
		Sfx.play("whoosh", -8.0)
		return
	var to := TacoQueue.plate_for_tortilla(shift, k.comal[slot].copia)
	if to < 0:
		k.plate_tortilla(slot)
		return
	k.active_plate = to
	if k.plates[to].tacos.size() >= Plate.CAPACITY:
		k.drop_unwanted(to, TacoQueue.useful(shift, to))
	var level := k.tortilla_punto(k.comal[slot])
	if not k.plate_tortilla(slot):
		return
	# Con la primera se van también las demás que ya estén y que pida ese mismo plato. Las que van
	# en amarillo se quedan otro ratito, a menos que así las quieras.
	for i in range(k.comal.size() - 1, -1, -1):
		var t := k.comal[i]
		var ready := k.tortilla_punto(t) in ([Punto.VERDE, Punto.ROJO] if level != Punto.AMARILLO else [Punto.AMARILLO, Punto.VERDE, Punto.ROJO])
		if ready and TacoQueue.plate_for_tortilla(shift, t.copia) == to:
			k.plate_tortilla(i)

## Un toque echa la tanda que hace falta (hasta 3 raciones); si nadie la pide, una sola.
func _drop_batch(meat: String) -> void:
	var need := int(TacoQueue.to_start(shift, shift.kitchen.plates.size() + 1).get(meat, 0))
	for _i in clampi(need, 1, 3):
		if not shift.kitchen.drop_meat(meat):
			return

## Con las tortillas, ni una de más: las que lleva el pedido que sigue y ya.
func _put_tortillas() -> void:
	if shift.warm_tortillas() > 0:
		return
	hint.emit("Ya no caben en el comal." if shift.kitchen.comal.size() >= Kitchen.COMAL_SLOTS else "Ya están las tortillas que pidieron.")

func _chop(i: int) -> void:
	var on_beat := shift.kitchen.chop(i)
	view.chop_fx(i)
	Ajustes.buzz(14 if on_beat else 5)

# --- Arrastrar -----------------------------------------------------------------

func _move(id: int, pos: Vector2) -> void:
	var g: Dictionary = _fingers[id]
	var k := shift.kitchen
	var p := view.touch_to_counter(pos)
	# Se recorre el trayecto por tramos: un barrido rápido no se salta tacos.
	var from: Vector2 = g["last"]
	var steps := maxi(1, int(from.distance_to(pos) / 22.0))
	for s in range(1, steps + 1):
		if not _is_drag(g, pos):              # todavía es un toque: ni pinta ni sirve por accidente
			break
		var q := view.touch_to_counter(from.lerp(pos, float(s) / steps))
		match g["kind"]:
			"topping":
				g["painted"] = _paint_topping(q, g["what"]) or g.get("painted", false)
			"comal":
				var slot := _tortilla_at(q)
				if slot >= 0 and k.comal[slot].t >= Kitchen.TORTILLA_WARM:
					_plate_tortilla(slot)
			"pile":
				var hit := _taco_at(q)
				if hit.x >= 0 and not k.plates[hit.x].tacos[hit.y].is_filled():
					if k.serve_pile(g["pile"], k.plates[hit.x].tacos[hit.y]):
						g["served"] = true
	match g["kind"]:
		"piece":
			if g["piece"] in k.pieces:
				if _is_drag(g, pos) or g.get("out", false):
					view.held_pos = p + Vector3(0, 0.10, -0.03)   # se asoma arriba del dedo
				if _flat(p, Layout.POT) > Layout.POT_R and not g.get("out", false):
					# Salió de la manteca: aquí se congela el término.
					g["out"] = true
					g["phase_cook"] = (g["piece"] as MeatPiece).cook
				if g.get("out", false):
					(g["piece"] as MeatPiece).cook = g["phase_cook"]
		"plate":
			if _is_drag(g, pos):
				view.drag_plate = g["plate"]
				view.drag_plate_pos = p + Vector3(0, 0.07, 0)
	g["drag"] = _is_drag(g, pos)
	g["last"] = pos

## La verdura cae sobre todo taco que pase bajo el dedo. Es rápido y es peligroso:
## si cruzas uno «sin cebolla», ya lo contaminaste.
func _paint_topping(p: Vector3, what: String) -> bool:
	var hit := _taco_at(p)
	if hit.x >= 0 and shift.kitchen.add_topping(hit.x, hit.y, what):
		Ajustes.buzz(8)
	return hit.x >= 0

static func _is_drag(g: Dictionary, pos: Vector2) -> bool:
	return g.get("drag", false) or (g["start"] as Vector2).distance_to(pos) > TAP_SLOP

# --- Soltar --------------------------------------------------------------------

func _up(id: int, pos: Vector2) -> void:
	var g: Dictionary = _fingers[id]
	var k := shift.kitchen
	var p := view.touch_to_counter(pos)
	var held := _now() - float(g["t0"])
	var moved := (g["start"] as Vector2).distance_to(pos)
	# Un toque que resbaló sigue siendo toque; cada gesto revisa si de veras llegó a otro lado.
	var tapped := moved < TAP_SLOP or moved < FLICK and held < FLICK_TIME
	var trash := trash_rect.has_point(pos)
	match g["kind"]:
		"trompo":
			_release_trompo(g, pos, held, moved)
		"piece":
			view.held = null
			var piece: MeatPiece = g["piece"]
			if piece in k.pieces:
				if trash:
					k.trash_piece(piece)
				elif not tapped and (g.get("out", false) or _flat(p, Layout.POT) > Layout.POT_R):
					_drop_piece(piece, pos)
				else:                       # lo soltó dentro del cazo: también cuenta como toque
					_tap_piece(piece)
		"pile":
			var other := _pile_near(pos, g["pile"])
			if trash:
				k.trash_pile(g["pile"])
			elif not g.get("served", false) and moved > TAP_SLOP and other >= 0:
				if not k.merge_piles(g["pile"], other):
					hint.emit("Esas dos carnes no se revuelven.")
			elif not g["chopped"] and not g.get("served", false):
				_serve(g["pile"], -1 if tapped else _plate_at(pos), tapped and not g["rested"])
		"extra":
			var plate := -1 if tapped else _plate_at(pos)
			if plate < 0:
				plate = TacoQueue.plate_for_extra(shift, g["what"])
			k.add_extra(plate if plate >= 0 else k.active_plate, g["what"])
		"topping":
			if not g.get("painted", false):          # no tocó ningún taco: cae sola donde la pidieron
				_tap_topping(g["what"])
		"plate":
			view.drag_plate = -1
			var c := customer_at(pos)
			if trash:
				k.trash_plate(g["plate"])
			elif not tapped and c != null:
				_deliver(g["plate"], c)
			elif not tapped and moved > FLICK * 1.6:
				pass
			elif TacoQueue.is_ready(shift, g["plate"]):
				_deliver(g["plate"], k.plates[g["plate"]].owner)
			elif not k.plates[g["plate"]].tacos.is_empty():
				hint.emit("A ese plato todavía le falta.")
		"customer":
			if tapped:
				customer_tapped.emit(g["customer"])

## Suelta sin hacer nada: todo se queda donde estaba.
func _let_go(id: int) -> void:
	match _fingers[id]["kind"]:
		"piece":
			view.held = null
		"plate":
			view.drag_plate = -1

func _deliver(plate: int, c: Customer) -> void:
	var keep := TacoQueue.matched(c, shift.kitchen.plates[plate]).keys()
	if not keep.is_empty():
		shift.kitchen.drop_unwanted(plate, keep)
	var res := shift.deliver(plate, c)
	if not res.is_empty():
		delivered.emit(c, res)

## La verdura cae sola en los tacos que la pidieron, y solo en esos.
func _tap_topping(what: String) -> void:
	var to := TacoQueue.topping_targets(shift, what)
	if to.is_empty():
		hint.emit("Nadie espera %s ahorita." % ("piña" if what == "pina" else what))
		return
	for i: int in to[1]:
		shift.kitchen.add_topping(to[0], i, what)
	Ajustes.buzz(10)

func _pile_near(pos: Vector2, not_this: int) -> int:
	var best := -1
	var d := 26.0
	for i in Layout.PILES.size():
		var x := _round(pos, Layout.BLOCK + Layout.PILES[i], Vector2(0.085, 0.085))
		if x < d and (i == not_this or not shift.kitchen.piles[i].is_empty()):
			d = x
			best = i
	return best if best != not_this else -1

## Un toque basta: si ya está, brinca al tronco; si se pasó, a la basura.
func _tap_piece(piece: MeatPiece) -> void:
	var k := shift.kitchen
	if piece.is_ruined():
		k.trash_piece(piece)
		hint.emit("Se quemó. A la basura." if piece.phase() == "quemada" else "Ya se pasó. A la basura.")
	elif piece.phase() == "a_medias":
		hint.emit("Déjala: le falta poco para dorar.")
	elif piece.cook < CookModel.window(piece.meat, "suave" if piece.meat == "tripa" else "jugoso_sellado").x:
		hint.emit("Sigue cruda. Espera a que el aro se ponga verde.")
	else:
		k.pull(piece, TacoQueue.pile_for(shift, piece.meat, piece.phase()))

## Suelta la carne donde sea fuera del cazo: cae en el montón más cercano que la acepte.
func _drop_piece(piece: MeatPiece, pos: Vector2) -> void:
	var to := -1
	var d := REACH_HOME
	for i in Layout.PILES.size():
		var x := _round(pos, Layout.BLOCK + Layout.PILES[i], Vector2(0.085, 0.085))
		if x < d and shift.kitchen.piles[i].accepts(piece.meat):
			d = x
			to = i
	shift.kitchen.pull(piece, to if to >= 0 else TacoQueue.pile_for(shift, piece.meat, piece.phase()))

func _serve(pile_i: int, plate: int, too_soon: bool) -> void:
	var k := shift.kitchen
	var pile := k.piles[pile_i]
	if pile.is_empty() or too_soon:
		return
	if not pile.is_good():
		hint.emit("Ya se enfrió. A la basura." if pile.is_cold() else "Esa carne ya no sirve. A la basura.")
		k.trash_pile(pile_i)
		return
	var taco := TacoQueue.taco_for(shift, pile.kind(), pile.state, plate)
	if taco == null:
		hint.emit("Falta tortilla en el plato.")
	elif k.serve_pile(pile_i, taco):
		Ajustes.buzz(10)
		# Sirve de corrido las tortillas que esperan esta misma carne.
		while pile.is_good():
			taco = TacoQueue.wanted_taco(shift, pile.kind(), pile.state)
			if taco == null or not k.serve_pile(pile_i, taco):
				break

## Lo que trae el dedo y dónde se puede soltar, para que la pantalla lo marque.
func carry() -> Dictionary:
	if shift == null:
		return {}
	var k := shift.kitchen
	for g: Dictionary in _fingers.values():
		if not _is_drag(g, g["last"]):
			continue
		var out := {"pos": g["last"], "text": "", "targets": []}
		match g["kind"]:
			"piece":
				if g["piece"] not in k.pieces:
					continue
				out["text"] = g["piece"].meat
				for i in k.piles.size():
					if k.piles[i].accepts(g["piece"].meat):
						out["targets"].append(Layout.BLOCK + Layout.PILES[i])
			"pile":
				if g["chopped"] or k.piles[g["pile"]].is_empty():
					continue
				out["text"] = k.piles[g["pile"]].kind()
				for pi in k.plates.size():
					for j in k.plates[pi].tacos.size():
						if not k.plates[pi].tacos[j].is_filled():
							out["targets"].append(Layout.taco_slot(pi, j))
			"topping", "extra":
				out["text"] = "refresco de " + String(Db.DRINKS[g["what"]]) if g["what"] in Db.DRINKS else {"pina": "piña", "limon": "limones", "salsa_verde": "salsa verde", "salsa_roja": "salsa roja", "salsa_arbol": "salsa de árbol"}.get(g["what"], g["what"])
			_:
				continue
		return out
	return {}

func _release_trompo(g: Dictionary, pos: Vector2, held: float, moved: float) -> void:
	var d := pos - (g["start"] as Vector2)
	if g["pina"] and d.y < -18.0 or g["pina"] and moved < TAP_SLOP:
		if not shift.kitchen.flick_pina():
			hint.emit("Primero sirve pastor en la tortilla.")
	elif moved < TAP_SLOP or d.y <= 55.0:
		_tap_trompo()
	else:
		var r := shift.kitchen.slice_trompo(absf(d.y) / maxf(1.0, moved), held)
		if r.get("ok", false):
			Ajustes.buzz(18)

## Un toque rebana la cara de enfrente si ya doró. El tajo con el dedo sigue sirviendo.
func _tap_trompo() -> void:
	var k := shift.kitchen
	match k.trompo.front_state():
		"":
			hint.emit("Se acabó el trompo.")
		"crudo":
			hint.emit("Esa cara sigue cruda. Espera a que gire.")
		"quemada":
			k.clean_trompo()
			hint.emit("Se quemó esa cara: fuera.")
		"dorado":
			var taco := TacoQueue.taco_for(shift, "pastor", "dorado")
			if k.slice_trompo(1.0, 0.2, taco).get("ok", false):
				Ajustes.buzz(18)

# --- Quién está bajo el dedo -----------------------------------------------------

func _tortilla_at(p: Vector3) -> int:
	for i in shift.kitchen.comal.size():
		if _flat(p, Layout.comal_slot(i)) < 0.068:
			return i
	return -1

func _plate_at(pos: Vector2, reach := REACH) -> int:
	var best := -1
	for i in shift.kitchen.plates.size():
		var x := _round(pos, Layout.PLATES[i] + Vector3(0, 0.02, 0), Vector2(0.165, 0.130))
		if x < reach:
			reach = x
			best = i
	return best

## (plato, taco) bajo el punto, o (-1, -1).
func _taco_at(p: Vector3) -> Vector2i:
	var best := Vector2i(-1, -1)
	var d := 0.046
	for i in shift.kitchen.plates.size():
		for j in shift.kitchen.plates[i].tacos.size():
			var t := Layout.taco_slot(i, j)
			# Los tacos son angostos y largos; la caja de tacto también.
			var x := Vector2((p.x - t.x) * 1.35, (p.z - t.z) * 0.85).length()
			if x < d:
				d = x
				best = Vector2i(i, j)
	return best

## El cliente de la orilla queda detrás del trompo: gana el que esté más cerca del dedo.
func _is_on_customer(pos: Vector2) -> bool:
	var c := customer_at(pos)
	if c == null:
		return false
	var a := view.screen(Layout.TROMPO + Vector3(0, 0.12, 0))
	var b := view.screen(Layout.TROMPO + Vector3(0, 0.74, 0))
	return absf(pos.x - view.customer_screen(c).x) < pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, a, b))

func customer_at(pos: Vector2) -> Customer:
	if pos.y > view.screen(Vector3(0, 1.08, -0.72)).y:
		return null
	var best: Customer = null
	var d := 175.0
	for c in shift.customers:
		var x := absf(pos.x - view.screen(Vector3(Layout.SEATS[c.seat], 1.2, Layout.SEAT_Z)).x)
		if x < d:
			d = x
			best = c
	return best
