class_name Kitchen
extends RefCounted
## Las estaciones del puesto. No sabe nada de nodos, dedos ni dibujos:
## la vista 3D, los bots y los tests llaman a las mismas funciones.

signal wasted(what: String, cost: float, why: String)
signal said(text: String)
signal sound(id: String)

const FRY := ["suadero", "longaniza", "tripa"]
const TORTILLA_WARM := 2.2
const TORTILLA_BURN := 16.0
const COMAL_SLOTS := 6
const RELIGHT_HEAT := 0.75
const PINA_CATCH := Vector2(0.62, 0.88)   ## ventana para cachar, en segundos de vuelo

class Tortilla:
	extends RefCounted
	var copia := false
	var t := 0.0

var stock := {}
var fx := {}                    ## efectos de mejoras compradas
var heat := 1.0                 ## 1 = manteca a punto
var gas_on := true
var gentle := false             ## día 1: no te deja sacar carne cruda
var wet := false                ## se mojó el puesto
var pieces: Array[MeatPiece] = []
var piles: Array[ChopPile] = [ChopPile.new(), ChopPile.new(), ChopPile.new()]
var comal: Array[Tortilla] = []
var plates: Array[Plate] = []
var active_plate := 0
var trompo: Trompo
var vaporera := Vaporera.new()
var pina_flight := -1.0         ## segundos en el aire; -1 = nadie la aventó
var pina_target: Taco
var on_floor := 0               ## comida tirada: esto es lo que llama al perro
var _chalan_timer := 0.0

func _init(p_stock: Dictionary, p_fx: Dictionary) -> void:
	stock = p_stock
	fx = p_fx
	trompo = Trompo.new(int(stock.get("pastor", 0)))
	for _i in 2 + int(fx.get("platos", 0)):
		plates.append(Plate.new())

func fry_capacity() -> int:
	return 5 + int(fx.get("cupo_manteca", 0))

func tick(dt: float) -> void:
	var target := (0.55 if wet else 1.0) if gas_on else 0.0
	heat = move_toward(heat, target, dt * (0.05 if gas_on else 0.04))
	for p in pieces:
		p.age += dt
		p.cook += dt * heat
	for pile in piles:
		pile.tick(dt)
	for t in comal:
		t.t += dt * maxf(heat, 0.2)
	for i in range(comal.size() - 1, -1, -1):
		if comal[i].t > TORTILLA_BURN + 6.0:
			comal.remove_at(i)
			wasted.emit("tortilla", Db.COST_TORTILLA, "Tortilla hecha carbón")
	for pl in plates:
		for t in pl.tacos:
			t.age += dt
	trompo.tick(dt, 1.0 if gas_on else 0.0, wet)
	vaporera.tick(dt, 1.0 if gas_on else 0.3)
	if pina_flight >= 0.0:
		pina_flight += dt
		if pina_flight > PINA_CATCH.y + 0.1:
			_drop_pina()
	if fx.has("chalan"):
		_chalan_timer += dt
		if _chalan_timer > 2.5 and comal.size() < 3:
			_chalan_timer = 0.0
			put_tortilla(false)

## Tanque nuevo: la manteca no arranca de cero, en unos segundos ya está a punto.
func relight() -> void:
	gas_on = true
	heat = maxf(heat, RELIGHT_HEAT)

# --- Choricera -------------------------------------------------------------

## Echa una ración a la manteca. Si la última tanda igual acaba de caer, se le suma.
func drop_meat(meat: String) -> bool:
	if meat not in FRY:
		return false
	if int(stock.get(meat, 0)) <= 0:
		said.emit("Ya no hay %s." % meat)
		return false
	for p in pieces:
		if p.meat == meat and p.age < 1.2 and p.portions < 3:
			p.portions += 1
			_chill()
			stock[meat] -= 1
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
	stock[meat] -= 1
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
		said.emit("Todavía está cruda. Espera a que la aguja entre en lo verde.")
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
	piles[pile_i].add(piece.meat, piece.portions, piece.phase())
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
	wasted.emit(piece.meat, float(Db.meats[piece.meat]["costo"]) * piece.portions, "Se quemó en la manteca")

# --- Vaporera --------------------------------------------------------------

func toggle_lid() -> void:
	vaporera.open = not vaporera.open
	sound.emit("lid")

func steam_take(meat: String) -> bool:
	if meat not in ["cabeza", "lengua"] or not vaporera.open:
		return false
	if int(stock.get(meat, 0)) <= 0:
		said.emit("Se acabó la %s." % meat)
		return false
	var i := best_pile(meat)
	if i < 0:
		said.emit("No hay lugar en el tronco.")
		return false
	stock[meat] -= 1
	piles[i].add(meat, 1, vaporera.meat_state())
	return true

## ¿Todavía puede salir un taco de esto, contando lo que ya está en la lumbre?
func can_still_make(meat: String) -> bool:
	if meat == "campechano":
		return can_still_make("suadero") and can_still_make("longaniza") or _in_piles("campechano")
	if int(stock.get(meat, 0)) > 0 or _in_piles(meat):
		return true
	return pieces.any(func(p: MeatPiece) -> bool: return p.meat == meat)

## Ya no hay con qué hacer otra tortilla de este tipo ni viene una en el comal.
func out_of_tortillas(copia: bool) -> bool:
	return int(stock.get("tortilla", 0)) < (2 if copia else 1) and not comal.any(func(t: Tortilla) -> bool: return t.copia == copia and t.t < TORTILLA_BURN)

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
	taco.chop_quality = pile.quality(chop_bonus())
	taco.suadero_ratio = pile.suadero_ratio()
	taco.age = 45.0 if pile.is_cold() else 0.0
	pile.take_one()
	return true

## Revuelve un montón con otro: así nace el campechano.
func merge_piles(from: int, to: int) -> bool:
	var a := piles[from]
	var b := piles[to]
	if from == to or a.is_empty() or b.is_empty() or a.is_mixed() or not b.accepts(a.kind()):
		return false
	b.add(a.kind(), a.left, a.state)
	a.clear()
	return true

## Quita del plato lo que nadie pidió: tortillas peladas y tacos del que ya se fue.
func drop_unwanted(plate_i: int, keep: Array) -> void:
	for t: Taco in plates[plate_i].tacos.duplicate():
		if t not in keep:
			plates[plate_i].tacos.erase(t)
			wasted.emit(t.meat if t.is_filled() else "tortilla", t.cost(), "Sobró en el plato")

func chop_bonus() -> int:
	return int(fx.get("golpes_menos", 0))

func trash_pile(pile_i: int) -> void:
	var pile := piles[pile_i]
	if not pile.is_empty():
		wasted.emit(pile.kind(), pile.cost(), "Montón tirado")
		pile.clear()

# --- Tortillas y barra -----------------------------------------------------

func put_tortilla(copia: bool) -> bool:
	var n := 2 if copia else 1
	if int(stock.get("tortilla", 0)) < n:
		said.emit("Se acabaron las tortillas.")
		return false
	if comal.size() >= COMAL_SLOTS:
		return false
	stock["tortilla"] -= n
	var t := Tortilla.new()
	t.copia = copia
	comal.append(t)
	return true

## Pasa una tortilla del comal al plato activo. Fría se rompe; pasada, truena.
func plate_tortilla(i: int) -> bool:
	if i < 0 or i >= comal.size():
		return false
	var pl := plates[active_plate]
	if pl.tacos.size() >= Plate.CAPACITY:
		return false
	var t := comal[i]
	comal.remove_at(i)
	if t.t < TORTILLA_WARM:
		wasted.emit("tortilla", Db.COST_TORTILLA * (2.0 if t.copia else 1.0), "Tortilla rota por fría")
		return false
	var taco := Taco.new()
	taco.tortilla = "con_copia" if t.copia else "sencilla"
	taco.tortilla_state = "caliente" if t.t < TORTILLA_BURN else "quemada"
	pl.tacos.append(taco)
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
			stock["refresco"] = int(stock.get("refresco", 0)) + 1
			return true
		if int(stock.get("refresco", 0)) <= 0:
			said.emit("Ya no hay refrescos.")
			return false
		stock["refresco"] -= 1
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
	var c := 0.0
	for t in pl.tacos:
		c += t.cost()
	if c > 0.0:
		wasted.emit("plato", c, "Plato tirado")
	return_drinks(plate_i)
	pl.clear()

# --- Trompo ----------------------------------------------------------------

func slice_trompo(straightness: float, seconds: float, taco: Taco = null) -> Dictionary:
	if taco == null:
		taco = plates[active_plate].first_unfilled()
	if taco == null:
		# Sin tortilla en la mano solo tiene sentido un tajo: limpiar lo quemado.
		if trompo.portions > 0 and trompo.front_state() == "quemada":
			clean_trompo()
			return {"ok": true, "state": "quemada", "used": 1, "quality": 1.0}
		said.emit("Falta tortilla en la mano.")
		return {"ok": false}
	var r := trompo.slice(straightness, seconds)
	if not r["ok"]:
		said.emit(r["motivo"])
		return r
	stock["pastor"] = trompo.portions
	if int(r["used"]) > 1:
		wasted.emit("pastor", float(Db.meats["pastor"]["costo"]), "Tajo chueco, cacho grueso")
	taco.meat = "pastor"
	taco.state = r["state"]
	taco.chop_quality = r["quality"]
	taco.age = 0.0
	sound.emit("slice")
	return r

## Un tajo para quitar la cara quemada; esa carne no se sirve.
func clean_trompo() -> void:
	trompo.slice(1.0, 0.2)
	stock["pastor"] = trompo.portions
	wasted.emit("pastor", float(Db.meats["pastor"]["costo"]), "Pellejo quemado del trompo")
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
	on_floor += 1
	wasted.emit("pina", 1.0, "La piña se fue a la banqueta")
