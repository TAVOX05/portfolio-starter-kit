class_name TouchInput
extends Node
## Traduce dedos en acciones de cocina. Cada dedo lleva su propio gesto, así que se
## puede picar con una mano mientras la otra sostiene la tripa en la pinza.

signal customer_tapped(c: Customer)
signal delivered(c: Customer, result: Dictionary)
signal hint(text: String)

const HOLD_COPIA := 0.32      ## tortilla sostenida = con copia
const GRAB_R := 0.15          ## qué tan lejos del pedazo puede caer el dedo
const CHOP_REST := 0.45       ## tras el último machetazo, un toque ya no pica: sirve
const TAP_SLOP := 26.0

var view: PuestoView
var shift: Shift
var enabled := false
var trash_rect := Rect2()
var _fingers := {}
var _clock := 0.0

func _process(dt: float) -> void:
	_clock += dt

func _unhandled_input(e: InputEvent) -> void:
	if shift == null or not enabled:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			if shift.busy > 0.0:
				hint.emit("Traes las manos ocupadas: %d s" % ceili(shift.busy))
				return
			_down(t.index, t.position)
		elif _fingers.has(t.index):
			_up(t.index, t.position)
			_fingers.erase(t.index)
	elif e is InputEventScreenDrag and _fingers.has((e as InputEventScreenDrag).index):
		_move((e as InputEventScreenDrag).index, (e as InputEventScreenDrag).position)

func cancel_all() -> void:
	_fingers.clear()
	view.held = null
	view.drag_plate = -1

func is_dragging() -> bool:
	return _fingers.values().any(func(g: Dictionary) -> bool: return g["kind"] != "" and (g["start"] as Vector2).distance_to(g["last"]) > TAP_SLOP)

func _now() -> float:
	return _clock

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _near_segment(pos: Vector2, a3: Vector3, b3: Vector3, world_r: float) -> bool:
	var a := view.screen(a3)
	var b := view.screen(b3)
	var r := view.screen(a3 + Vector3(world_r, 0, 0)).distance_to(a)
	return pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, a, b)) < r

# --- Presionar -----------------------------------------------------------------

func _down(id: int, pos: Vector2) -> void:
	var k := shift.kitchen
	var p := view.touch_to_counter(pos)
	var g := {"kind": "", "start": pos, "t0": _now(), "last": pos}
	_fingers[id] = g
	if k.pina_flight >= 0.0 and _plate_at(p) >= 0:
		if k.catch_pina():
			hint.emit("¡Cachada!")
		return
	var payer := _payer_at(pos)
	if payer != null and pos.y < 140.0:
		g["kind"] = "customer"
		g["customer"] = payer
		return
	if shift.level["carnes"].has("pastor") and not _is_on_customer(pos):
		if _near_segment(pos, Layout.TROMPO + Vector3(0, 0.12, 0), Layout.TROMPO + Vector3(0, 0.74, 0), 0.17):
			g["kind"] = "trompo"
			g["pina"] = pos.y < view.screen(Layout.TROMPO + Vector3(0, 0.55, 0)).y
			return
		if _near_segment(pos, Layout.TROMPO + Vector3(0.10, 0.15, -0.27), Layout.TROMPO + Vector3(0.12, 0.5, -0.27), 0.10):
			k.trompo.low_flame = not k.trompo.low_flame
			hint.emit("Lumbre del trompo: %s" % ("baja" if k.trompo.low_flame else "alta"))
			return
	if _touch_steamer(pos, p):
		return
	for i in Layout.PILES.size():
		if _flat(p, Layout.BLOCK + Layout.PILES[i]) < 0.105:
			g["kind"] = "pile"
			g["pile"] = i
			g["chopped"] = not k.piles[i].is_empty() and not k.piles[i].is_chopped(k.chop_bonus())
			g["rested"] = k.piles[i].clock - k.piles[i].last_hit > CHOP_REST
			if g["chopped"]:
				_chop(i)
			return
	var piece := _piece_at(p)
	if piece != null:
		g["kind"] = "piece"
		g["piece"] = piece
		view.held = piece
		view.held_pos = Layout.pot_slot(piece.slot)
		return
	for m: String in Layout.TRAYS:
		if absf(p.x - Layout.TRAYS[m].x) < 0.115 and absf(p.z - Layout.TRAYS[m].z) < 0.145:
			if m in shift.level["carnes"]:
				_drop_batch(m)
			return
	for b: String in Layout.BOWLS:
		if _flat(p, Layout.BOWLS[b]) < 0.095:
			g["kind"] = "topping"
			g["what"] = b
			return
	for x: String in Layout.DRINKS:
		if _near_segment(pos, Layout.DRINKS[x] + Vector3(0, 0.03, 0), Layout.DRINKS[x] + Vector3(0, 0.18, 0), 0.066):
			if payer != null and TacoQueue.plate_for_extra(shift, x) < 0:
				break      # nadie espera esa botella: tocó al que va a pagar
			g["kind"] = "extra"
			g["what"] = x
			return
	for x: String in Layout.EXTRAS:
		var at: Vector3 = Layout.EXTRAS[x]
		if _flat(view.touch_to_counter(pos, at.y + 0.05), at) < 0.098:
			if payer != null and TacoQueue.plate_for_extra(shift, x) < 0:
				break
			g["kind"] = "extra"
			g["what"] = x
			return
	if _flat(p, Layout.STACK) < 0.10:
		g["kind"] = "stack"
		return
	var slot := _tortilla_at(p)
	if slot >= 0:
		g["kind"] = "comal"
		_plate_tortilla(slot)
		return
	var plate := _plate_at(p)
	if plate >= 0:
		k.active_plate = plate
		g["kind"] = "plate"
		g["plate"] = plate
		return
	var c := customer_at(pos)
	if c != null:
		g["kind"] = "customer"
		g["customer"] = c

func _touch_steamer(pos: Vector2, _p: Vector3) -> bool:
	var k := shift.kitchen
	if not ("cabeza" in shift.level["carnes"] or "lengua" in shift.level["carnes"]):
		return false
	var top := view.touch_to_counter(pos, Layout.TOP + 0.15)
	if k.vaporera.open:
		if _near_segment(pos, Layout.LID_OPEN + Vector3(-0.1, 0, 0), Layout.LID_OPEN + Vector3(0.1, 0, 0), 0.16):
			k.toggle_lid()
			return true
		if _flat(top, Layout.STEAMER) < 0.22:
			k.steam_take("cabeza" if top.x < Layout.STEAMER.x else "lengua")
			return true
	elif _flat(top, Layout.STEAMER) < 0.24:
		k.toggle_lid()
		return true
	return false

## La tortilla se va sola al plato que la está esperando.
func _plate_tortilla(slot: int) -> void:
	var to := TacoQueue.plate_for_tortilla(shift, shift.kitchen.comal[slot].copia)
	var k := shift.kitchen
	var copia := k.comal[slot].copia
	if to < 0:
		k.plate_tortilla(slot)
		return
	k.active_plate = to
	if k.plates[to].tacos.size() >= Plate.CAPACITY:
		k.drop_unwanted(to, TacoQueue.useful(shift, to))
	k.plate_tortilla(slot)
	# Con la primera se van también las demás que ya estén y que pida ese mismo plato.
	for i in range(k.comal.size() - 1, -1, -1):
		var t := k.comal[i]
		if t.copia == copia and t.t >= Kitchen.TORTILLA_WARM and t.t < Kitchen.TORTILLA_BURN and TacoQueue.plate_for_tortilla(shift, copia) == to:
			k.plate_tortilla(i)

## Un toque echa la tanda que hace falta (hasta 3 raciones); si nadie la pide, una sola.
func _drop_batch(meat: String) -> void:
	var need := int(TacoQueue.to_start(shift, shift.kitchen.plates.size() + 1).get(meat, 0))
	for _i in clampi(need, 1, 3):
		if not shift.kitchen.drop_meat(meat):
			return

## Igual con las tortillas: pone las que faltan de ese tipo.
func _put_tortillas(copia: bool) -> void:
	var k := shift.kitchen
	TacoQueue.assign(shift)
	var need := 0
	for c in TacoQueue.waiting(shift):
		need += TacoQueue.tortillas_left(shift, c, copia)
	for t in k.comal:
		need -= int(t.copia == copia and t.t < Kitchen.TORTILLA_BURN)
	for _i in clampi(need, 1, Kitchen.COMAL_SLOTS):
		if not k.put_tortilla(copia):
			return

func _chop(i: int) -> void:
	var on_beat := shift.kitchen.chop(i)
	view.chop_fx(i)
	Input.vibrate_handheld(14 if on_beat else 5)

# --- Arrastrar -----------------------------------------------------------------

func _move(id: int, pos: Vector2) -> void:
	var g: Dictionary = _fingers[id]
	var k := shift.kitchen
	var p := view.touch_to_counter(pos)
	# Se recorre el trayecto por tramos: un barrido rápido no se salta tacos.
	var from: Vector2 = g["last"]
	var steps := maxi(1, int(from.distance_to(pos) / 22.0))
	for s in range(1, steps + 1):
		var q := view.touch_to_counter(from.lerp(pos, float(s) / steps))
		match g["kind"]:
			"topping":
				_paint_topping(q, g["what"])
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
				if (g["start"] as Vector2).distance_to(pos) > TAP_SLOP or g.get("out", false):
					view.held_pos = p + Vector3(0, 0.10, -0.03)   # se asoma arriba del dedo
				if _flat(p, Layout.POT) > Layout.POT_R and not g.get("out", false):
					# Salió de la manteca: aquí se congela el término.
					g["out"] = true
					g["phase_cook"] = (g["piece"] as MeatPiece).cook
				if g.get("out", false):
					(g["piece"] as MeatPiece).cook = g["phase_cook"]
		"plate":
			if (g["start"] as Vector2).distance_to(pos) > TAP_SLOP:
				view.drag_plate = g["plate"]
				view.drag_plate_pos = p + Vector3(0, 0.07, 0)
	g["last"] = pos

## La verdura cae sobre todo taco que pase bajo el dedo. Es rápido y es peligroso:
## si cruzas uno «sin cebolla», ya lo contaminaste.
func _paint_topping(p: Vector3, what: String) -> void:
	var hit := _taco_at(p)
	if hit.x >= 0 and shift.kitchen.add_topping(hit.x, hit.y, what):
		Input.vibrate_handheld(8)

# --- Soltar --------------------------------------------------------------------

func _up(id: int, pos: Vector2) -> void:
	var g: Dictionary = _fingers[id]
	var k := shift.kitchen
	var p := view.touch_to_counter(pos)
	var held := _now() - float(g["t0"])
	var moved := (g["start"] as Vector2).distance_to(pos)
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
				elif moved < TAP_SLOP:
					_tap_piece(piece)
				elif g.get("out", false) or _flat(p, Layout.POT) > Layout.POT_R:
					_drop_piece(piece, p)
		"pile":
			if trash:
				k.trash_pile(g["pile"])
			elif not g.get("served", false) and moved > TAP_SLOP and _pile_near(p, g["pile"]) >= 0:
				if not k.merge_piles(g["pile"], _pile_near(p, g["pile"])):
					hint.emit("Esas dos carnes no se revuelven.")
			elif not g["chopped"] and not g.get("served", false):
				_serve(g["pile"], -1 if moved < TAP_SLOP else _plate_at(p), moved < TAP_SLOP and not g["rested"])
		"stack":
			if moved < TAP_SLOP * 2.0:
				_put_tortillas(held >= HOLD_COPIA)
		"extra":
			var plate := _plate_at(p)
			if plate < 0:
				plate = TacoQueue.plate_for_extra(shift, g["what"])
			k.add_extra(plate if plate >= 0 else k.active_plate, g["what"])
		"topping":
			if moved < TAP_SLOP:
				_tap_topping(g["what"])
		"plate":
			view.drag_plate = -1
			if trash:
				k.trash_plate(g["plate"])
			elif moved > TAP_SLOP:
				var c := customer_at(pos)
				if c != null:
					_deliver(g["plate"], c)
			elif TacoQueue.is_ready(shift, g["plate"]):
				_deliver(g["plate"], k.plates[g["plate"]].owner)
			elif not k.plates[g["plate"]].tacos.is_empty():
				hint.emit("A ese plato todavía le falta.")
		"customer":
			if moved < TAP_SLOP:
				customer_tapped.emit(g["customer"])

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
	Input.vibrate_handheld(10)

func _pile_near(p: Vector3, not_this: int) -> int:
	for i in Layout.PILES.size():
		if i != not_this and not shift.kitchen.piles[i].is_empty() and _flat(p, Layout.BLOCK + Layout.PILES[i]) < 0.10:
			return i
	return -1

## Un toque basta: si ya está, brinca al tronco; si se pasó, a la basura.
func _tap_piece(piece: MeatPiece) -> void:
	var k := shift.kitchen
	if piece.is_ruined():
		k.trash_piece(piece)
		hint.emit("Se quemó. A la basura." if piece.phase() == "quemada" else "Ya se pasó. A la basura.")
	elif piece.phase() == "a_medias":
		hint.emit("Déjala: le falta poco para dorar.")
	elif piece.cook < CookModel.window(piece.meat, "suave" if piece.meat == "tripa" else "jugoso_sellado").x:
		hint.emit("Todavía le falta.")
	else:
		k.pull(piece, TacoQueue.pile_for(shift, piece.meat, piece.phase()))

## Suelta la carne donde sea fuera del cazo: cae en el montón más cercano que la acepte.
func _drop_piece(piece: MeatPiece, p: Vector3) -> void:
	var to := -1
	var d := 0.17
	for i in Layout.PILES.size():
		var x := _flat(p, Layout.BLOCK + Layout.PILES[i])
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
		Input.vibrate_handheld(10)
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
		if (g["start"] as Vector2).distance_to(g["last"]) <= TAP_SLOP:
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
	elif moved < TAP_SLOP:
		_tap_trompo()
	elif d.y > 55.0:
		var r := shift.kitchen.slice_trompo(absf(d.y) / maxf(1.0, moved), held)
		if r.get("ok", false):
			Input.vibrate_handheld(18)

## Un toque rebana la cara de enfrente si ya doró. El tajo con el dedo sigue sirviendo.
func _tap_trompo() -> void:
	var k := shift.kitchen
	match k.trompo.front_state() if k.trompo.portions > 0 else "":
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
				Input.vibrate_handheld(18)

# --- Quién está bajo el dedo -----------------------------------------------------

func _piece_at(p: Vector3) -> MeatPiece:
	var best: MeatPiece = null
	var d := GRAB_R
	if _flat(p, Layout.POT) > Layout.POT_R + 0.01:
		return null
	for m in shift.kitchen.pieces:
		var x := _flat(p, Layout.pot_slot(m.slot))
		if x < d and m != view.held:
			d = x
			best = m
	return best

func _tortilla_at(p: Vector3) -> int:
	for i in shift.kitchen.comal.size():
		if _flat(p, Layout.comal_slot(i)) < 0.068:
			return i
	return -1

func _plate_at(p: Vector3) -> int:
	for i in shift.kitchen.plates.size():
		var c: Vector3 = Layout.PLATES[i]
		if absf(p.x - c.x) < 0.175 and absf(p.z - c.z) < 0.15:
			return i
	return -1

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

func _payer_at(pos: Vector2) -> Customer:
	var c := customer_at(pos)
	return c if c != null and c.phase == Customer.Phase.PAYING and absf(pos.x - view.customer_screen(c).x) < 120.0 else null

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
