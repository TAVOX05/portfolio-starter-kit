class_name Taco
extends RefCounted
## Un taco armándose en la barra.

const TOPPINGS := ["cebolla", "cilantro", "pina"]

var tortilla := "sencilla"        ## sencilla | con_copia
var tortilla_state := "caliente"  ## fria | caliente | quemada
var meat := ""
var state := ""
var chop_quality := 1.0
var suadero_ratio := 1.0
var toppings: Array[String] = []
var pina_cachada := false
var age := 0.0

func is_filled() -> bool:
	return meat != ""

func add_topping(t: String) -> bool:
	if t in toppings:
		return false
	toppings.append(t)
	return true

## Lo que costó en insumos, para cobrarse como merma si se tira.
func cost() -> float:
	var c := Db.COST_TORTILLA * (2.0 if tortilla == "con_copia" else 1.0)
	if is_filled():
		c += float(Db.meats[meat]["costo"])
	return c + 0.4 * toppings.size()
