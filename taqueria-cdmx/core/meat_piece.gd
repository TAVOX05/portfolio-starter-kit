class_name MeatPiece
extends RefCounted
## Una tanda en la manteca. Hasta 3 raciones se echan juntas y se cuecen parejo.

var meat: String
var portions := 1
var cook := 0.0        ## segundos-lumbre acumulados
var age := 0.0         ## segundos reales desde que cayó
var slot := 0          ## lugar físico alrededor de la bola

func _init(p_meat: String, p_slot: int) -> void:
	meat = p_meat
	slot = p_slot

func phase() -> String:
	return CookModel.phase(meat, cook)

## Ya no hay cómo salvarla: seca, pasada o hecha carbón.
func is_ruined() -> bool:
	return phase() in ["seca", "pasada", "quemada"]

## La ventana en la que hay que sacarla. `goal` es el término de tripa que se busca; si ya se le
## pasó lo suave, lo que sigue es dorarla.
func window(goal := "bien_dorada") -> Vector2:
	if meat != "tripa":
		return CookModel.window(meat, "jugoso_sellado")
	return CookModel.window("tripa", goal if cook < CookModel.window("tripa", goal).y else "bien_dorada")

## Su color ahorita. La tripa a medio dorar ya no está suave ni está dorada: todavía le falta.
func punto() -> int:
	if is_ruined():
		return Punto.PASADO
	return Punto.of(cook, CookModel.window(meat, phase())) if phase() in ChopPile.GOOD_STATES else Punto.CRUDO

## ¿Ya está en su punto?
func is_ready(goal := "bien_dorada") -> bool:
	return cook >= Punto.green(window(goal)).x + 0.05 and not is_ruined()
