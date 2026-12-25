class_name CashBox
extends RefCounted
## La caja: un bote con feria. El cambio sale de lo que de veras hay adentro.

const DENOMS := [500, 200, 100, 50, 20, 10, 5, 2, 1]

var count := {}

func _init() -> void:
	for d: int in DENOMS:
		count[d] = 0

func fill_starting_float() -> void:
	for pair: Array in [[100, 1], [50, 2], [20, 4], [10, 5], [5, 4], [2, 5], [1, 5]]:
		count[pair[0]] += pair[1]

func total() -> int:
	var t := 0
	for d: int in DENOMS:
		t += d * int(count[d])
	return t

func add(denom: int, n := 1) -> void:
	count[denom] += n

## Acepta el pago y entrega el cambio elegido. false si no hay esas piezas.
func give(pieces: Dictionary) -> bool:
	for d: int in pieces:
		if int(count[d]) < int(pieces[d]):
			return false
	for d: int in pieces:
		count[d] -= int(pieces[d])
	return true

## Voraz con retroceso: con 1/2/5 las monedas limitadas pueden engañar al voraz puro.
func make_change(amount: int) -> Dictionary:
	var out := {}
	return out if _solve(amount, 0, out) else {"imposible": 1}

func can_change(amount: int) -> bool:
	return not make_change(amount).has("imposible")

func _solve(amount: int, i: int, out: Dictionary) -> bool:
	if amount == 0:
		return true
	if i >= DENOMS.size():
		return false
	var d: int = DENOMS[i]
	for n in range(mini(amount / d, int(count[d])), -1, -1):
		if n > 0:
			out[d] = n
		else:
			out.erase(d)
		if _solve(amount - n * d, i + 1, out):
			return true
	out.erase(d)
	return false
