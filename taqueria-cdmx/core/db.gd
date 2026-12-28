class_name Db
extends RefCounted
## Datos de diseño. Todo lo ajustable vive en res://data/*.json, no en el código.

## Refrescos bien fríos: un solo precio, tres sabores.
const DRINKS := {"refresco_cola": "cola", "refresco_toronja": "toronja", "refresco_manzana": "manzana"}
const DRINK_PRICE := 45
const DRINK_ODDS := 0.4          ## qué tantos clientes piden uno

static var meats: Dictionary = _load("meats")
static var levels: Array = _load("levels")
static var archetypes: Dictionary = _load("archetypes")
static var events: Dictionary = _load("events")
static var upgrades: Dictionary = _load("upgrades")
static var supplies: Dictionary = _load("insumos")
static var songs: Dictionary = _load("canciones")
static var outfits: Dictionary = _load("atuendos")
static var stages: Array = _load("etapas")
static var calendar: Array = _load("calendario")

## Qué clase de día es: cuántas veces se junta la banda y cómo se le dice al jugador.
const KIND := {"normal": [1, ""], "finde": [2, "Fin de semana"], "quincena": [3, "Quincena"], "festivo": [3, "Día festivo"]}
const RUSH_TOP := 3
const FIRST_RUSH := 2            ## el primer día es para agarrarle la onda: sin banda

static func rushes(l: Dictionary) -> int:
	return mini(RUSH_TOP, KIND[l.get("tipo", "normal")][0] + int(l.get("banda", 0))) if int(l["dia"]) >= FIRST_RUSH else 0

static func kind_name(l: Dictionary) -> String:
	return KIND[l.get("tipo", "normal")][1]

static func _load(file: String) -> Variant:
	var text := FileAccess.get_file_as_string("res://data/%s.json" % file)
	var parsed: Variant = JSON.parse_string(text)
	assert(parsed != null, "JSON inválido: %s" % file)
	return parsed

## El último día del camino. Después se puede seguir abriendo, ya sin candados.
static var last_day := int(stages[-1]["dia"])

## En qué etapa cae ese día.
static func stage_of(day: int) -> int:
	var n := 0
	while n + 1 < stages.size() and day >= int(stages[n + 1]["dia"]):
		n += 1
	return n

## A partir del día 7 cada turno es el último nivel con más presión y la fecha que toque del calendario.
static func level(day: int) -> Dictionary:
	if day <= levels.size():
		return levels[day - 1]
	var l: Dictionary = levels[-1].duplicate(true)
	var extra := day - levels.size()
	l["dia"] = day
	l.merge(calendar[(extra - 1) % calendar.size()], true)
	l["llegada_seg"] = maxf(10.5, float(l["llegada_seg"]) - 0.25 * extra)
	# El reto lo pone la etapa: menos paciencia, aros más rápidos, la franja perfecta y metas que van subiendo.
	var n := stage_of(day)
	var s: Dictionary = stages[n]
	var next: Dictionary = stages[mini(n + 1, stages.size() - 1)]
	var k := inverse_lerp(s["dia"], next["dia"], day) if next != s else 0.0
	l["estrellas"] = range(3).map(func(i: int) -> int: return int(lerpf(s["metas"][i], next["metas"][i], k) / 10.0) * 10)
	l["paciencia"] = float(l["paciencia"]) * float(s["paciencia"])
	for key: String in ["perfecto", "aros", "banda"]:
		if s.has(key):
			l[key] = s[key]
	if day == last_day:
		l["titulo"] = s["nombre"]
		l["tipo"] = "festivo"
		l["turno"] = "noche"
	return l
