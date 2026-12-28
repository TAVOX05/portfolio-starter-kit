class_name Customer
extends RefCounted
## Cliente parado en la barra: paciencia, memoria del pedido y lo que va pagando.

enum Phase { WAITING, EATING, PAYING, GONE }

const REPEAT_COST := 5.0   ## segundos de paciencia que cuesta «¿de qué me dijo, joven?»
const PAY_SEC := 1.3       ## saca el billete, deja la propina y se va solo

var archetype := ""
var data := {}
var order: Order
var phase := Phase.WAITING
var patience := 60.0
var patience_max := 60.0
var heard_ago := 0.0       ## segundos desde que dijo (o repitió) el pedido
var eat_left := 0.0
var pay_left := 0.0
var seat := 0
var paid := 0              ## lo que ya pagó: de aquí sale la propina
var eaten := 0
var drinks := 0
var tip_mult := 1.0
var judged := 0            ## tacos calificados por su punto
var green := 0.0           ## y cuántos iban en verde
var gold := 0.0            ## y cuántos en la franja perfecta
var lean := 0.0            ## de qué lado fallaron los demás: medio crudos o pasados
var flawless := true
var rain := false
var crowd := false         ## es de la banda: cuenta para el bono

func _init(p_arch: String, p_order: Order, p_seat: int, patience_mult: float) -> void:
	archetype = p_arch
	data = Db.archetypes[p_arch]
	order = p_order
	seat = p_seat
	# Quien pide siete tacos sabe que se va a tardar más que quien pide uno.
	patience_max = (float(data["paciencia"]) + 7.0 * order.taco_count()) * patience_mult
	patience = patience_max

## Qué tan en su punto le llegó todo, de 0 a 1.
func point() -> float:
	return green / judged if judged > 0 else 1.0

## Qué tanto le llegó perfecto, de 0 a 1.
func perfect() -> float:
	return gold / judged if judged > 0 else 0.0

## Qué tan legible está el pedido: 1 completo, 0 ya se te fue de la cabeza.
func memory_alpha() -> float:
	if order.memory_fade_sec <= 0.0:
		return 1.0
	return clampf(1.0 - (heard_ago - order.memory_fade_sec) / 0.8, 0.0, 1.0)

func repeat_order() -> void:
	heard_ago = 0.0
	patience -= REPEAT_COST

## `happy`: en la Fiesta nadie se desespera.
func tick(dt: float, happy := false) -> void:
	heard_ago += dt
	match phase:
		Phase.WAITING:
			if not happy:
				patience -= dt
		Phase.EATING:
			eat_left -= dt
			if eat_left <= 0.0:
				phase = Phase.PAYING
				pay_left = PAY_SEC
		Phase.PAYING:
			pay_left -= dt
