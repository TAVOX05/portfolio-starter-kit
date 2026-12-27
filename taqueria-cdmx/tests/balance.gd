extends SceneTree
## Prueba de dificultad y de economía: carreras completas con tres tipos de jugador.
##   godot --headless --path . -s tests/balance.gd -- [semillas] [dias] [tipo]
## «neto» es lo que deja el turno; p20 y p80 sirven para fijar las estrellas de levels.json.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() > 0 else 12
	var days := int(args[1]) if args.size() > 1 else 8
	var kinds: Array = [args[2]] if args.size() > 2 else ["machacador", "aprendiz", "maestro"]
	for kind: String in kinds:
		var rows := []
		for d in days:
			rows.append([])
		var stuck := 0
		var owned := 0.0
		var first_buy := 0
		for s in seeds:
			var career := Career.new()
			for d in days:
				var r := run_shift(career, kind, 1000 * s + d, d + 1)
				rows[d].append(r)
				stuck += int(r["estrellas"] == 0)
				var had := career.upgrades.size()
				_shop(career)
				r["tiene"] = career.upgrades.size() + career.songs.size()
				if d == 0 and career.upgrades.size() > had:
					first_buy += 1
			owned += career.upgrades.size()
		print("\n== %s: turnos sin estrella %d/%d, compra algo tras el día 1 en %d/%d, mejoras al final %.1f de %d" % [kind, stuck, seeds * days, first_buy, seeds, owned / seeds, Db.upgrades.size()])
		for d in days:
			var g: Array = rows[d]
			var t: Array = g.map(func(r: Dictionary) -> int: return r["total"])
			t.sort()
			print("  día %2d: neto %5d (p20 %5d, p80 %5d)  estrellas %.1f  tacos %4.1f  sin fallar %4.1f  perdidos %.1f  combo %.1f  fiestas %.1f  |  ventas %4d  propina %4d  insumos %4d  regado %3d  tiene %.1f  |  en verde %2d%%  fama %2d" % [d + 1, _avg(g, "total"), t[t.size() / 5], t[t.size() * 4 / 5],
				_avg(g, "estrellas"), _avg(g, "tacos"), _avg(g, "perfectos"), _avg(g, "perdidos"), _avg(g, "mejor_combo"), _avg(g, "fiestas"), _avg(g, "venta_tacos") + _avg(g, "venta_refrescos"), _avg(g, "propinas"), _avg(g, "gastado") - _avg(g, "regado"), _avg(g, "regado"), _avg(g, "tiene"), _avg(g, "en_punto"), _avg(g, "fama")])
	quit()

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
