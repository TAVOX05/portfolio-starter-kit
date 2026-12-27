class_name Career
extends RefCounted
## Lo que sobrevive entre turnos: dinero, fama, estrellas por día, lo que ya tiene el puesto, las rolas y el perro.
## Se empieza con suadero, longaniza y dos canciones; lo demás se compra con la ganancia.
## Un mal día no toca lo guardado: nadie quiebra.

const FIRULAIS_MEALS := 4
const ECONOMY := 2           ## 2 = precios de cartulina e insumos (0.11). Antes todo valía unas diez veces más
const STATIONS: Array[String] = ["hielera", "trompo", "tripa", "vaporera", "lengua"]
## Los escalones de la fama del puesto, que va de 0 a 100. Desde el segundo empieza a venir el que sí sabe.
const FAME := [[0, "Puesto nuevo"], [15, "Ya te ubican"], [35, "Famoso en la cuadra"], [55, "Famoso en la colonia"], [80, "Leyenda del barrio"]]

var money := 0.0
var fame := 0.0              ## 0 a 100: qué tan bien has servido últimamente
var day := 1                 ## el último día abierto
var stars: Array[int] = []   ## estrellas de cada día, desde el 1
var best: Array[int] = []    ## récord de cada día
var upgrades: Array[String] = []
var songs: Array[String] = []      ## las compradas; las de precio 0 ya vienen con el puesto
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

## Lo que se vende hoy. El campechano sale de revolver lo que ya hay, desde el día 2.
func menu(d: int) -> Array[String]:
	var out: Array[String] = ["suadero", "longaniza"]
	if d >= 2:
		out.append("campechano")
	for id: String in Db.upgrades:
		if id in upgrades and Db.upgrades[id].has("carne"):
			out.append(Db.upgrades[id]["carne"])
	return out

## El día, con lo que este puesto ya tiene para vender.
func outfit(level: Dictionary) -> Dictionary:
	var out := level.duplicate()
	if not out.has("carnes"):
		out["carnes"] = menu(int(level["dia"]))
	if not out.has("refrescos"):
		out["refrescos"] = "hielera" in upgrades
	return out

func playlist() -> Array[String]:
	var out: Array[String] = []
	for id: String in Db.songs:
		if id in songs or float(Db.songs[id]["precio"]) == 0.0:
			out.append(id)
	return out

func buy_song(id: String) -> bool:
	var cost := float(Db.songs[id]["precio"])
	if id in playlist() or money < cost:
		return false
	money -= cost
	songs.append(id)
	return true

func has_dog() -> bool:
	return dog_meals >= FIRULAIS_MEALS

func learn(what: String) -> void:
	if what not in learned:
		learned.append(what)

## Hay cosas que van sobre otras: la lengua necesita la vaporera.
func is_locked(id: String) -> bool:
	return Db.upgrades[id].has("pide") and Db.upgrades[id]["pide"] not in upgrades

func buy_upgrade(id: String) -> bool:
	var cost := float(Db.upgrades[id]["precio"])
	if id in upgrades or is_locked(id) or money < cost:
		return false
	money -= cost
	upgrades.append(id)
	return true

## La mejora más barata que falta: siempre hay algo por lo que ir. "" si ya tienes todas.
func next_upgrade() -> String:
	var out := ""
	for id: String in Db.upgrades:
		if id not in upgrades and not is_locked(id) and (out == "" or float(Db.upgrades[id]["precio"]) < float(Db.upgrades[out]["precio"])):
			out = id
	return out

func stars_of(d: int) -> int:
	return stars[d - 1] if d <= stars.size() else 0

func best_of(d: int) -> int:
	return best[d - 1] if d <= best.size() else 0

func total_stars() -> int:
	return stars.reduce(func(a: int, b: int) -> int: return a + b, 0)

## Escalón de la fama, de 0 a 4.
static func fame_level(f: float) -> int:
	var n := 0
	while n + 1 < FAME.size() and f >= FAME[n + 1][0]:
		n += 1
	return n

static func fame_name(f: float) -> String:
	return FAME[fame_level(f)][1]

## Cuánto llevas del escalón en el que vas, de 0 a 1.
static func fame_progress(f: float) -> float:
	var n := fame_level(f)
	return inverse_lerp(FAME[n][0], FAME[n + 1][0] if n + 1 < FAME.size() else 100, f)

## Guarda el resultado de un turno y le agrega al reporte lo que cambió.
func settle(report: Dictionary) -> Dictionary:
	var d := int(report["dia"])
	while stars.size() < d:
		stars.append(0)
		best.append(0)
	report["record"] = best[d - 1] > 0 and int(report["total"]) > best[d - 1]
	report["antes"] = money
	report["fama_antes"] = fame
	fame = float(report.get("fama", fame))
	money += maxf(0.0, float(report["total"]))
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
	return {"eco": ECONOMY, "songs": songs, "money": money, "fame": fame, "day": day, "stars": stars, "best": best, "upgrades": upgrades, "dog_meals": dog_meals,
		"best_combo": best_combo, "best_encore": best_encore, "learned": learned, "help": help}

func from_dict(d: Dictionary) -> void:
	money = maxf(0.0, float(d.get("money", 0.0)))
	for k: String in ["day", "dog_meals", "best_combo", "best_encore"]:
		set(k, int(d.get(k, get(k))))
	help = bool(d.get("help", true))
	upgrades.assign((d.get("upgrades", []) as Array).filter(func(u: String) -> bool: return Db.upgrades.has(u)))
	learned.assign(d.get("learned", []))
	songs.assign((d.get("songs", []) as Array).filter(func(x: String) -> bool: return Db.songs.has(x)))
	stars.assign((d.get("stars", []) as Array).map(func(n: float) -> int: return int(n)))
	best.assign((d.get("best", []) as Array).map(func(n: float) -> int: return int(n)))
	# Partidas de antes de las estrellas: cada día ya pasado vale una.
	while stars.size() < day - 1:
		stars.append(1)
	while best.size() < stars.size():
		best.append(0)
	# Antes de la 0.12 la fama eran las estrellas.
	fame = clampf(float(d.get("fame", minf(total_stars() * 3.3, 80.0))), 0.0, 100.0)
	if int(d.get("eco", 1)) < ECONOMY:
		_convert()

## Las estaciones que ya se usaban cada día antes de que se compraran.
static func usual(d: int) -> Array[String]:
	return STATIONS.slice(0, clampi(d - 1, 0, STATIONS.size()))

## Partidas de antes de los precios de cartulina: el dinero y los récords bajan a la escala nueva,
## y se quedan con las estaciones que ya usaban y con todas las canciones.
func _convert() -> void:
	money = roundf(money / 10.0)
	for i in best.size():
		best[i] /= 10
	for id in usual(day):
		if id not in upgrades:
			upgrades.append(id)
	if day > 1:
		songs.assign(Db.songs.keys().filter(func(x: String) -> bool: return float(Db.songs[x]["precio"]) > 0.0))
