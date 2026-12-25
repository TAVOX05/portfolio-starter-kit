class_name Bot
extends RefCounted
## Jugadores artificiales que usan las mismas acciones que los dedos.
##   maestro : ~3 acciones/s, casi no se equivoca y lee la fase de la carne.
##   aprendiz: ~2.2 acciones/s, falla la salida de la tripa y olvida verduras.
##   machacador: toca a lo loco 6 veces por segundo sin mirar.
var kind: String
var shift: Shift
var rng := RandomNumberGenerator.new()
var period := 0.34
var slip := 0.02
var timing := 0.35     ## error típico al soltar, en segundos-lumbre
var _t := 0.0
var trace := false
var _last := ""
var _chop_t := 0.0
var _pull_at := {}

func _init(p_kind: String, p_shift: Shift, seed_value: int) -> void:
	kind = p_kind
	shift = p_shift
	rng.seed = seed_value
	if kind == "aprendiz":
		period = 0.5
		slip = 0.07
		timing = 1.3
	elif kind == "machacador":
		period = 0.16

func tick(dt: float) -> void:
	if shift.busy > 0.0:
		return
	_t += dt
	if _t < period:
		return
	_t = 0.0
	if kind == "machacador":
		_mash()
	else:
		_play()
		if trace:
			print("%.1f  plan=%s fritura=%s montones=%s comal=%d plato=%s" % [shift.time, _last, shift.kitchen.pieces.map(func(p: MeatPiece) -> String: return "%s%d@%.1f" % [p.meat.left(3), p.portions, p.cook]), shift.kitchen.piles.map(func(p: ChopPile) -> String: return "%s%d h%d" % [p.kind().left(4), p.left, p.hits]), shift.kitchen.comal.size(), shift.kitchen.plates[0].tacos.map(func(t: Taco) -> String: return t.meat.left(3) + "+" + str(t.toppings.size()))])

# --- Machacador --------------------------------------------------------------

func _mash() -> void:
	var k := shift.kitchen
	match rng.randi() % 11:
		0: k.drop_meat(Kitchen.FRY[rng.randi() % 3])
		1, 2:
			if not k.pieces.is_empty():
				k.pull(k.pieces[rng.randi() % k.pieces.size()], rng.randi() % 2)
		3: k.chop(rng.randi() % 2)
		4: k.serve_pile(rng.randi() % 2)
		5: k.put_tortilla(rng.randf() < 0.3)
		6:
			if not k.comal.is_empty():
				k.plate_tortilla(rng.randi() % k.comal.size())
		7:
			var p := rng.randi() % k.plates.size()
			for i in k.plates[p].tacos.size():
				k.add_topping(p, i, Taco.TOPPINGS[rng.randi() % 3])
		8:
			if not shift.customers.is_empty():
				shift.deliver(rng.randi() % k.plates.size(), shift.customers[rng.randi() % shift.customers.size()])
		9:
			if not shift.customers.is_empty():
				var c: Customer = shift.customers[rng.randi() % shift.customers.size()]
				if c.bill > 0:
					shift.give_change(c, shift.cash.make_change(shift.change_due(c)))
				else:
					shift.charge(c, 10 * rng.randi_range(2, 20))
		10:
			k.toggle_lid()
			k.slice_trompo(rng.randf(), rng.randf_range(0.05, 0.7))
			shift.event_action("esconder")

# --- Jugador con cabeza --------------------------------------------------------

## Piensa como taquero: la lumbre trabaja para toda la barra, un plato por cliente.
func _play() -> void:
	var k := shift.kitchen
	if (shift.event != "" and shift.event != "cambio_pedido") or not k.gas_on:
		shift.event_action("mochada")
		return
	if _rescue_meat() or _collect() or _mind_trompo():
		return
	for w in shift.customers:
		if shift.say_sold_out(w) > 0:
			return
	_assign_plates()
	for i in k.plates.size():
		if _owner.has(i) and _finish_plate(i, _owner[i]):
			return
	if _start_meat() or _chop():
		return
	for i in k.plates.size():
		if _owner.has(i) and _tortillas(i, _owner[i]):
			return
	if k.vaporera.open:
		k.toggle_lid()

## Lumbre alta solo mientras hay pedido al pastor; lo quemado se limpia.
func _mind_trompo() -> bool:
	var k := shift.kitchen
	if k.trompo.portions <= 0:
		return false
	var wanted := _all_pending().any(func(u: Order.Item) -> bool: return u.meat == "pastor")
	var ready := 0
	for f in k.trompo.faces:
		ready += int(f >= 0.6)
	var low := ready >= (9 if wanted else 7)
	if k.trompo.low_flame != low and kind == "maestro":
		k.trompo.low_flame = low
		return true
	if k.trompo.front_state() == "quemada" and k.plates.all(func(p: Plate) -> bool: return p.first_unfilled() == null):
		return k.slice_trompo(1.0, 0.2)["ok"]
	return false

var _owner := {}

func _assign_plates() -> void:
	for i in shift.kitchen.plates.size():
		var c: Customer = _owner.get(i)
		if c != null and (c.phase != Customer.Phase.WAITING or c not in shift.customers):
			_owner.erase(i)
			c = null
		if c == null:
			for w in shift.customers:
				if w.phase == Customer.Phase.WAITING and w not in _owner.values() and (c == null or w.patience < c.patience):
					c = w
			if c != null:
				_owner[i] = c

## Match taco servido -> renglón del pedido. Lo que nadie pidió queda en null.
func _match(c: Customer, plate: Plate) -> Dictionary:
	var left := c.order.pending.duplicate()
	var out := {}
	for t in plate.tacos:
		for want_exact: bool in [true, false]:
			for u: Order.Item in left:
				if not out.has(t) and t.meat == u.meat and (t.state == u.state or not want_exact) and (t.tortilla == u.tortilla or not want_exact):
					out[t] = u
			if out.has(t):
				left.erase(out[t])
				break
	return out

func _missing(c: Customer, plate: Plate) -> Array:
	var used := _match(c, plate).values()
	return c.order.pending.filter(func(u: Order.Item) -> bool: return u not in used).slice(0, Plate.CAPACITY - used.size())

func _finish_plate(pi: int, c: Customer) -> bool:
	var k := shift.kitchen
	var plate := k.plates[pi]
	k.active_plate = pi
	var miss := _missing(c, plate)
	if miss.is_empty() and not plate.tacos.is_empty():
		if _dress(pi, c):
			return true
		for e in c.order.extras:
			if e not in plate.extras:
				k.add_extra(pi, e)
				return true
		shift.deliver(pi, c)
		return true
	for i in k.piles.size():
		var pile := k.piles[i]
		if not pile.is_chopped(k.chop_bonus()) or pile.is_cold() or pile.state not in ChopPile.GOOD_STATES:
			continue
		var any := false
		for u: Order.Item in miss:
			if u.meat != pile.kind() or (u.meat == "tripa" and u.state != pile.state):
				continue
			var t := _open_taco(plate, u.tortilla)
			if t != null and k.serve_pile(i, t):
				any = true
		if any:
			return true
	for u: Order.Item in miss:
		var t := _open_taco(plate, u.tortilla)
		if u.meat == "pastor" and t != null and k.trompo.front_state() == "dorado":
			return k.slice_trompo(1.0 if rng.randf() > slip else 0.5, 0.2, t)["ok"]
	return false

static func _open_taco(plate: Plate, tortilla: String) -> Taco:
	for t in plate.tacos:
		if not t.is_filled() and t.tortilla == tortilla:
			return t
	return null

func _tortillas(pi: int, c: Customer) -> bool:
	var k := shift.kitchen
	var plate := k.plates[pi]
	k.active_plate = pi
	for kind_t: String in ["sencilla", "con_copia"]:
		var need := _missing(c, plate).filter(func(u: Order.Item) -> bool: return u.tortilla == kind_t).size()
		need -= plate.tacos.filter(func(t: Taco) -> bool: return not t.is_filled() and t.tortilla == kind_t).size()
		if need <= 0:
			continue
		var swept := 0
		var warming := 0
		for i in range(k.comal.size() - 1, -1, -1):
			if k.comal[i].copia != (kind_t == "con_copia"):
				continue
			if k.comal[i].t >= Kitchen.TORTILLA_WARM + 0.2 and k.comal[i].t < Kitchen.TORTILLA_BURN and swept < need:
				if k.plate_tortilla(i):
					swept += 1
			else:
				warming += 1
		if swept > 0:
			return true
		if warming < need and k.put_tortilla(kind_t == "con_copia"):
			return true
	return false

func _dress(pi: int, c: Customer) -> bool:
	# Un barrido con el dedo cubre todos los tacos que piden esa verdura.
	var done := ""
	var pairs := _match(c, shift.kitchen.plates[pi])
	for t: Taco in pairs:
		for x: String in pairs[t].toppings:
			if x in t.toppings or t.has_meta("olvido_" + x) or (done != "" and done != x):
				continue
			if rng.randf() < slip:
				t.set_meta("olvido_" + x, true)
				continue
			t.add_topping(x)
			done = x
	return done != ""

## Saca de la manteca lo que ya está en su punto y lo manda al montón de su encargo.
func _rescue_meat() -> bool:
	var k := shift.kitchen
	for p: MeatPiece in k.pieces:
		if not _pull_at.has(p):
			var job: String = p.get_meta("job", p.meat)
			var w := CookModel.window(p.meat, job.get_slice("|", 1) if "|" in job else "jugoso_sellado")
			_pull_at[p] = lerpf(w.x, w.y, 0.35) + rng.randfn(0.0, timing)
		if p.cook < _pull_at[p]:
			continue
		if p.phase() == "quemada":
			k.trash_piece(p)
			return true
		var job: String = p.get_meta("job", p.meat)
		var to := -1
		for i in k.piles.size():
			if not k.piles[i].is_empty() and k.piles[i].get_meta("job", "") == job:
				to = i
		for i in k.piles.size():
			if to < 0 and k.piles[i].is_empty():
				to = i
		if to >= 0 and k.pull(p, to):
			k.piles[to].set_meta("job", job)
			_pull_at.erase(p)
			return true
	return false

func _collect() -> bool:
	for c in shift.customers:
		if c.phase != Customer.Phase.PAYING:
			continue
		if c.bill == 0:
			shift.charge(c, c.due - (10 if rng.randf() < slip else 0))
		else:
			var ch := shift.cash.make_change(shift.change_due(c))
			if ch.has("imposible"):
				shift.fetch_change()
			else:
				shift.give_change(c, ch)
		_t = -0.8
		return true
	return false

static func _job(u: Order.Item) -> String:
	return "tripa|" + u.state if u.meat == "tripa" else u.meat

## Encargos en curso: a lo mucho uno por montón del tronco.
func _start_meat() -> bool:
	var k := shift.kitchen
	var demand := {}
	for c: Customer in _owner.values():
		for u in c.order.pending:
			demand[_job(u)] = 0
	for u: Order.Item in _all_pending():
		demand[_job(u)] = int(demand.get(_job(u), 0)) + 1
	var supply := {}
	var active := {}
	for p in k.pieces:
		var j: String = p.get_meta("job", p.meat)
		supply[j] = int(supply.get(j, 0)) + p.portions
		active[j] = true
	for pile in k.piles:
		if not pile.is_empty():
			var j: String = pile.get_meta("job", pile.kind())
			supply[j] = int(supply.get(j, 0)) + pile.left
			active[j] = true
	for pl in k.plates:
		for t in pl.tacos:
			if t.is_filled():
				var j := "tripa|" + t.state if t.meat == "tripa" else t.meat
				supply[j] = int(supply.get(j, 0)) + 1
	for j: String in demand:
		var meat := j.get_slice("|", 0)
		if meat == "pastor" or int(demand[j]) - int(supply.get(j, 0)) <= 0:
			continue
		if not active.has(j) and active.size() >= k.piles.size():
			_drop_useless_pile(demand)
			continue
		if meat in ["cabeza", "lengua"]:
			if int(k.stock.get(meat, 0)) <= 0:
				continue
			if not k.vaporera.open:
				k.toggle_lid()
				return true
			var i := k.best_pile(meat)
			if i >= 0 and k.steam_take(meat):
				k.piles[i].set_meta("job", j)
				return true
			continue
		if meat == "campechano":
			meat = "suadero" if _tagged("suadero", j) <= _tagged("longaniza", j) else "longaniza"
		if int(k.stock.get(meat, 0)) <= 0 or _fresh_other(meat, j):
			continue
		if k.drop_meat(meat):
			# Oficio: ya que prendes la tanda, échale para el que sigue.
			if kind == "maestro" and "|" not in j and j != "campechano" and shift.is_open() and int(demand[j]) < 2:
				k.drop_meat(meat)
			for p in k.pieces:
				if p.meat == meat and not p.has_meta("job"):
					p.set_meta("job", j)
			return true
	return false

func _tagged(meat: String, job: String) -> int:
	var n := 0
	for p in shift.kitchen.pieces:
		if p.meat == meat and p.get_meta("job", "") == job:
			n += p.portions
	for pile in shift.kitchen.piles:
		if not pile.is_empty() and pile.get_meta("job", "") == job and pile.portions.has(meat) and not pile.is_mixed():
			n += pile.left
	return n

func _fresh_other(meat: String, job: String) -> bool:
	return shift.kitchen.pieces.any(func(p: MeatPiece) -> bool:
		return p.meat == meat and p.age < 1.2 and p.get_meta("job", "") != job)

func _drop_useless_pile(demand: Dictionary) -> void:
	for i in shift.kitchen.piles.size():
		var pile := shift.kitchen.piles[i]
		if not pile.is_empty() and int(demand.get(pile.get_meta("job", ""), 0)) == 0:
			shift.kitchen.trash_pile(i)

func _chop() -> bool:
	var k := shift.kitchen
	for i in k.piles.size():
		var pile := k.piles[i]
		if pile.is_empty():
			continue
		if pile.is_cold() or pile.state not in ChopPile.GOOD_STATES:
			k.trash_pile(i)
			return true
		if not pile.is_chopped(k.chop_bonus()):
			# Espera a la otra mitad del campechano si viene en camino.
			if pile.get_meta("job", "") == "campechano" and not pile.is_mixed():
				if k.pieces.any(func(p: MeatPiece) -> bool: return p.get_meta("job", "") == "campechano"):
					continue
			k.chop(i)
			_t = period - 0.25   # el machete va más rápido que las decisiones
			return true
	return false

func _all_pending() -> Array:
	var out: Array = []
	for c in shift.customers:
		if c.phase == Customer.Phase.WAITING:
			out.append_array(c.order.pending)
	return out

func _plated(meat: String) -> int:
	var n := 0
	for p in shift.kitchen.plates:
		n += p.tacos.filter(func(t: Taco) -> bool: return t.meat == meat).size()
	return n

