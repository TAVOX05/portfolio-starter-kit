class_name Plate
extends RefCounted
## Plato de plástico con su bolsa. Se cambia la bolsa, no se lava el plato.

const CAPACITY := 8

var tacos: Array[Taco] = []
var extras: Array[String] = []   ## limon, salsas y refrescos (Db.DRINKS)
var owner: Customer              ## para quién es; lo reparte TacoQueue.assign

func clear() -> void:
	tacos.clear()
	extras.clear()
	owner = null

func first_unfilled() -> Taco:
	for t in tacos:
		if not t.is_filled():
			return t
	return null
