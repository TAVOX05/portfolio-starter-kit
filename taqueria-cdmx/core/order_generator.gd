class_name OrderGenerator
extends RefCounted
## Arma los pedidos; cómo se dicen está en Habla.

const SALSAS: Array[String] = ["salsa_verde", "salsa_roja", "salsa_arbol"]

var rng: RandomNumberGenerator
var _serial := 0

func _init(p_rng: RandomNumberGenerator) -> void:
	rng = p_rng

func make(level: Dictionary, arch: Dictionary, burst := false) -> Order:
	var o := Order.new()
	_serial += 1
	o.id = "ORD_%s_%02d" % [String(level["turno"]).to_upper(), _serial]
	o.memory_fade_sec = float(level["memoria_seg"])
	var meats: Array = level["carnes"]
	var top := int(level["max_tacos"])
	var total := rng.randi_range(maxi(1, top / 3), top)
	if burst:
		total = top
	var kinds := mini([1, 1, 2, 2, 3][rng.randi() % 5], mini(total, meats.size()))
	var pool := meats.duplicate()
	var fancy := ["tripa", "lengua"].filter(func(m: String) -> bool: return m in meats)
	var veg := _roll_veg()
	for k in kinds:
		if pool.is_empty():
			break
		var it := Order.Item.new()
		it.meat = fancy[rng.randi() % fancy.size()] if (arch["vip"] and k == 0 and not fancy.is_empty()) else _crave(pool)
		pool = pool.filter(func(m: String) -> bool: return m != it.meat)
		it.qty = 1
		it.state = CookModel.default_state(it.meat)
		if it.meat == "tripa" and rng.randf() < 0.45:
			it.state = "suave"
		if rng.randf() < 0.22:
			it.tortilla = "con_copia"
		# A veces cada carne lleva su propia verdura; ahí es donde se falla.
		it.toppings = (veg if rng.randf() < 0.65 else _roll_veg()).duplicate()
		if it.meat == "pastor" and rng.randf() < 0.8:
			it.toppings.append("pina")
		o.items.append(it)
	var left := total - o.items.size()
	while left > 0:
		o.items[rng.randi() % o.items.size()].qty += 1
		left -= 1
	if rng.randf() < 0.45:
		o.extras.append(SALSAS[rng.randi() % 3])
	if rng.randf() < 0.3:
		o.extras.append("limon")
	if level["refrescos"] and rng.randf() < Db.DRINK_ODDS:
		o.extras.append(Db.DRINKS.keys()[rng.randi() % Db.DRINKS.size()])
	o.build_pending()
	o.dialogue = speak(o, arch)
	return o

## La gente no pide parejo: pastor y suadero mandan, la lengua es antojo caro.
func _crave(pool: Array) -> String:
	var sum := 0.0
	for m: String in pool:
		sum += float(Db.meats[m]["antojo"])
	var r := rng.randf() * sum
	for m: String in pool:
		r -= float(Db.meats[m]["antojo"])
		if r <= 0.0:
			return m
	return pool[-1]

func _roll_veg() -> Array[String]:
	var r := rng.randf()
	var out: Array[String] = []
	if r < 0.52:
		out.assign(["cebolla", "cilantro"])
	elif r < 0.72:
		out.assign(["cebolla"])
	elif r < 0.86:
		out.assign(["cilantro"])
	return out

func speak(o: Order, arch: Dictionary) -> String:
	var hello: Array = arch["saludo"]
	o.hello = hello[rng.randi() % hello.size()]
	return Habla.order(o)
