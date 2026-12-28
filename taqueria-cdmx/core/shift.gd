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
signal tipped(c: Customer, amount: int, tags: Array)
signal bonus(amount: int, why: String)                 ## premio por librar un evento
signal charged(amount: float, why: String)             ## la regaste: se descuenta
signal combo_changed(mult: int, up: bool)
signal party_changed(on: bool)
signal rush_started(first: bool)                       ## se juntó la banda; `first`: es la primera vez que le toca
signal rush_ended(ok: bool)                            ## ya se fue: `ok` si alcanzaste a despacharlos a todos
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
const PERFECT_TIP := 0.5         ## y lo perfecto deja además hasta esta parte de lo que pagó, sin tope
const FAME_STEP := 0.025         ## cada pedido jala la fama este tanto hacia lo bien que salió
const FAME_FAULT := 0.4          ## y si llevaba un error cuenta menos
const PARTY_SEC := 12.0
const EVENT_BONUS := 15
const CAUGHT_SEC := 5.0          ## si te cae la camioneta, lo que tardas en volver a poner el puesto
## La banda: se junta gente que quiere que la atiendas ya. Mientras dura, la carne y la tortilla se cuecen
## más rápido y todos dejan más propina; si los despachas a todos antes de que se acabe el tiempo, hay bono.
const RUSH_SEC := Vector2(19.0, 4.8)     ## de base y por cada uno que llega
const RUSH_PACE := Vector2(1.3, 1.5)     ## qué tanto más rápido van los aros: al principio y ya con callo
const RUSH_TIP := 1.5
const RUSH_BONUS := 6                    ## por cada uno de la banda
const RUSH_TACOS := 2                    ## traen prisa: piden de a uno o de a dos
const RUSH_BREATHER := 5.0               ## respiro entre la banda y lo que siga
const RUSH_AT := [[], [0.48], [0.30, 0.66], [0.20, 0.46, 0.72]]      ## en qué parte del turno cae cada una
const WALK_OUT := 13             ## cliente que se va enojado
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
var tips := 0
var costs := {}              ## insumos de lo vendido, por grupo (Costs.GROUPS)
var streak := 0              ## pedidos seguidos sin fallar
var best_combo := 1
var stars := 0               ## ya ganadas: no se quitan
var party := 0.0             ## qué tan lleno va el medidor de la Fiesta, 0 a 1
var party_left := 0.0
var rush_left := 0.0         ## lo que queda para despachar a la banda
var rush_queue := 0          ## los que siguen formados, sin lugar en la barra
var rush_size := 0           ## cuántos llegaron
var rushes := 0              ## las que ya despachaste completas
var _rushes: Array[float] = []
var parties := 0
var served := 0              ## tacos entregados
var drinks_sold := 0
var lost := 0                ## clientes que se fueron enojados
var perfects := 0
var fame := 0.0              ## la del puesto, viva: se guarda al cerrar
var judged := 0              ## tacos entregados que llevan punto, y cuánto iba en verde
var green := 0.0
var gold := 0.0              ## y cuánto en la franja perfecta
var spoiled := 0.0           ## insumos que se echaron a perder y clientes que se fueron
var _closed := false
var busy := 0.0              ## te agarró la camioneta: manos ocupadas
var event := ""
var event_left := 0.0
var event_total := 0.0
var event_progress := 0
var gas_steps := 0           ## cierra, cambia, prende: lo avanzado no se pierde
var blackout := 0.0
var _spill := 0.0            ## lo que se tiró en este instante: se cobra junto, en un solo letrero
var _spill_why := ""
var _steps_seen: Array[int] = []      ## escalones de fama ya anunciados: en la orilla no se repite
var _mate := ""              ## quien viene acompañado: el siguiente en llegar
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
	kitchen.pace = float(level.get("aros", 1.0))
	kitchen.perfect = float(level.get("perfecto", 0.0))
	kitchen.tortilla_burnt.connect(_on_burnt)
	kitchen.wasted.connect(func(_what: String, why: String, cost: float) -> void: spill(cost, why))
	_plan_events()
	_plan_rushes()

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

## Cuántas veces cae la banda: una en día normal, dos en fin de semana y tres en quincena o día festivo.
func _plan_rushes() -> void:
	for at: float in RUSH_AT[Db.rushes(level)]:
		_rushes.append(float(level["seg"]) * (at + rng.randf_range(-0.03, 0.03)))

func is_open() -> bool:
	return arrivals_open and time < float(level["seg"])

## Ya cerró y no queda nadie en la barra: ahí se acaba el día.
func is_finished() -> bool:
	return not is_open() and customers.is_empty()

func time_left() -> float:
	return maxf(0.0, float(level["seg"]) - time)

func clock_text() -> String:
	var c: Array = CLOCKS[level["turno"]]
	var h := lerpf(c[0], c[1], clampf(time / float(level["seg"]), 0.0, 1.0))
	return "%02d:%02d" % [int(h) % 24, int(fmod(h, 1.0) * 60.0)]

func tick(dt: float) -> void:
	_charge_spill()
	time += dt
	busy = maxf(0.0, busy - dt)
	blackout = maxf(0.0, blackout - dt)
	if _wet_left > 0.0:
		_wet_left -= dt
		kitchen.wet = _wet_left > 0.0
	_tick_party(dt)
	_tick_rush(dt)
	kitchen.tick(dt)
	if kitchen.fx.has("chalan"):
		_chalan(int(kitchen.fx["chalan"]) > 1)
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
	if is_rush():
		_seat_next()
		return
	var progress := clampf(time / float(level["seg"]), 0.0, 1.0)
	# Hora pico al 60 % del turno; la fama del puesto trae más fila.
	var rush := 1.0 - 0.45 * exp(-pow((progress - 0.6) / 0.18, 2.0))
	var known := 1.0 - 0.25 * fame / 100.0
	var burst := int(level["dia"]) >= 4 and rng.randf() < 0.18
	next_arrival = float(level["llegada_seg"]) * rush * known * _draw_in() * rng.randf_range(0.7, 1.3)
	if burst:
		next_arrival = 1.5
	if is_party():
		next_arrival = minf(next_arrival, 3.0)
	spawn_customer(burst)

func spawn_customer(burst := false, menu := level) -> Customer:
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
	var c := Customer.new(arch, orders.make(menu, Db.archetypes[arch], burst), seat, float(level.get("paciencia", 1.0)))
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

## El chalán calienta las tortillas de cada pedido; ya con experiencia, también pone los refrescos.
func _chalan(drinks: bool) -> void:
	warm_tortillas()
	if not drinks:
		return
	TacoQueue.assign(self)
	for c in TacoQueue.waiting(self):
		var pi := TacoQueue.plate_of(self, c)
		if pi >= 0 and not kitchen.plates[pi].tacos.is_empty():
			for x in TacoQueue.extras_left(self, c):
				if x in Db.DRINKS:
					kitchen.add_extra(pi, x)

# --- La banda ----------------------------------------------------------------

func is_rush() -> bool:
	return rush_left > 0.0

## Los que faltan de servir: los formados y los que ya están en la barra.
func rush_pending() -> int:
	return rush_queue + customers.reduce(func(a: int, c: Customer) -> int: return a + int(c.crowd and c.phase == Customer.Phase.WAITING), 0)

func _tick_rush(dt: float) -> void:
	if is_rush():
		rush_left -= dt
		if not is_open():
			rush_queue = 0               # ya cerraste: los formados se van sin enojarse
		if rush_pending() == 0:
			_end_rush(true)
		elif rush_left <= 0.0:
			_end_rush(false)
	elif not _rushes.is_empty() and time >= _rushes[0] and is_open() and not is_party() and event == "" and kitchen.gas_on:
		_rushes.pop_front()
		if time_left() > 12.0:
			start_rush()

## Se junta la gente. Los que ya estaban esperando en la barra también son parte de la banda.
func start_rush(n := 0) -> void:
	var here := 0
	for c in customers:
		c.crowd = c.phase == Customer.Phase.WAITING
		here += int(c.crowd)
	rush_queue = n if n > 0 else maxi(2, seats() + (2 if Db.rushes(level) > 2 else 1) - here)
	rush_size = here + rush_queue
	rush_left = rush_time()
	kitchen.hurry = rush_pace()
	next_arrival = 0.4
	rush_started.emit("banda" not in career.learned)
	career.learn("banda")

## Lo que dura esta banda desde que llega.
func rush_time() -> float:
	return RUSH_SEC.x + RUSH_SEC.y * rush_size

func rush_pace() -> float:
	return lerpf(RUSH_PACE.x, RUSH_PACE.y, clampf((float(level["dia"]) - 2.0) / 8.0, 0.0, 1.0))

func _seat_next() -> void:
	if rush_queue <= 0:
		return
	rush_queue -= 1
	var quick := level.duplicate()
	quick["max_tacos"] = RUSH_TACOS
	var c := spawn_customer(false, quick)
	c.crowd = true
	next_arrival = 0.9

func _end_rush(ok: bool) -> void:
	rush_left = 0.0
	rush_queue = 0
	kitchen.hurry = 1.0
	for c in customers:
		c.crowd = false
	next_arrival = float(level["llegada_seg"]) * 0.5
	for e: Dictionary in _schedule:
		e["at"] = maxf(float(e["at"]), time + RUSH_BREATHER)
	rush_ended.emit(ok)
	if ok:
		rushes += 1
		var amount := RUSH_BONUS * rush_size
		prizes += amount
		bonus.emit(amount, "¡Despachaste a toda la banda!")
		_fill_party(0.12)
		_check_stars()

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
			c.gold += t.gold()
			gold += t.gold()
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

## La ganancia hasta ahorita: lo cobrado y las propinas, menos lo gastado. Puede ir en rojo.
func total() -> int:
	return earned + tips - spent()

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
	if is_rush():
		tags.append("banda")
	if c.perfect() >= 0.5:
		tags.append("perfecto")
	elif c.point() > 0.99:
		tags.append("punto")
	elif c.point() < 0.5:
		tags.append("crudo" if c.lean < 0.0 else "pasado")
	k *= lerpf(POINT_TIP.x, POINT_TIP.y, c.point())
	k *= float(c.data["propina"]) * c.tip_mult * float(kitchen.fx.get("propina", 1.0)) * float(kitchen.fx.get("facha", 1.0))
	var amount := roundi(c.paid * (minf(k, 1.0) + PERFECT_TIP * c.perfect()) * (RUSH_TIP if is_rush() else 1.0))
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
	if is_party() or is_rush():      # a la mitad de la Fiesta, o con la banda encima, nadie interrumpe
		return
	if not _schedule.is_empty() and time >= float(_schedule[0]["at"]):
		start_event(_schedule.pop_front()["id"])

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
		"inspector":
			if kitchen.fx.has("papeles"):
				_win_event(id)
				return
	event = id
	event_progress = 0
	if id == "gas":
		gas_steps = 0
	event_left = float(Db.events[id]["seg"]) * (float(kitchen.fx.get("gas_tiempo", 1.0)) if id == "gas" else 1.0)
	event_total = event_left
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
	if event == "":
		return
	event_progress += 1
	if event_progress >= int(Db.events[event]["veces"]):
		_resolve_event(true)

func _win_event(id: String) -> void:
	event_ended.emit(id, true)
	var amount := EVENT_BONUS * combo()
	prizes += amount
	bonus.emit(amount, Db.events[id]["exito"])
	_fill_party(0.10)
	_check_stars()

func _resolve_event(ok: bool) -> void:
	var id := event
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
		"inspector":
			if not ok:
				busy = CAUGHT_SEC
				_set_streak(0)
	if ok:
		_win_event(id)
	else:
		event_ended.emit(id, false)

func _change_order() -> bool:
	for c in customers:
		if c.phase != Customer.Phase.WAITING or c.order.pending.is_empty() or c.heard_ago < 3.0:
			continue
		# Solo cambia lo que todavía no le sirves: lo ya armado se respeta.
		var open := c.order.pending.filter(func(u: Order.Item) -> bool: return not kitchen.plates.any(func(p: Plate) -> bool: return u in TacoQueue.matched(c, p).values()))
		if open.is_empty():
			continue
		var it: Order.Item = open[rng.randi() % open.size()]
		if it.meat == "tripa":
			it.state = "suave" if it.state == "bien_dorada" else "bien_dorada"
			c.order.change = ["No, espérame: una de tripa mejor suave." if it.state == "suave" else "No, espérame: una de tripa mejor bien dorada."]
		elif "cebolla" in it.toppings:
			it.toppings.erase("cebolla")
			c.order.change = ["Oye, jefe, a uno de %s quítale la cebolla.", it.meat]
		else:
			it.tortilla = "sencilla" if it.tortilla == "con_copia" else "con_copia"
			c.order.change = ["Uno de %s mejor con copia, ¿no?" if it.tortilla == "con_copia" else "Uno de %s mejor con una tortilla, ¿no?", it.meat]
		c.order.dialogue = Habla.order(c.order)
		c.heard_ago = 0.0
		c.patience = minf(c.patience + 6.0, c.patience_max)
		spoke.emit(c, Habla.change(c.order))
		return true
	return false

# --- Cierre --------------------------------------------------------------------

func close() -> Dictionary:
	if not _closed:
		_closed = true
		spill(kitchen.leftovers(), "Sobró al cerrar")
	_charge_spill()
	while stars < 3 and total() >= goal(stars + 1):
		stars += 1
	var bill := {}
	for g: String in costs:
		bill[g] = roundi(costs[g])
	return {
		"dia": level["dia"], "titulo": level["titulo"], "venta_tacos": taco_sales, "venta_refrescos": drink_sales, "premios": prizes, "propinas": tips,
		"insumos": bill, "regado": roundi(spoiled), "gastado": spent(), "total": total(), "estrellas": stars, "falta": maxi(0, goal(1) - total()),
		"mejor_combo": best_combo, "fiestas": parties, "bandas": rushes, "tacos": served, "refrescos": drinks_sold, "perfectos": perfects, "perdidos": lost,
		"fama": fame, "en_punto": roundi(100.0 * green / judged) if judged > 0 else 0,
		"perfecto": roundi(100.0 * gold / judged) if judged > 0 else 0,
	}
