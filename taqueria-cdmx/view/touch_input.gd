class_name TouchInput
extends Node
## Traduce dedos en acciones de cocina. Cada dedo lleva su propio gesto, así que se
## puede picar con una mano mientras la otra sostiene la tripa en la pinza.

signal customer_tapped(c: Customer)
signal delivered(c: Customer, result: Dictionary)
signal hint(text: String)

const HOLD_COPIA := 0.32      ## tortilla sostenida = con copia
const HOLD_GRIP := 0.16       ## menos que esto sobre la manteca es solo mover la carne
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
	if shift.level["carnes"].has("pastor"):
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
			if g["chopped"]:
				_chop(i)
			return
	var piece := _piece_at(p)
	if piece != null:
		g["kind"] = "piece"
		g["piece"] = piece
		view.held = piece
		view.held_pos = p + Vector3(0, 0.05, 0)
		return
	for m: String in Layout.TRAYS:
		if absf(p.x - Layout.TRAYS[m].x) < 0.115 and absf(p.z - Layout.TRAYS[m].z) < 0.145:
			if m in shift.level["carnes"]:
				k.drop_meat(m)
			return
	for b: String in Layout.BOWLS:
		if _flat(p, Layout.BOWLS[b]) < 0.095:
			g["kind"] = "topping"
			g["what"] = b
			return
	for x: String in Layout.EXTRAS:
		var at: Vector3 = Layout.EXTRAS[x]
		if _flat(view.touch_to_counter(pos, at.y + 0.05), at) < 0.098:
			g["kind"] = "extra"
			g["what"] = x
			return
	if _flat(p, Layout.STACK) < 0.10:
		g["kind"] = "stack"
		return
	var slot := _tortilla_at(p)
	if slot >= 0:
		g["kind"] = "comal"
		k.plate_tortilla(slot)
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
					k.plate_tortilla(slot)
			"pile":
				var hit := _taco_at(q)
				if hit.x >= 0 and not k.plates[hit.x].tacos[hit.y].is_filled():
					k.serve_pile(g["pile"], k.plates[hit.x].tacos[hit.y])
	match g["kind"]:
		"piece":
			if g["piece"] in k.pieces:
				view.held_pos = p + Vector3(0, 0.05, 0)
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
				elif held >= HOLD_GRIP:
					var target := -1
					for i in Layout.PILES.size():
						if _flat(p, Layout.BLOCK + Layout.PILES[i]) < 0.14:
							target = i
					k.pull(piece, target)
		"pile":
			if trash:
				k.trash_pile(g["pile"])
			elif moved < TAP_SLOP and not g["chopped"]:
				_chop(g["pile"])
		"stack":
			if moved < TAP_SLOP * 2.0:
				k.put_tortilla(held >= HOLD_COPIA)
		"extra":
			var plate := _plate_at(p)
			k.add_extra(plate if plate >= 0 else k.active_plate, g["what"])
		"plate":
			view.drag_plate = -1
			if trash:
				k.trash_plate(g["plate"])
			elif moved > TAP_SLOP:
				var c := customer_at(pos)
				if c != null:
					var res := shift.deliver(g["plate"], c)
					if not res.is_empty():
						delivered.emit(c, res)
		"customer":
			if moved < TAP_SLOP:
				customer_tapped.emit(g["customer"])

func _release_trompo(g: Dictionary, pos: Vector2, held: float, moved: float) -> void:
	var d := pos - (g["start"] as Vector2)
	if g["pina"] and d.y < -18.0 or g["pina"] and moved < TAP_SLOP:
		if not shift.kitchen.flick_pina():
			hint.emit("Primero sirve pastor en la tortilla.")
	elif d.y > 55.0:
		var r := shift.kitchen.slice_trompo(absf(d.y) / maxf(1.0, moved), held)
		if r.get("ok", false):
			Input.vibrate_handheld(18)

# --- Quién está bajo el dedo -----------------------------------------------------

func _piece_at(p: Vector3) -> MeatPiece:
	var best: MeatPiece = null
	var d := 0.105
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
