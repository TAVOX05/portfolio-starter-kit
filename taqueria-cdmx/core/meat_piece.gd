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

## ¿Ya se puede sacar? `goal` es el término de tripa que se busca.
func is_ready(goal := "bien_dorada") -> bool:
	var want := "jugoso_sellado"
	if meat == "tripa":
		want = goal if cook < CookModel.window("tripa", "suave").y else "bien_dorada"
	return cook >= CookModel.window(meat, want).x + 0.2 and not is_ruined()
