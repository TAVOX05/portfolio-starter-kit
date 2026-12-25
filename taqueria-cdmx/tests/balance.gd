extends SceneTree
## Prueba de dificultad: corre carreras completas con tres tipos de jugador.
##   godot --headless --path . -s tests/balance.gd -- [semillas] [dias] [tipo]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() > 0 else 12
	var days := int(args[1]) if args.size() > 1 else 8
	var kinds: Array = [args[2]] if args.size() > 2 else ["machacador", "aprendiz", "maestro"]
	for kind: String in kinds:
		var per_day := []
		for d in days:
			per_day.append({"n": 0, "tacos": 0, "perdidos": 0, "perfectos": 0, "neto": 0.0, "merma": 0.0})
		var broke := 0
		var money := 0.0
		var rep := 0
		var survived := 0
		for s in seeds:
			var career := Career.new()
			for d in days:
				var before := career.money + _invested(career)
				var rep_d := run_shift(career, kind, 1000 * s + d)
				var p: Dictionary = per_day[d]
				p["n"] += 1
				for k: String in ["tacos", "perdidos", "perfectos", "merma"]:
					p[k] += rep_d[k]
				p["neto"] += career.money + _invested(career) - before - (Career.LOAN if rep_d.get("prestamo", false) else 0.0)
				_shop(career)
				if career.over:
					broke += 1
					break
				survived += 1
			money += career.money + _invested(career)
			rep += career.reputation
		print("\n== %s: quiebra %d/%d carreras, valor final medio $%d, reputación media %d" % [kind, broke, seeds, int(money / seeds), rep / seeds])
		for d in days:
			var p: Dictionary = per_day[d]
			if p["n"] > 0:
				print("  día %d (n=%d): neto %+5d  tacos %3d  perfectos %.1f  perdidos %.1f  merma $%d" % [d + 1, p["n"], int(p["neto"] / p["n"]), p["tacos"] / p["n"], float(p["perfectos"]) / p["n"], float(p["perdidos"]) / p["n"], int(p["merma"] / p["n"])])
	quit()

## Compra lo más barato que deje colchón para el mandado de mañana.
func _shop(career: Career) -> void:
	for id: String in Db.upgrades:
		if id not in career.upgrades and career.money > float(Db.upgrades[id]["precio"]) + 450.0:
			career.buy_upgrade(id)
			return

func _invested(c: Career) -> float:
	var t := 0.0
	for u in c.upgrades:
		t += float(Db.upgrades[u]["precio"])
	return t

func run_shift(career: Career, kind: String, seed_value: int) -> Dictionary:
	var level := Db.level(career.day)
	var basket := Career.forecast(level)
	for m: String in basket:
		basket[m] = maxi(0, int(basket[m]) - int(career.carry.get(m, 0)))
	# El maestro ya sabe que no va a despachar toda la fila; el aprendiz compra de más.
	if kind == "maestro" and career.day > 3:
		for m: String in basket:
			basket[m] = int(basket[m] * 0.85)
	while Career.basket_cost(basket) > career.money and Career.basket_cost(basket) > 1.0:
		for m: String in basket:
			basket[m] = int(basket[m] * 0.85)
	var stock := career.purchase(basket)
	var shift := Shift.new(career, level, stock, seed_value)
	var bot := Bot.new(kind, shift, seed_value + 7)
	var guard := 0
	while not shift.is_finished() and guard < 60000:
		shift.tick(0.05)
		bot.tick(0.05)
		guard += 1
	return career.settle(shift.close())
