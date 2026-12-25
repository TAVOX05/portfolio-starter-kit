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
