class_name Db
extends RefCounted
## Datos de diseño. Todo lo ajustable vive en res://data/*.json, no en el código.

const COST_TORTILLA := 0.7
## Refrescos bien fríos: un solo precio y un solo inventario, tres sabores.
const DRINKS := {"refresco_cola": "cola", "refresco_toronja": "toronja", "refresco_manzana": "manzana"}
const DRINK_COST := 11.0
const DRINK_PRICE := 22
const DRINK_ODDS := 0.4          ## qué tantos clientes piden uno
const DRINKS_FROM_DAY := 2
const COPIA_EXTRA := 2           ## la copia se cobra: dos pesitos

static var meats: Dictionary = _load("meats")
static var levels: Array = _load("levels")
static var archetypes: Dictionary = _load("archetypes")
static var events: Dictionary = _load("events")
static var upgrades: Dictionary = _load("upgrades")

static func _load(file: String) -> Variant:
	var text := FileAccess.get_file_as_string("res://data/%s.json" % file)
	var parsed: Variant = JSON.parse_string(text)
	assert(parsed != null, "JSON inválido: %s" % file)
	return parsed

static func unit_cost(item: String) -> float:
	match item:
		"tortilla": return COST_TORTILLA
		"refresco": return DRINK_COST
	return float(meats[item]["costo"])

static func price(item: String) -> int:
	return DRINK_PRICE if item == "refresco" else int(meats[item]["precio"])

static func item_name(item: String) -> String:
	return {"tortilla": "Tortilla", "refresco": "Refrescos"}.get(item, meats.get(item, {}).get("nombre", item))

## A partir del día 7 cada turno repite el último nivel con más presión.
static func level(day: int) -> Dictionary:
	if day <= levels.size():
		return levels[day - 1]
	var l: Dictionary = levels[-1].duplicate(true)
	var extra := day - levels.size()
	l["dia"] = day
	l["titulo"] = ["Quincena en puente", "Partido en el Azteca", "Viernes de lluvia", "Fiesta patronal"][extra % 4]
	l["turno"] = ["noche", "tarde", "antro", "manana"][extra % 4]
	l["llegada_seg"] = maxf(10.5, float(l["llegada_seg"]) - 0.25 * extra)
	l["cuota"] = int(l["cuota"]) + 12 * extra
	return l
