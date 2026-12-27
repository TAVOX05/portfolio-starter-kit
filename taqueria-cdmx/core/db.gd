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
static var calendar: Array = _load("calendario")

## Qué clase de día es: cuántas veces se junta la banda y cómo se le dice al jugador.
const KIND := {"normal": [1, ""], "finde": [2, "Fin de semana"], "quincena": [3, "Quincena"], "festivo": [3, "Día festivo"]}
const FIRST_RUSH := 2            ## el primer día es para agarrarle la onda: sin banda

static func rushes(l: Dictionary) -> int:
	return KIND[l.get("tipo", "normal")][0] if int(l["dia"]) >= FIRST_RUSH else 0

static func kind_name(l: Dictionary) -> String:
	return KIND[l.get("tipo", "normal")][1]

static func _load(file: String) -> Variant:
	var text := FileAccess.get_file_as_string("res://data/%s.json" % file)
	var parsed: Variant = JSON.parse_string(text)
	assert(parsed != null, "JSON inválido: %s" % file)
	return parsed

## Desde el día 7 las metas suben 2 % por día, hasta 60 %: más que eso y quien juega normal se atora.
const GOAL_RISE := 0.02
const GOAL_TOP := 0.6

## A partir del día 7 cada turno es el último nivel con más presión y la fecha que toque del calendario.
static func level(day: int) -> Dictionary:
	if day <= levels.size():
		return levels[day - 1]
	var l: Dictionary = levels[-1].duplicate(true)
	var extra := day - levels.size()
	l["dia"] = day
	l.merge(calendar[(extra - 1) % calendar.size()], true)
	l["llegada_seg"] = maxf(10.5, float(l["llegada_seg"]) - 0.25 * extra)
	l["estrellas"] = (l["estrellas"] as Array).map(func(n: float) -> int: return int(n * (1.0 + minf(GOAL_RISE * extra, GOAL_TOP)) / 10.0) * 10)
	return l
