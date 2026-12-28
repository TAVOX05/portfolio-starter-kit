extends SceneTree
## Prueba de dificultad y de economía: carreras completas con tres tipos de jugador.
##   godot --headless --path . -s tests/balance.gd -- [semillas] [dias] [tipo] [primera semilla]
## Carreras largas (90 días) dicen cuánto dura el juego: al final sale en qué día se compró cada cosa.
## Cada renglón es un turno jugado, aunque se repita el día. «neto» es lo que deja el turno; p20 y p80 sirven para fijar las estrellas de levels.json.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() > 0 else 12
	var days := int(args[1]) if args.size() > 1 else 8
	var from := int(args[3]) if args.size() > 3 else 0
	var kinds: Array = [args[2]] if args.size() > 2 else ["machacador", "aprendiz", "maestro"]
	for kind: String in kinds:
		var rows := []
		for d in days:
			rows.append([])
		var stuck := 0
		_blocked = 0
		var won := []
		var owned := 0.0
		var first_buy := 0
		var bought := {}                 ## compra -> en qué día cayó en cada carrera
		for s in range(from, from + seeds):
			var career := Career.new()
			_tries = {}
			career.upgrades.append("hielera")      # la del tutorial
			for d in days:
				var r := run_shift(career, kind, 1000 * s + d, _pick(career))      # sin estrella se repite el día
				rows[d].append(r)
				stuck += int(r["estrellas"] == 0)
				if r["final"]:
					won.append(d + 1)
				var had := career.upgrades.size()
				_shop(career)
				for i in range(had, career.upgrades.size()):
					var id := career.upgrades[i]
					var what := "%s %d" % [id, career.upgrades.slice(0, i + 1).count(id)]
					bought.get_or_add(what, []).append(d + 1)
				r["juntadas"] = career.total_stars()
				r["guardado"] = career.money
				r["tiene"] = career.upgrades.size() + career.songs.size()
				if d == 0 and career.upgrades.size() > had:
					first_buy += 1
			owned += career.upgrades.size()
		print("\n== %s: turnos sin estrella %d/%d, compra algo tras el día 1 en %d/%d, mejoras al final %.1f de %d" % [kind, stuck, seeds * days, first_buy, seeds, owned / seeds, Career.all_buys()])
		for d in days:
			if days > 20 and d % 5 != 4 and d > 9:
				continue
			var g: Array = rows[d]
			var t: Array = g.map(func(r: Dictionary) -> int: return r["total"])
			t.sort()
			print("  turno %2d: neto %5d (p20 %5d, p80 %5d)  estrellas %.1f  tacos %4.1f  sin fallar %4.1f  perdidos %.1f  combo %.1f  fiestas %.1f  |  ventas %4d  propina %4d  insumos %4d  regado %3d  tiene %.1f  |  en verde %2d%%  perfecto %2d%%  fama %2d  |  juntadas %3d  guardado %5d  va en el día %.1f" % [d + 1, _avg(g, "total"), t[t.size() / 5], t[t.size() * 4 / 5],
				_avg(g, "estrellas"), _avg(g, "tacos"), _avg(g, "perfectos"), _avg(g, "perdidos"), _avg(g, "mejor_combo"), _avg(g, "fiestas"), _avg(g, "venta_tacos") + _avg(g, "venta_refrescos"), _avg(g, "propinas"), _avg(g, "gastado") - _avg(g, "regado"), _avg(g, "regado"), _avg(g, "tiene"), _avg(g, "en_punto"), _avg(g, "perfecto"), _avg(g, "fama"), _avg(g, "juntadas"), _avg(g, "guardado"), _avg(g, "dia")])
		print("  final en el turno %s; turnos con candado %.1f por carrera" % [str(won), float(_blocked) / seeds])
		print("  compras: ", ", ".join(bought.keys().map(func(k: String) -> String: return "%s día %s" % [k, "/".join(bought[k].map(func(n: int) -> String: return str(n)))])))
	quit()

## Con candado se regresa: por estrellas, al día que menos tiene; por dinero, al más reciente.
func _pick(career: Career) -> int:
	var need := career.missing()
	if need.is_empty():
		return career.day
	_blocked += 1
	if int(need["estrellas"]) == 0:
		return career.day - 1
	for d in range(1, career.day):      # con mejor equipo, los primeros ya se dejan
		if career.stars_of(d) < 3 and _tries.get(d, 0) < 3 + _blocked / 30:
			_tries[d] = _tries.get(d, 0) + 1
			return d
	return career.day - 1

var _blocked := 0
var _tries := {}

func _avg(rows: Array, k: String) -> float:
	return rows.reduce(func(a: float, r: Dictionary) -> float: return a + float(r[k]), 0.0) / rows.size()

## Compra lo que le alcance, de barato a caro, como cualquiera; las rolas cuando sobra.
func _shop(career: Career) -> void:
	while career.next_upgrade() != "" and career.buy_upgrade(career.next_upgrade()):
		pass
	for id: String in Db.songs:
		if career.money > 2.0 * float(Db.songs[id]["precio"]):
			career.buy_song(id)

func run_shift(career: Career, kind: String, seed_value: int, day: int) -> Dictionary:
	var shift := Shift.new(career, Db.level(day), seed_value)
	var bot := Bot.new(kind, shift, seed_value + 7)
	var guard := 0
	while not shift.is_finished() and guard < 60000:
		shift.tick(0.05)
		bot.tick(0.05)
		guard += 1
	if guard >= 60000:
		printerr("ERROR: turno que no termina: ", kind, " día ", day)
	return career.settle(shift.close())
