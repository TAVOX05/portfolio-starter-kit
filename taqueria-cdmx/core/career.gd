class_name Career
extends RefCounted
## Lo que sobrevive entre turnos: dinero, reputación, mejoras, deudas y el perro.

const START_MONEY := 700.0
const LOAN := 800.0
const LOAN_DEBT := 1000.0
const LOAN_PAYMENT := 200.0
const FIRULAIS_MEALS := 4

var money := START_MONEY
var reputation := 0
var day := 1
var upgrades: Array[String] = []
var carry := {}              ## carne que aguantó en hielo para mañana
var debt := 0.0
var loans := 0
var dog_meals := 0
var best_streak := 0
var best_encore := 0
var over := false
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

## `basket`: raciones por insumo. Cobra y devuelve el stock con el que abres.
func purchase(basket: Dictionary) -> Dictionary:
	var cost := basket_cost(basket)
	if cost > money:
		return {}
	money -= cost
	var stock := carry.duplicate()
	for k: String in basket:
		stock[k] = int(stock.get(k, 0)) + int(basket[k])
	carry = {}
	return stock

static func basket_cost(basket: Dictionary) -> float:
	var c := 0.0
	for k: String in basket:
		c += float(basket[k]) * Db.unit_cost(k)
	return c

## Demanda esperada: es el consejo que da la marchanta.
static func forecast(level: Dictionary, seats := 4) -> Dictionary:
	var customers := float(level["seg"]) / float(level["llegada_seg"])
	customers = minf(customers, seats * 4.0)
	var tacos := customers * (float(level["max_tacos"]) * 0.68)
	var buyable: Array = level["carnes"].filter(func(m: String) -> bool: return m != "campechano")
	var weights := {}
	var sum := 0.0
	for m: String in buyable:
		var w := float(Db.meats[m]["antojo"])
		if m in ["suadero", "longaniza"] and "campechano" in level["carnes"]:
			w += 0.5 * float(Db.meats["campechano"]["antojo"])
		weights[m] = w
		sum += w
	var out := {}
	for m: String in buyable:
		out[m] = ceili(tacos * float(weights[m]) / sum) + 2   # que sobre poquito: casi todo aguanta
	out["tortilla"] = ceili(tacos * 1.5) + 10
	if int(level["dia"]) >= Db.DRINKS_FROM_DAY:
		out["refresco"] = ceili(customers * Db.DRINK_ODDS)
	return out

## Aplica el corte de caja. Devuelve el reporte ya con el saldo final.
func settle(report: Dictionary) -> Dictionary:
	money += float(report["ventas"]) + float(report["propinas"]) - float(report["cuota"]) - float(report["sueldo"]) - float(report["multas"])
	if debt > 0.0:
		var pay := minf(debt, LOAN_PAYMENT)
		debt -= pay
		money -= pay
		report["abono"] = pay
	reputation = clampi(reputation + int(report["reputacion"]), 0, 1000)
	best_streak = maxi(best_streak, int(report["mejor_racha"]))
	best_encore = maxi(best_encore, int(report["ultimas"]))
	carry = report["sobrante"]
	day += 1
	if money < 0.0:
		if loans == 0:
			loans += 1
			money += LOAN
			debt += LOAN_DEBT
			report["prestamo"] = true
		else:
			over = true
	report["saldo"] = money
	return report

func to_dict() -> Dictionary:
	return {"money": money, "reputation": reputation, "day": day, "upgrades": upgrades, "carry": carry,
		"debt": debt, "loans": loans, "dog_meals": dog_meals, "best_streak": best_streak,
		"best_encore": best_encore, "over": over, "learned": learned, "help": help}

func from_dict(d: Dictionary) -> void:
	for k: String in ["money", "debt"]:
		set(k, float(d.get(k, get(k))))
	for k: String in ["reputation", "day", "loans", "dog_meals", "best_streak", "best_encore"]:
		set(k, int(d.get(k, get(k))))
	over = bool(d.get("over", false))
	help = bool(d.get("help", true))
	upgrades.assign(d.get("upgrades", []))
	learned.assign(d.get("learned", []))
	carry = d.get("carry", {})
