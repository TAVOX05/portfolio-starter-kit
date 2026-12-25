class_name Plate
extends RefCounted
## Plato de plástico con su bolsa. Se cambia la bolsa, no se lava el plato.

const CAPACITY := 8

var tacos: Array[Taco] = []
var extras: Array[String] = []   ## limon, salsa_verde, salsa_roja, salsa_arbol

func clear() -> void:
	tacos.clear()
	extras.clear()

func first_unfilled() -> Taco:
	for t in tacos:
		if not t.is_filled():
			return t
	return null
