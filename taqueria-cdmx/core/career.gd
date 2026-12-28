class_name Career
extends RefCounted
## Lo que sobrevive entre turnos: dinero, fama, estrellas por día, lo que ya tiene el puesto y las rolas.
## Se empieza con suadero, longaniza y dos canciones; lo demás se compra con la ganancia, por niveles,
## y las compras grandes piden además estrellas juntadas: repetir un día fácil da dinero, no estrellas.
## Un mal día no toca lo guardado: nadie quiebra.

const ECONOMY := 3           ## 2 = precios de cartulina e insumos (0.11); antes todo valía unas diez veces más. 3 = mejoras por niveles (0.13)
const STYLE := 0.01          ## cada prenda comprada, puesta o no: 1 % más de propina
const PIECES := ["mandil", "camisa", "pantalon", "cabeza"]
const NEAR := 2              ## a cuántos días de una etapa ya se apura su accesorio
const STATIONS: Array[String] = ["hielera", "trompo", "tripa", "vaporera", "lengua"]
## Los escalones de la fama del puesto, que va de 0 a 100. Desde el segundo empieza a venir el que sí sabe.
const FAME := [[0, "Puesto nuevo"], [15, "Ya te ubican"], [35, "Famoso en la cuadra"], [55, "Famoso en la colonia"], [80, "Leyenda del barrio"]]

var money := 0.0
var fame := 0.0              ## 0 a 100: qué tan bien has servido últimamente
var day := 1                 ## el último día abierto
var stars: Array[int] = []   ## estrellas de cada día, desde el 1
var best: Array[int] = []    ## récord de cada día
var upgrades: Array[String] = []   ## lo comprado; quien va en nivel 3 sale tres veces
var songs: Array[String] = []      ## las compradas; las de precio 0 ya vienen con el puesto
var closet: Array[String] = []     ## la ropa comprada; la de precio 0 ya la traía puesta
var worn := {}                     ## pieza -> lo que trae puesto el taquero, si no es lo de siempre
var best_combo := 1
var free_until := 1            ## los días que ya había abierto quien jugaba antes de los candados: esos no se le cierran
var help := true               ## puntos numerados de lo que sigue, todos los días
var learned: Array[String] = []   ## carnes ya despachadas y "tutorial": el compadre no repite

func effects() -> Dictionary:
	var fx := {}
	for id in upgrades:
		var e: Dictionary = Db.upgrades[id]["efecto"]
		for k: String in e:
			fx[k] = e[k][level_of(id) - 1]
	if not closet.is_empty():
		fx["facha"] = 1.0 + STYLE * closet.size()
	return fx

func level_of(id: String) -> int:
	return upgrades.count(id)

static func max_level(id: String) -> int:
	return (Db.upgrades[id]["precio"] as Array).size()

func is_maxed(id: String) -> bool:
	return level_of(id) >= max_level(id)

## Lo que cuesta el nivel que sigue, y cuántas estrellas pide.
func price(id: String) -> float:
	return float(Db.upgrades[id]["precio"][level_of(id)])

func stars_needed(id: String) -> int:
	return int(Db.upgrades[id]["estrellas"][level_of(id)])

## Compras hechas y las que hay en total, contando cada nivel.
static func all_buys() -> int:
	return Db.upgrades.keys().reduce(func(a: int, id: String) -> int: return a + max_level(id), 0)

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

# --- La ropa del taquero ---

func owns(id: String) -> bool:
	return id in closet or float(Db.outfits[id]["precio"]) == 0.0

## Lo que trae puesto en esa pieza. Sin comprar nada: lo de siempre.
func wearing(piece: String) -> String:
	return worn.get(piece, basics(piece))

static func basics(piece: String) -> String:
	for id: String in Db.outfits:
		if Db.outfits[id]["pieza"] == piece:
			return id
	return ""

## Todo lo que trae puesto: pieza -> prenda.
func look() -> Dictionary:
	var out := {}
	for piece: String in PIECES:
		out[piece] = wearing(piece)
	return out

func wear(id: String) -> void:
	if owns(id):
		worn[Db.outfits[id]["pieza"]] = id

func can_buy_outfit(id: String) -> bool:
	return not owns(id) and money >= float(Db.outfits[id]["precio"]) and total_stars() >= int(Db.outfits[id]["estrellas"])

## Se compra y se estrena de una vez.
func buy_outfit(id: String) -> bool:
	if not can_buy_outfit(id):
		return false
	money -= float(Db.outfits[id]["precio"])
	closet.append(id)
	wear(id)
	return true

func learn(what: String) -> void:
	if what not in learned:
		learned.append(what)

## Hay cosas que van sobre otras: la lengua necesita la vaporera.
func is_locked(id: String) -> bool:
	return Db.upgrades[id].has("pide") and Db.upgrades[id]["pide"] not in upgrades

func buy_upgrade(id: String) -> bool:
	if not can_buy(id):
		return false
	money -= price(id)
	upgrades.append(id)
	return true

func can_buy(id: String) -> bool:
	return not is_maxed(id) and not is_locked(id) and money >= price(id) and total_stars() >= stars_needed(id)

# --- El camino: cada etapa pide un accesorio y estrellas juntadas ---

## Lo que esa etapa pide de compras: id -> nivel. La última lo pide todo.
static func needs(stage: Dictionary) -> Dictionary:
	if stage["pide"] is String:
		var all := {}
		for id: String in Db.upgrades:
			all[id] = max_level(id)
		return all
	return stage["pide"]

## Lo que falta para abrir el día `d`: {"compras": [ids], "estrellas": las que pide}. Vacío si ya se puede.
func missing(d := day) -> Dictionary:
	if d <= free_until:
		return {}
	var buys: Array[String] = []
	var asked := 0
	for s: Dictionary in Db.stages:
		if int(s["dia"]) > d:
			break
		asked = maxi(asked, int(s["estrellas"]))
		var n := needs(s)
		for id: String in n:
			if level_of(id) < int(n[id]) and id not in buys:
				buys.append(id)
	if buys.is_empty() and total_stars() >= asked:
		return {}
	return {"compras": buys, "estrellas": asked if total_stars() < asked else 0}

## La etapa que sigue y todavía no se abre; {} si ya van todas.
func next_stage() -> Dictionary:
	for s: Dictionary in Db.stages:
		if int(s["dia"]) > day or (int(s["dia"]) == day and not missing().is_empty()):
			return s
	return {}

## Lo que conviene comprar ya porque abre la etapa que sigue: en cuanto está cerca, va primero.
func gate_buy() -> String:
	var s := next_stage()
	if s.is_empty():
		return ""
	var out := ""
	if int(s["dia"]) - day <= NEAR or not missing().is_empty():
		for id: String in missing(maxi(day, int(s["dia"]))).get("compras", []):
			if not is_locked(id) and (out == "" or price(id) < price(out)):
				out = id
	return out

## Ya abrió el último día con su puesto completo y sacó estrella: el juego se acabó, y puede seguir.
func has_won() -> bool:
	return "final" in learned

## Lo que sigue: lo más barato de lo que ya abrieron tus estrellas, o si no hay, lo que menos estrellas
## pide. Siempre hay algo por lo que ir; "" si ya tienes todo.
func next_upgrade() -> String:
	var out := gate_buy()
	if out != "":
		return out
	var least := INF
	for id: String in Db.upgrades:
		if is_maxed(id) or is_locked(id):
			continue
		var far := price(id) + 1e6 * maxi(0, stars_needed(id) - total_stars())
		if far < least:
			least = far
			out = id
	return out

## Todavía no ha comprado nada y ya le alcanza: toca enseñarle.
func first_buy() -> String:
	return next_upgrade() if upgrades.is_empty() and can_buy(next_upgrade()) else ""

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
	report["nuevas"] = maxi(0, int(report["estrellas"]) - stars[d - 1])
	report["fama_antes"] = fame
	fame = float(report.get("fama", fame))
	money += maxf(0.0, float(report["total"]))
	stars[d - 1] = maxi(stars[d - 1], int(report["estrellas"]))
	best[d - 1] = maxi(best[d - 1], int(report["total"]))
	best_combo = maxi(best_combo, int(report["mejor_combo"]))
	report["final"] = d >= Db.last_day and int(report["estrellas"]) > 0 and not has_won() and upgrades.size() >= all_buys()
	if report["final"]:
		learn("final")
	report["abre"] = d == day and stars[d - 1] > 0
	if report["abre"]:
		day += 1
	return report

## Todavía no saca ni un día: es su primera vez o empezó de cero.
func is_new() -> bool:
	return day == 1 and stars_of(1) == 0

func to_dict() -> Dictionary:
	return {"eco": ECONOMY, "songs": songs, "money": money, "fame": fame, "day": day, "stars": stars, "best": best, "upgrades": upgrades,
		"closet": closet, "worn": worn, "best_combo": best_combo, "free_until": free_until, "learned": learned, "help": help}

func from_dict(d: Dictionary) -> void:
	money = maxf(0.0, float(d.get("money", 0.0)))
	for k: String in ["day", "best_combo"]:
		set(k, int(d.get(k, get(k))))
	free_until = int(d.get("free_until", day))
	help = bool(d.get("help", true))
	upgrades.assign((d.get("upgrades", []) as Array).filter(func(u: String) -> bool: return Db.upgrades.has(u)))
	learned.assign(d.get("learned", []))
	songs.assign((d.get("songs", []) as Array).filter(func(x: String) -> bool: return Db.songs.has(x)))
	closet.assign((d.get("closet", []) as Array).filter(func(x: String) -> bool: return Db.outfits.has(x)))
	worn.clear()
	for id: String in (d.get("worn", {}) as Dictionary).values():
		if Db.outfits.has(id):
			wear(id)
	stars.assign((d.get("stars", []) as Array).map(func(n: float) -> int: return int(n)))
	best.assign((d.get("best", []) as Array).map(func(n: float) -> int: return int(n)))
	# Partidas de antes de las estrellas: cada día ya pasado vale una.
	while stars.size() < day - 1:
		stars.append(1)
	while best.size() < stars.size():
		best.append(0)
	# Antes de la 0.12 la fama eran las estrellas.
	fame = clampf(float(d.get("fame", minf(total_stars() * 3.3, 80.0))), 0.0, 100.0)
	var eco := int(d.get("eco", 1))
	if eco < 2:
		_convert()
	if eco < 3:                      # lo que ya era suyo sirve igual que antes: eso es el nivel 3, o el último
		for id: String in upgrades.duplicate():
			while level_of(id) < mini(3, max_level(id)):
				upgrades.append(id)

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
		songs.assign(["fiesta_en_la_esquina", "sabor_del_comal", "fuego_en_el_asfalto"])      # las que entonces eran de todos
