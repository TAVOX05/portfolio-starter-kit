class_name Shift
extends RefCounted
## Un turno completo: llegadas, paciencia, entregas, combo, Fiesta, eventos y estrellas.
## El taco y el refresco cuestan lo que dice la cartulina, siempre. Lo que crece con el combo y la
## Fiesta es la propina, y con la carne y la tortilla en su punto (Punto) crece más y sube la fama. De ahí se descuentan los insumos de lo vendido y lo que se echó a perder:
## lo que queda es la ganancia, y con ella se juntan las estrellas.
## Lo guardado de días anteriores y las estrellas ya ganadas nunca se tocan.

signal customer_arrived(c: Customer)
signal customer_left(c: Customer, happy: bool)
signal spoke(c: Customer, text: String)
signal event_started(id: String)
signal event_ended(id: String, ok: bool)
signal paid(c: Customer, amount: int, cost: float)     ## se cobró una entrega y esto costaron sus insumos
signal tipped(c: Customer, amount: int, tags: Array)   ## propina al bote
signal bonus(amount: int, why: String)                 ## premio por librar un evento
signal charged(amount: float, why: String)             ## la regaste: se descuenta
signal combo_changed(mult: int, up: bool)
signal party_changed(on: bool)
signal star_won(n: int)
signal fame_changed(delta: float, step: int)           ## cuánto se movió la fama; ±1 si pisó un escalón nuevo en este turno

const CLOCKS := {"manana": [8.0, 13.0], "tarde": [14.0, 18.5], "noche": [20.0, 25.0], "antro": [25.0, 28.5]}
const COMBO_STEP := 3            ## pedidos sin fallar para subir un escalón
const COMBO_MAX := 5
const FAST := 0.7                ## entregar con más paciencia que esto es «¡De volada!»
const FAST_TIP := 0.5            ## lo que le suman al combo para la propina: la rapidez, el que sí sabe y la Fiesta
const VIP_TIP := 1.0
const PARTY_TIP := 2.0
const POINT_TIP := Vector2(0.6, 1.4)   ## por cuánto se multiplica la propina: nada en verde, todo en verde
const FAME_STEP := 0.025         ## cada pedido jala la fama este tanto hacia lo bien que salió
const FAME_FAULT := 0.4          ## y si llevaba un error cuenta menos
const PARTY_SEC := 12.0
const EVENT_BONUS := 15
const WALK_OUT := 13             ## cliente que se va enojado
const DOG_CALM := 8.0            ## ni en la Fiesta ni recién acabada llega el perro
const CALM_FULL := 0.85          ## con el medidor así de lleno la Fiesta ya viene: tampoco
const ENCORE_MULT := [1, 2, 3, 4, 5]
const ENCORE_SEC := 40.0
const ENCORE_MAX_LOST := 2
const EAT_SEC := 4.0

var level: Dictionary
var career: Career
var kitchen: Kitchen
var rng := RandomNumberGenerator.new()
var orders: OrderGenerator
var customers: Array[Customer] = []
var time := 0.0
var arrivals_open := true
var next_arrival := 1.0
var taco_sales := 0          ## lo cobrado por tacos y por refrescos, a precio de cartulina
var drink_sales := 0
var prizes := 0              ## premios por librar eventos
var earned: int:
	get: return taco_sales + drink_sales + prizes
var tips := 0                ## el bote: esto es lo que se apuesta en «la última»
var costs := {}              ## insumos de lo vendido, por grupo (Costs.GROUPS)
var streak := 0              ## pedidos seguidos sin fallar
var best_combo := 1
var stars := 0               ## ya ganadas: no se quitan
var party := 0.0             ## qué tan lleno va el medidor de la Fiesta, 0 a 1
var party_left := 0.0
var parties := 0
var served := 0              ## tacos entregados
var drinks_sold := 0
var lost := 0                ## clientes que se fueron enojados
var perfects := 0
var fame := 0.0              ## la del puesto, viva: se guarda al cerrar
var judged := 0              ## tacos entregados que llevan punto, y cuánto iba en verde
var green := 0.0
var spoiled := 0.0           ## insumos que se echaron a perder y clientes que se fueron
var _closed := false
var busy := 0.0              ## te agarró la camioneta: manos ocupadas
var event := ""
var event_left := 0.0
var event_progress := 0
var gas_steps := 0           ## cierra, cambia, prende: lo avanzado no se pierde
var blackout := 0.0
var encore := 0
var encore_left := 0.0
var encore_lost := 0
var jar_broken := false
var chase: DogChase           ## el perro que viene: mientras dura, la cocina se congela
var _spill := 0.0            ## lo que se tiró en este instante: se cobra junto, en un solo letrero
var _spill_why := ""
var _steps_seen: Array[int] = []      ## escalones de fama ya anunciados: en la orilla no se repite
var _calm := 0.0             ## respiro después de la Fiesta
var _mate := ""              ## quien viene acompañado: el siguiente en llegar
var _strays := 1             ## perros de más que atrae la comida tirada
var _schedule: Array = []
var _wet_left := 0.0

func _init(p_career: Career, p_level: Dictionary, seed_value: int) -> void:
	career = p_career
	level = p_career.outfit(p_level)
	fame = career.fame
	_steps_seen.append(Career.fame_level(fame))
	for g: String in Costs.GROUPS:
		costs[g] = 0.0
	rng.seed = seed_value
	orders = OrderGenerator.new(rng)
	kitchen = Kitchen.new(career.effects())
	kitchen.gentle = int(level["dia"]) == 1
	kitchen.tortilla_burn = float(level.get("tortilla_seg", 12.0))
	kitchen.tortilla_burnt.connect(_on_burnt)
	kitchen.wasted.connect(func(_what: String, why: String, cost: float) -> void: spill(cost, why))
	_plan_events()

## Se te quemó una tortilla: pierdes lo que llevabas para el siguiente escalón.
func _on_burnt() -> void:
	if streak % COMBO_STEP > 0:
		_set_streak(streak - 1)
	kitchen.said.emit("¡Se quemó la tortilla!")

## Apunta lo que se echó a perder; al final del cuadro se descuenta todo junto.
func spill(cost: float, why: String) -> void:
	if cost > 0.0:
		_spill += cost * _discount()
		_spill_why = why

## Con marchante en la Central todo sale más barato.
func _discount() -> float:
	return float(kitchen.fx.get("insumos", 1.0))

func _spend(group: String, cost: float) -> float:
	costs[group] += cost * _discount()
	return cost * _discount()

func _charge_spill() -> void:
	if _spill <= 0.0:
		return
	var amount := _spill
	_spill = 0.0
	spoiled += amount
	charged.emit(amount, _spill_why)

func seats() -> int:
	return 3 + int(kitchen.fx.get("lugares_barra", 0)) + int(kitchen.fx.get("lugares", 0))

## Entre más cosas vendes, más gente se para.
func _draw_in() -> float:
	var extra := (level["carnes"] as Array).size() - 2 - int("campechano" in level["carnes"]) + int(level["refrescos"])
	return (1.12 - 0.04 * extra) * float(kitchen.fx.get("clientela", 1.0))

func _plan_events() -> void:
	var pool: Array = level["eventos"].duplicate()
	var length := float(level["seg"])
	var n := mini(pool.size(), 1 + int(length / 70.0))
	for i in n:
		var id: String = pool.pop_at(rng.randi() % pool.size())
		_schedule.append({"id": id, "at": length * (0.2 + 0.7 * (i + rng.randf() * 0.7) / n)})
	# El perro nunca falta: uno por día, dos desde el quinto.
	var dogs := (0 if level["dia"] == 0 else 1) + int(int(level["dia"]) >= 5)
	for i in dogs:
		_schedule.append({"id": "perro", "at": length * (0.5 if int(level["dia"]) == 1 else (0.25 + 0.6 * (i + rng.randf()) / dogs))})
	_schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])

func is_open() -> bool:
	return arrivals_open and time < float(level["seg"]) or encore_left > 0.0

## Ya cerró y no queda nadie en la barra: toca decidir si va «la última».
func is_finished() -> bool:
	return not is_open() and customers.is_empty()

func time_left() -> float:
	return encore_left if encore > 0 else maxf(0.0, float(level["seg"]) - time)

func clock_text() -> String:
	var c: Array = CLOCKS[level["turno"]]
	var h := lerpf(c[0], c[1], clampf(time / float(level["seg"]), 0.0, 1.0))
	return "%02d:%02d" % [int(h) % 24, int(fmod(h, 1.0) * 60.0)]

func tick(dt: float) -> void:
	_charge_spill()
	if chase != null:                     # nadie se desespera y nada se quema mientras le tiras
		chase.tick(dt)
		if chase.is_over():
			_resolve_event(chase.won)
		return
	time += dt
	busy = maxf(0.0, busy - dt)
	blackout = maxf(0.0, blackout - dt)
	if _wet_left > 0.0:
		_wet_left -= dt
		kitchen.wet = _wet_left > 0.0
	if encore_left > 0.0:
		encore_left = maxf(0.0, encore_left - dt)
	_tick_party(dt)
	kitchen.tick(dt)
	if kitchen.fx.has("chalan"):
		_chalan()
	_tick_arrivals(dt)
	_tick_event(dt)
	for c: Customer in customers.duplicate():
		c.tick(dt, is_party())
		if c.phase == Customer.Phase.WAITING and c.patience <= 0.0:
			_walk_out(c)
		elif c.phase == Customer.Phase.PAYING and c.pay_left <= 0.0:
			_say_bye(c)

func _tick_arrivals(dt: float) -> void:
	if not is_open():
		return
	next_arrival -= dt
	if next_arrival > 0.0 or customers.size() >= seats():
		return
	var progress := clampf(time / float(level["seg"]), 0.0, 1.0)
	# Hora pico al 60 % del turno; la fama del puesto trae más fila.
	var rush := 1.0 - 0.45 * exp(-pow((progress - 0.6) / 0.18, 2.0))
	var known := 1.0 - 0.25 * fame / 100.0
	var burst := int(level["dia"]) >= 4 and rng.randf() < 0.18
	next_arrival = float(level["llegada_seg"]) * rush * known * _draw_in() * rng.randf_range(0.7, 1.3)
	if burst:
		next_arrival = 1.5
	if encore > 0:
		next_arrival *= 0.7
	if is_party():
		next_arrival = minf(next_arrival, 3.0)
	spawn_customer(burst)

func spawn_customer(burst := false) -> Customer:
	var pool: Array[String] = []
	for id: String in Db.archetypes:
		var a: Dictionary = Db.archetypes[id]
		if a.get("pareja", false) and customers.any(func(c: Customer) -> bool: return c.archetype == id):
			continue                 # con una pareja basta
		if level["turno"] in a["turnos"]:
			# Al que sí sabe lo trae la fama: entre más, más seguido viene.
			for _i in int(a["peso"]) * (Career.fame_level(fame) if a["vip"] else 1):
				pool.append(id)
	var arch: String = pool[rng.randi() % pool.size()]
	if _mate != "":
		arch = _mate
		_mate = ""
	elif Db.archetypes[arch].get("pareja", false) and customers.size() + 1 < seats():
		_mate = arch                 # los polis andan de dos en dos
		next_arrival = minf(next_arrival, 1.8)
	var taken := customers.map(func(c: Customer) -> int: return c.seat)
	var seat := 0
	while seat in taken:
		seat += 1
	var mult := float(level.get("paciencia", 1.0)) * (0.85 if encore > 0 else 1.0)
	var c := Customer.new(arch, orders.make(level, Db.archetypes[arch], burst), seat, mult)
	c.rain = _wet_left > 0.0
	customers.append(c)
	customer_arrived.emit(c)
	return c

## Un toque al montón: salen al comal justo las tortillas que lleva el pedido que sigue.
func warm_tortillas() -> int:
	var n := 0
	for copia in TacoQueue.tortillas_short(self):
		n += int(kitchen.put_tortilla(copia))
	return n

## El chalán calienta las tortillas de cada pedido y pone los refrescos en cuanto hay plato.
func _chalan() -> void:
	warm_tortillas()
	TacoQueue.assign(self)
	for c in TacoQueue.waiting(self):
		var pi := TacoQueue.plate_of(self, c)
		if pi >= 0 and not kitchen.plates[pi].tacos.is_empty():
			for x in TacoQueue.extras_left(self, c):
				if x in Db.DRINKS:
					kitchen.add_extra(pi, x)

# --- Entrega ---------------------------------------------------------------

func deliver(plate_i: int, c: Customer) -> Dictionary:
	var plate := kitchen.plates[plate_i]
	if c.phase != Customer.Phase.WAITING or plate.tacos.is_empty():
		return {}
	var res := OrderEvaluator.evaluate(c.order, plate)
	var base := 0
	var drinks := 0
	var cost := 0.0
	for spec: Order.Item in res["accepted"]:
		c.order.pending.erase(spec)
		career.learn(spec.meat)
		base += Order.price_of(spec.meat)
		c.eaten += 1
	served += (res["accepted"] as Array).size()
	for t: Taco in (res["rejected"] as Array) + (res["unasked"] as Array):
		spill(Costs.taco(t), "Taco devuelto")
	for t in plate.tacos:
		if t not in res["rejected"] and t not in res["unasked"]:
			c.judged += 1
			c.green += t.punto()
			c.lean += t.lean()
			judged += 1
			green += t.punto()
			cost += _spend("carne", Costs.meat(t.meat)) + _spend("tortillas", Costs.tortilla(t.tortilla == "con_copia")) + _spend("verdura", Costs.toppings(t)) + _spend("gas", Costs.each("gas"))
	# Lo que ya se le dio no se vuelve a pedir; el refresco se cobra al entregarlo.
	kitchen.return_drinks(plate_i, c.order.extras)
	for x in plate.extras:
		cost += _spend("refrescos", Costs.each("refresco")) if x in Db.DRINKS else _spend("verdura", Costs.each(x))
		if x in c.order.extras:
			c.order.extras.erase(x)
			if x in Db.DRINKS:
				c.drinks += 1
				drinks_sold += 1
				drinks += Db.DRINK_PRICE
	c.tip_mult *= res["tip_mult"]
	if res["breaks_streak"]:
		c.flawless = false
	for q: String in res["quotes"]:
		spoke.emit(c, q)
	plate.clear()
	var done := c.order.pending.is_empty()
	var fast := done and c.flawless and c.patience > c.patience_max * FAST
	if done and c.flawless:
		perfects += 1
		_set_streak(streak + 1)      # primero sube el combo: este pedido ya lo cobra
	if base + drinks > 0:
		cost += _spend("platos", Costs.each("plato"))
		taco_sales += base
		drink_sales += drinks
		c.paid += base + drinks
		paid.emit(c, base + drinks, cost)
	if done:
		_tip(c, fast)
		_rate(100.0 * c.point() * (1.0 if c.flawless else FAME_FAULT))
		if (res["quotes"] as Array).is_empty():
			_praise(c)
	_check_stars()
	if res["breaks_streak"]:
		_drop_combo()
	if done:
		c.phase = Customer.Phase.EATING
		c.eat_left = EAT_SEC
		_fill_party((0.13 if c.flawless else 0.06) + (0.05 if fast else 0.0))
	else:
		c.patience = minf(c.patience + 3.0 * (res["accepted"] as Array).size(), c.patience_max)
	return res

func ask_repeat(c: Customer) -> void:
	if c.phase == Customer.Phase.WAITING:
		c.repeat_order()
		spoke.emit(c, c.order.dialogue)

# --- Dinero, combo y Fiesta --------------------------------------------------

func combo() -> int:
	return mini(COMBO_MAX, 1 + streak / COMBO_STEP)

func is_party() -> bool:
	return party_left > 0.0

## Lo que se ha ido en insumos y en lo que se echó a perder. Se redondea por renglón, para que la
## cuenta del final cuadre peso por peso.
func spent() -> int:
	return costs.values().reduce(func(a: int, v: float) -> int: return a + roundi(v), roundi(spoiled))

## La ganancia hasta ahorita: lo cobrado, más el bote con lo que ya se le haya ganado en «la última»,
## menos lo gastado. Puede ir en rojo.
func total() -> int:
	return earned - spent() + (0 if jar_broken else tips * int(ENCORE_MULT[maxi(0, encore - 1)]))

func goal(n: int) -> int:
	return int(level["estrellas"][n - 1])

## El combo, la rapidez y la Fiesta no cambian el precio del taco: hacen crecer la propina, que a lo
## más llega a lo mismo que pagó.
func _tip(c: Customer, fast: bool) -> void:
	var tags := []
	var k := float(combo())
	if fast:
		k += FAST_TIP
		tags.append("volada")
	if c.data["vip"]:
		k += VIP_TIP
		tags.append("vip")
	if is_party():
		k += PARTY_TIP
		tags.append("fiesta")
	if c.point() > 0.99:
		tags.append("punto")
	elif c.point() < 0.5:
		tags.append("crudo" if c.lean < 0.0 else "pasado")
	k *= lerpf(POINT_TIP.x, POINT_TIP.y, c.point())
	k *= float(c.data["propina"]) * c.tip_mult * float(kitchen.fx.get("propina", 1.0))
	var amount := roundi(c.paid * minf(k, 1.0))
	if amount > 0:
		tips += amount
		tipped.emit(c, amount, tags)

## La gente platica: cada pedido acerca la fama a lo bien que salió, de 0 a 100. Por eso sube rápido
## cuando nadie te conoce y despacio cuando ya eres famoso.
func _rate(score: float) -> void:
	var was := fame
	fame = clampf(fame + (score - fame) * FAME_STEP, 0.0, 100.0)
	var n := Career.fame_level(fame)
	var fresh := n not in _steps_seen
	if fresh:
		_steps_seen.append(n)
	fame_changed.emit(fame - was, int(signf(fame - was)) if fresh else 0)

func _praise(c: Customer) -> void:
	if c.point() > 0.99:
		spoke.emit(c, ["¡En su mero punto!", "¡Así mero, jefe!", "¡Qué bien le sabe a esto!"][served % 3])
	elif c.point() < 0.5:
		spoke.emit(c, "Está medio crudo, ¿no?" if c.lean < 0.0 else "Ya se andaba pasando, joven.")

func _check_stars() -> void:
	while stars < 3 and total() >= goal(stars + 1):
		stars += 1
		star_won.emit(stars)

func _set_streak(n: int) -> void:
	var before := combo()
	streak = clampi(n, 0, COMBO_STEP * (COMBO_MAX - 1))
	best_combo = maxi(best_combo, combo())
	if combo() != before:
		combo_changed.emit(combo(), combo() > before)

## Un error baja un escalón; perder a un cliente lo tira completo.
func _drop_combo() -> void:
	_set_streak(COMBO_STEP * (combo() - 2))

func _fill_party(k: float) -> void:
	if not is_party():
		party = minf(1.0, party + k)

func _tick_party(dt: float) -> void:
	if is_party():
		party_left -= dt
		kitchen.tripa_goal = TacoQueue.tripa_goal(self)
		if party_left <= 0.0:
			party = 0.0
			kitchen.party = false
			_calm = DOG_CALM
			party_changed.emit(false)
	elif party >= 1.0 and event == "" and kitchen.gas_on and is_open():
		start_party()

func party_seconds() -> float:
	return PARTY_SEC + float(kitchen.fx.get("fiesta", 0.0))

func start_party() -> void:
	party = 1.0
	parties += 1
	party_left = party_seconds()
	blackout = 0.0
	_wet_left = 0.0
	kitchen.wet = false
	kitchen.party = true
	next_arrival = minf(next_arrival, 0.5)
	party_changed.emit(true)

func _say_bye(c: Customer) -> void:
	_leave(c, true)

func _walk_out(c: Customer) -> void:
	lost += 1
	encore_lost += 1
	_spill += WALK_OUT               # la venta que se fue: aquí no hay rebaja que valga
	_spill_why = "Se fue sin pagar"
	_rate(0.0)
	_set_streak(0)
	spoke.emit(c, "Ya no, jefe, con estos quedo." if c.eaten > 0 else "Mejor voy con el de enfrente.")
	_leave(c, false)

func _leave(c: Customer, happy: bool) -> void:
	c.phase = Customer.Phase.GONE
	customers.erase(c)
	customer_left.emit(c, happy)

# --- Eventos ---------------------------------------------------------------

func _tick_event(dt: float) -> void:
	if event != "":
		event_left -= dt
		if event_left <= 0.0:
			_resolve_event(false)
		return
	if is_party():      # a la mitad de la Fiesta nadie interrumpe
		return
	_calm = maxf(0.0, _calm - dt)
	var no_dog := _calm > 0.0 or party >= CALM_FULL
	if not _schedule.is_empty() and time >= float(_schedule[0]["at"]):
		if no_dog and _schedule[0]["id"] == "perro":
			return
		start_event(_schedule.pop_front()["id"])
	elif not no_dog and kitchen.on_floor > 0 and _strays > 0 and is_open() and rng.randf() < 0.02 * dt * 60.0:
		_strays -= 1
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
			chase = DogChase.new(int(level["dia"]), career.has_dog(), rng)
		"inspector":
			if kitchen.fx.has("papeles"):
				_win_event(id)
				return
	event = id
	event_progress = 0
	if id == "gas":
		gas_steps = 0
	event_left = float(Db.events[id]["seg"]) * (float(kitchen.fx.get("gas_tiempo", 1.0)) if id == "gas" else 1.0)
	event_started.emit(id)

func needs_tank() -> bool:
	return event == "gas" or event == "" and not kitchen.gas_on

## Un gesto del jugador contra el evento en curso.
func event_action() -> void:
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
	if event == "" or chase != null:
		return
	event_progress += 1
	if event_progress >= int(Db.events[event]["veces"]):
		_resolve_event(true)

func _win_event(id: String, times := 1) -> void:
	event_ended.emit(id, true)
	var amount := EVENT_BONUS * combo() * times
	prizes += amount
	bonus.emit(amount, Db.events[id]["exito"])
	_fill_party(0.10)
	_check_stars()

func _resolve_event(ok: bool) -> void:
	var id := event
	var times := 1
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
			career.learn("perro")
			if ok:
				times = 2 if chase.is_perfect() else 1
				career.dog_meals += 1
			else:
				_dog_steals()
				_drop_combo()
			chase = null
		"inspector":
			if not ok:
				busy = 5.0
				_set_streak(0)
	if ok:
		_win_event(id, times)
	else:
		event_ended.emit(id, false)

## Se lleva hasta dos tacos del plato más lleno; si no hay, carne del tronco.
func _dog_steals() -> void:
	var best: Plate = null
	for p in kitchen.plates:
		if not p.tacos.is_empty() and (best == null or p.tacos.size() > best.tacos.size()):
			best = p
	if best != null:
		for _i in mini(2, best.tacos.size()):
			spill(Costs.taco(best.tacos.pop_back()), "Se lo llevó el perro")
		return
	for pile in kitchen.piles:
		if not pile.is_empty():
			spill(Costs.meat(pile.kind()), "Se lo llevó el perro")
			pile.take_one()
			return

func _change_order() -> bool:
	for c in customers:
		if c.phase != Customer.Phase.WAITING or c.order.pending.is_empty() or c.heard_ago < 3.0:
			continue
		# Solo cambia lo que todavía no le sirves: lo ya armado se respeta.
		var open := c.order.pending.filter(func(u: Order.Item) -> bool: return not kitchen.plates.any(func(p: Plate) -> bool: return u in TacoQueue.matched(c, p).values()))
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
	return is_finished() and tips > 0 and encore < ENCORE_MULT.size() - 1 and not jar_broken

## Doble o nada con el bote de propinas: 40 s más, clientes más pesados, bote más gordo.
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
	if not _closed:
		_closed = true
		spill(kitchen.leftovers(), "Sobró al cerrar")
	_charge_spill()
	check_encore()
	var jar := 0 if jar_broken else tips * int(ENCORE_MULT[encore])
	var sum := earned + jar - spent()
	while stars < 3 and sum >= goal(stars + 1):
		stars += 1
	var bill := {}
	for g: String in costs:
		bill[g] = roundi(costs[g])
	return {
		"dia": level["dia"], "titulo": level["titulo"], "venta_tacos": taco_sales, "venta_refrescos": drink_sales, "premios": prizes, "propinas": jar, "bote": tips, "bote_x": int(ENCORE_MULT[encore]),
		"bote_roto": jar_broken, "insumos": bill, "regado": roundi(spoiled), "gastado": spent(), "total": sum, "estrellas": stars, "falta": maxi(0, goal(1) - sum),
		"mejor_combo": best_combo, "fiestas": parties, "tacos": served, "refrescos": drinks_sold, "perfectos": perfects, "perdidos": lost, "ultimas": encore,
		"fama": fame, "en_punto": roundi(100.0 * green / judged) if judged > 0 else 0,
	}
