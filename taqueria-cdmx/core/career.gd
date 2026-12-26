class_name Career
extends RefCounted
## Lo que sobrevive entre turnos: dinero, estrellas por día, mejoras y el perro.
## Lo guardado solo se gasta en mejoras: regarla se paga con lo del turno y nadie quiebra.

const FIRULAIS_MEALS := 4
const VIP_STARS := 4         ## con esta fama empieza a venir el que sí sabe

var money := 0.0
var day := 1                 ## el último día abierto
var stars: Array[int] = []   ## estrellas de cada día, desde el 1
var best: Array[int] = []    ## récord de cada día
var upgrades: Array[String] = []
var dog_meals := 0
var best_combo := 1
var best_encore := 0
var help := true               ## puntos numerados de lo que sigue, todos los días
var learned: Array[String] = []   ## carnes ya despachadas y "tutorial": el compadre no repite

func effects() -> Dictionary:
	var fx := {}
	for id in upgrades:
		var e: Dictionary = Db.upgrades[id]["efecto"]
		for k: String in e:
			fx[k] = e[k]
	return fx

func has_dog() -> bool:
	return dog_meals >= FIRULAIS_MEALS

func learn(what: String) -> void:
	if what not in learned:
		learned.append(what)

func buy_upgrade(id: String) -> bool:
	var cost := float(Db.upgrades[id]["precio"])
	if id in upgrades or money < cost:
		return false
	money -= cost
	upgrades.append(id)
	return true

## La mejora más barata que falta: siempre hay algo por lo que ir. "" si ya tienes todas.
func next_upgrade() -> String:
	var out := ""
	for id: String in Db.upgrades:
		if id not in upgrades and (out == "" or float(Db.upgrades[id]["precio"]) < float(Db.upgrades[out]["precio"])):
			out = id
	return out

func stars_of(d: int) -> int:
	return stars[d - 1] if d <= stars.size() else 0

func best_of(d: int) -> int:
	return best[d - 1] if d <= best.size() else 0

func total_stars() -> int:
	return stars.reduce(func(a: int, b: int) -> int: return a + b, 0)

## Guarda el resultado de un turno y le agrega al reporte lo que cambió.
func settle(report: Dictionary) -> Dictionary:
	var d := int(report["dia"])
	while stars.size() < d:
		stars.append(0)
		best.append(0)
	report["record"] = best[d - 1] > 0 and int(report["total"]) > best[d - 1]
	report["antes"] = money
	money += float(report["total"])
	stars[d - 1] = maxi(stars[d - 1], int(report["estrellas"]))
	best[d - 1] = maxi(best[d - 1], int(report["total"]))
	best_combo = maxi(best_combo, int(report["mejor_combo"]))
	best_encore = maxi(best_encore, int(report["ultimas"]))
	report["abre"] = d == day and stars[d - 1] > 0
	if report["abre"]:
		day += 1
	return report

## Todavía no saca ni un día: es su primera vez o empezó de cero.
func is_new() -> bool:
	return day == 1 and stars_of(1) == 0

func to_dict() -> Dictionary:
	return {"money": money, "day": day, "stars": stars, "best": best, "upgrades": upgrades, "dog_meals": dog_meals,
		"best_combo": best_combo, "best_encore": best_encore, "learned": learned, "help": help}

func from_dict(d: Dictionary) -> void:
	money = maxf(0.0, float(d.get("money", 0.0)))
	for k: String in ["day", "dog_meals", "best_combo", "best_encore"]:
		set(k, int(d.get(k, get(k))))
	help = bool(d.get("help", true))
	upgrades.assign((d.get("upgrades", []) as Array).filter(func(u: String) -> bool: return Db.upgrades.has(u)))
	learned.assign(d.get("learned", []))
	stars.assign((d.get("stars", []) as Array).map(func(n: float) -> int: return int(n)))
	best.assign((d.get("best", []) as Array).map(func(n: float) -> int: return int(n)))
	# Partidas de antes de las estrellas: cada día ya pasado vale una.
	while stars.size() < day - 1:
		stars.append(1)
	while best.size() < stars.size():
		best.append(0)
