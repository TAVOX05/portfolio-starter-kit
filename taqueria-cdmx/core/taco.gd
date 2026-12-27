class_name Taco
extends RefCounted
## Un taco armándose en la barra.

const TOPPINGS := ["cebolla", "cilantro", "pina"]

var tortilla := "sencilla"        ## sencilla | con_copia
var meat := ""
var state := ""
var chop_quality := 1.0
var suadero_ratio := 1.0
var toppings: Array[String] = []
var meat_green := -1.0            ## punto de la carne (ChopPile.green); -1 = no lleva
var meat_lean := 0.0
var tortilla_punto := Punto.VERDE
var pina_cachada := false
var age := 0.0

func is_filled() -> bool:
	return meat != ""

## Qué tan en su punto va, de 0 a 1: mitad la carne y mitad la tortilla.
func punto() -> float:
	var t := Punto.worth(tortilla_punto)
	return t if meat_green < 0.0 else (t + meat_green) * 0.5

func lean() -> float:
	return Punto.lean(tortilla_punto) + meat_lean

func add_topping(t: String) -> bool:
	if t in toppings:
		return false
	toppings.append(t)
	return true
