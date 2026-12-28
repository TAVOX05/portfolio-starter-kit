class_name Kitchen
extends RefCounted
## Las estaciones del puesto. No sabe nada de nodos, dedos ni dibujos:
## la vista 3D, los bots y los tests llaman a las mismas funciones.

signal wasted(what: String, why: String, cost: float)     ## se tiró comida: lo que vale
signal tortilla_burnt
signal judged(meat: bool, level: int, slot: int)         ## salió carne o tortilla: con qué color (Punto)
signal said(text: String)
signal sound(id: String)

const FRY := ["suadero", "longaniza", "tripa"]
const TORTILLA_WARM := 2.2
const COMAL_SLOTS := 6
const PARTY_SPEED := 2.5            ## en la Fiesta todo sale volando
const RELIGHT_HEAT := 0.75
const PINA_CATCH := Vector2(0.62, 0.88)   ## ventana para cachar, en segundos de vuelo

class Tortilla:
	extends RefCounted
	var copia := false
	var t := 0.0

var fx := {}                    ## efectos de mejoras compradas
var heat := 1.0                 ## 1 = manteca a punto
var gas_on := true
var tortilla_burn := 12.0       ## segundos en el comal hasta hacerse carbón (sale de levels.json)
var gentle := false             ## día 1: no te deja sacar carne cruda
var strict := false             ## tutorial: solo te deja sacar en verde
var wet := false                ## se mojó el puesto
var hurry := 1.0                ## con la banda esperando todo se cuece más rápido, y nada se detiene solo
var pace := 1.0                 ## qué tan rápido corren los aros en esta etapa
var perfect := 0.0              ## tamaño de la franja del punto perfecto; 0 = todavía no la hay
var party := false              ## Fiesta: se cocina volando, nada se quema y pica de un golpe
var tripa_goal := "bien_dorada" ## el término que piden; en la Fiesta ahí se detiene
var pieces: Array[MeatPiece] = []
var piles: Array[ChopPile] = [ChopPile.new(), ChopPile.new(), ChopPile.new()]
var comal: Array[Tortilla] = []
var plates: Array[Plate] = []
var active_plate := 0
var trompo: Trompo
var vaporera := Vaporera.new()
var pina_flight := -1.0         ## segundos en el aire; -1 = nadie la aventó
var pina_target: Taco

func _init(p_fx: Dictionary) -> void:
	fx = p_fx
	trompo = Trompo.new()
	for _i in 2 + int(fx.get("platos", 0)):
		plates.append(Plate.new())

func fry_capacity() -> int:
	return 5 + int(fx.get("cupo_manteca", 0))

func tick(dt: float) -> void:
	var target := (0.55 if wet else 1.0) if gas_on else 0.0
	heat = move_toward(heat, target, dt * (0.05 if gas_on else 0.04))
	if party:
		heat = 1.0
	var fast := PARTY_SPEED if party else hurry * pace
	for p in pieces:
		p.age += dt
		p.cook = maxf(p.cook, minf(p.cook + dt * fast, _party_hold(p))) if party else p.cook + dt * fast * heat
	for pile in piles:
		pile.tick(dt)
	for t in comal:
		var before := t.t
		if party or fx.has("chalan"):          # en la Fiesta nada se pasa, y el Chalán las cuida en su punto
			t.t = minf(t.t + dt * fast, maxf(t.t, Punto.hold(tortilla_window(), perfect)))
		else:
			t.t += dt * fast * maxf(heat, 0.2)
		if before < tortilla_burn and t.t >= tortilla_burn:
			tortilla_burnt.emit()              # ya fue: estorba en el comal hasta que la tires
	for pl in plates:
		for t in pl.tacos:
			t.age += dt
	trompo.tick(dt * fast, 1.0 if gas_on else 0.0, wet)
	if party:
		trompo.keep_golden()
	vaporera.tick(dt, 1.0 if gas_on else 0.3)
	if pina_flight >= 0.0:
		pina_flight += dt
		if pina_flight > PINA_CATCH.y + 0.1:
			_drop_pina()

## Tanque nuevo: la manteca no arranca de cero, en unos segundos ya está a punto.
func relight() -> void:
	gas_on = true
	heat = maxf(heat, RELIGHT_HEAT)

## Hasta dónde deja llegar la Fiesta a una tanda: ahí se queda, en verde.
func _party_hold(p: MeatPiece) -> float:
	return Punto.hold(p.window(tripa_goal), perfect)

## Desde que se puede doblar hasta que se quema.
func tortilla_window() -> Vector2:
	return Vector2(TORTILLA_WARM, tortilla_burn)

## Desde cuándo conviene sacarla: en cuanto entra a lo perfecto, o a lo verde si no hay franja.
func ripe_from(w: Vector2) -> float:
	return Punto.perfect(w, perfect).x if perfect > 0.0 else Punto.green(w).x + 0.05

func tortilla_punto(t: Tortilla) -> int:
	return Punto.of(t.t, tortilla_window())

# --- Choricera -------------------------------------------------------------

## Echa una ración a la manteca. Si la última tanda igual acaba de caer, se le suma.
func drop_meat(meat: String) -> bool:
	if meat not in FRY:
		return false
	for p in pieces:
		if p.meat == meat and p.age < 1.2 and p.portions < 3:
			p.portions += 1
			_chill()
			sound.emit("sizzle_drop")
			return true
	if pieces.size() >= fry_capacity():
		said.emit("Ya no cabe en la manteca.")
		return false
	var used := pieces.map(func(p: MeatPiece) -> int: return p.slot)
	var slot := 0
	while slot in used:
		slot += 1
	pieces.append(MeatPiece.new(meat, slot))
	_chill()
	sound.emit("sizzle_drop")
	return true

func _chill() -> void:
	heat = maxf(0.3, heat - 0.055 * float(fx.get("inercia", 1.0)))

## Saca una tanda en el instante en que se suelta el dedo. pile = -1: el primero que le quede.
func pull(piece: MeatPiece, pile_i := -1) -> bool:
	if piece not in pieces:
		return false
	if gentle and piece.cook < CookModel.window(piece.meat, "suave" if piece.meat == "tripa" else "jugoso_sellado").x:
		said.emit("Todavía está cruda. Espera a que llegue a lo verde.")
		return false
	if strict and piece.punto() == Punto.AMARILLO:
		said.emit("Va en amarillo: está medio cruda. Espérala al verde.")
		return false
	if pile_i < 0:
		pile_i = best_pile(piece.meat)
	if pile_i < 0:
		said.emit("El tronco está lleno: sirve o tira un montón.")
		return false
	if not piles[pile_i].accepts(piece.meat):
		said.emit("Ese montón es de otra carne.")
		return false
	pieces.erase(piece)
	var level := piece.punto()
	var gold := level == Punto.VERDE and Punto.is_perfect(piece.cook, piece.window("suave" if piece.phase() == "suave" else "bien_dorada"), perfect)
	piles[pile_i].add(piece.meat, piece.portions, piece.phase(), Punto.worth(level), Punto.lean(level), float(gold))
	judged.emit(true, Punto.PERFECTO if gold else level, piece.slot)
	sound.emit("sizzle_pull")
	return true

func best_pile(meat: String) -> int:
	for i in piles.size():
		if not piles[i].is_empty() and piles[i].portions.has(meat) and not piles[i].is_mixed():
			return i
	for i in piles.size():
		if piles[i].is_empty():
			return i
	return -1

func trash_piece(piece: MeatPiece) -> void:
	pieces.erase(piece)
	wasted.emit(piece.meat, "Carne tirada", Costs.meat(piece.meat) * piece.portions)

# --- Vaporera --------------------------------------------------------------

func toggle_lid() -> void:
	if not vaporera.open and not vaporera.can_open():
		said.emit("Está agarrando vapor. Espérala tantito.")
		return
	vaporera.open = not vaporera.open
	sound.emit("plastico")

func steam_take(meat: String) -> bool:
	if meat not in ["cabeza", "lengua"] or not vaporera.open:
		return false
	var i := best_pile(meat)
	if i < 0:
		said.emit("No hay lugar en el tronco.")
		return false
	piles[i].add(meat, 1, "al_vapor", -1.0)
	return true

func _in_piles(kind: String) -> bool:
	return piles.any(func(p: ChopPile) -> bool: return p.kind() == kind)

# --- Tronco ----------------------------------------------------------------

func chop(pile_i: int) -> bool:
	var pile := piles[pile_i]
	sound.emit("chop")
	return false if pile.is_empty() else pile.hit()

## Sirve una ración del montón. `taco` es el que está bajo el dedo; sin él, el
## siguiente sin carne del plato activo.
func serve_pile(pile_i: int, taco: Taco = null) -> bool:
	var pile := piles[pile_i]
	if pile.is_empty():
		return false
	if not pile.is_chopped(chop_bonus()):
		said.emit("Falta picar.")
		return false
	if taco == null:
		taco = plates[active_plate].first_unfilled()
	if taco == null or taco.is_filled():
		said.emit("Falta tortilla.")
		return false
	taco.meat = pile.kind()
	taco.state = pile.state
	taco.chop_quality = 1.0 if party else pile.quality(chop_bonus())
	taco.suadero_ratio = pile.suadero_ratio()
	taco.meat_green = pile.green
	taco.meat_lean = pile.lean
	taco.meat_gold = pile.gold
	taco.age = 45.0 if pile.is_cold() else 0.0
	pile.take_one()
	return true

## Revuelve un montón con otro: así nace el campechano.
func merge_piles(from: int, to: int) -> bool:
	var a := piles[from]
	var b := piles[to]
	if from == to or a.is_empty() or b.is_empty() or a.is_mixed() or not b.accepts(a.kind()):
		return false
	b.add(a.kind(), a.left, a.state, a.green, a.lean, a.gold)
	a.clear()
	return true

## Quita del plato lo que nadie pidió: tortillas peladas y tacos del que ya se fue.
func drop_unwanted(plate_i: int, keep: Array) -> void:
	for t: Taco in plates[plate_i].tacos.duplicate():
		if t not in keep:
			plates[plate_i].tacos.erase(t)
			wasted.emit(t.meat if t.is_filled() else "tortilla", "Sobró en el plato", Costs.taco(t))

func chop_bonus() -> int:
	return int(fx.get("golpes_menos", 0)) + (99 if party else 0)

func trash_pile(pile_i: int) -> void:
	var pile := piles[pile_i]
	if not pile.is_empty():
		wasted.emit(pile.kind(), "Carne tirada", Costs.meat(pile.kind()) * pile.left)
		pile.clear()

# --- Tortillas y barra -----------------------------------------------------

func put_tortilla(copia: bool) -> bool:
	if comal.size() >= COMAL_SLOTS:
		return false
	var t := Tortilla.new()
	t.copia = copia
	comal.append(t)
	return true

## Lo que hay hecho y nadie se llevó: al cerrar ya no sirve.
func leftovers() -> float:
	var sum := 0.0
	for p in pieces:
		sum += Costs.meat(p.meat) * p.portions
	for p in piles:
		sum += Costs.meat(p.kind()) * p.left if not p.is_empty() else 0.0
	for t in comal:
		sum += Costs.tortilla(t.copia)
	for pl in plates:
		for t in pl.tacos:
			sum += Costs.taco(t)
	return sum

func is_burnt(t: Tortilla) -> bool:
	return t.t >= tortilla_burn

## Tira las que ya son carbón; un toque limpia todas.
func trash_burnt() -> void:
	for t: Tortilla in comal.duplicate():
		if is_burnt(t):
			comal.erase(t)
			wasted.emit("tortilla", "Tortilla quemada", Costs.tortilla(t.copia))

## Pasa una tortilla del comal al plato activo. Fría se rompe; quemada, a la basura.
func plate_tortilla(i: int) -> bool:
	if i < 0 or i >= comal.size():
		return false
	if is_burnt(comal[i]):
		trash_burnt()
		return false
	var pl := plates[active_plate]
	if pl.tacos.size() >= Plate.CAPACITY:
		return false
	var t := comal[i]
	if strict and tortilla_punto(t) <= Punto.AMARILLO:
		said.emit("Todavía le falta. Espera a que el aro se ponga verde.")
		return false
	comal.remove_at(i)
	if t.t < TORTILLA_WARM:
		wasted.emit("tortilla", "Tortilla rota por fría", Costs.tortilla(t.copia))
		return false
	var taco := Taco.new()
	taco.tortilla = "con_copia" if t.copia else "sencilla"
	taco.tortilla_punto = tortilla_punto(t)
	pl.tacos.append(taco)
	taco.tortilla_gold = Punto.is_perfect(t.t, tortilla_window(), perfect)
	judged.emit(false, Punto.PERFECTO if taco.tortilla_gold else taco.tortilla_punto, i)
	return true

func add_topping(plate_i: int, taco_i: int, topping: String) -> bool:
	var pl := plates[plate_i]
	if taco_i < 0 or taco_i >= pl.tacos.size() or not pl.tacos[taco_i].is_filled():
		return false
	return pl.tacos[taco_i].add_topping(topping)

## El refresco sale del hielo; tocarlo otra vez lo regresa.
func add_extra(plate_i: int, extra: String) -> bool:
	var on := plates[plate_i].extras
	if extra in Db.DRINKS:
		if extra in on:
			on.erase(extra)
			return true
		sound.emit("bottle")
	if extra not in on:
		on.append(extra)
	return true

## Los refrescos que nadie pidió vuelven al hielo: están cerrados.
func return_drinks(plate_i: int, keep: Array = []) -> void:
	for x: String in plates[plate_i].extras.duplicate():
		if x in Db.DRINKS and x not in keep:
			add_extra(plate_i, x)

func trash_plate(plate_i: int) -> void:
	var pl := plates[plate_i]
	if not pl.tacos.is_empty():
		wasted.emit("plato", "Plato tirado", pl.tacos.reduce(func(a: float, t: Taco) -> float: return a + Costs.taco(t), 0.0))
	return_drinks(plate_i)
	pl.clear()

# --- Trompo ----------------------------------------------------------------

func slice_trompo(straightness: float, seconds: float, taco: Taco = null) -> Dictionary:
	if taco == null:
		taco = plates[active_plate].first_unfilled()
	if taco == null:
		# Sin tortilla en la mano solo tiene sentido un tajo: limpiar lo quemado.
		if trompo.front_state() == "quemada":
			clean_trompo()
			return {"ok": true, "state": "quemada", "quality": 1.0}
		said.emit("Falta tortilla en la mano.")
		return {"ok": false}
	var r := trompo.slice(straightness, seconds)
	taco.meat = "pastor"
	taco.state = r["state"]
	taco.chop_quality = r["quality"]
	taco.age = 0.0
	sound.emit("slice")
	return r

## Un tajo para quitar la cara quemada; esa carne no se sirve.
func clean_trompo() -> void:
	trompo.slice(1.0, 0.2)
	wasted.emit("pastor", "Pastor quemado", Costs.meat("pastor") * 0.5)
	sound.emit("slice")

## Avienta la piña hacia el último taco al pastor servido en el plato activo.
func flick_pina() -> bool:
	if pina_flight >= 0.0:
		return false
	var pl := plates[active_plate]
	for i in range(pl.tacos.size() - 1, -1, -1):
		var t := pl.tacos[i]
		if t.meat == "pastor" and "pina" not in t.toppings:
			pina_target = t
			pina_flight = 0.0
			sound.emit("whoosh")
			return true
	return false

func catch_pina() -> bool:
	if pina_flight < 0.0:
		return false
	if pina_flight >= PINA_CATCH.x and pina_flight <= PINA_CATCH.y:
		pina_target.add_topping("pina")
		pina_target.pina_cachada = true
		pina_flight = -1.0
		sound.emit("catch")
		return true
	_drop_pina()
	return false

## Vía segura: ponerla con la mano. Cumple el pedido, no paga el lucimiento.
func hand_pina(plate_i: int, taco_i: int) -> bool:
	return add_topping(plate_i, taco_i, "pina")

func _drop_pina() -> void:
	pina_flight = -1.0
	wasted.emit("pina", "La piña se fue a la banqueta", Costs.each("pina"))
