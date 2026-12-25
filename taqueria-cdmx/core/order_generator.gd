class_name OrderGenerator
extends RefCounted
## Arma pedidos y los dice como se dicen en la banqueta.

const NUM := ["", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete"]
const SALSAS := {
	"salsa_verde": "de la verde, por favor.",
	"salsa_roja": "de la roja, la asada.",
	"salsa_arbol": "de la que sí pica.",
}

var rng: RandomNumberGenerator
var _serial := 0

func _init(p_rng: RandomNumberGenerator) -> void:
	rng = p_rng

func make(level: Dictionary, arch: Dictionary, burst := false, drinks := 0) -> Order:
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
		o.extras.append(SALSAS.keys()[rng.randi() % 3])
	if rng.randf() < 0.3:
		o.extras.append("limon")
	if int(level["dia"]) >= Db.DRINKS_FROM_DAY and rng.randf() < Db.DRINK_ODDS and drinks > 0:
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
	var parts: Array[String] = []
	var same_veg := true
	for it in o.items:
		same_veg = same_veg and _veg_only(it) == _veg_only(o.items[0])
	for it in o.items:
		var s := "%s de %s" % ["un" if it.qty == 1 else NUM[it.qty], it.meat]
		if it.meat == "campechano":
			s = "un campechano" if it.qty == 1 else "%s campechanos" % NUM[it.qty]
		elif it.meat == "pastor":
			s = "%s al pastor" % ("uno" if it.qty == 1 else NUM[it.qty])
		elif it.qty == 1:
			s = "uno de %s" % it.meat
		if it.meat == "tripa":
			s += " bien dorada" if it.state == "bien_dorada" else " suave"
		if it.meat == "pastor" and "pina" not in it.toppings:
			s += " sin piña"
		if it.tortilla == "con_copia":
			s += " con copia"
		if not same_veg:
			s += " " + _veg_phrase(it)
		parts.append(s)
	var text := "%s %s" % [hello[rng.randi() % hello.size()], _join(parts)]
	if same_veg:
		text += ", todo " + _veg_phrase(o.items[0]) if o.items.size() > 1 else ", " + _veg_phrase(o.items[0])
	text += "."
	for e in o.extras:
		if e in Db.DRINKS:
			text += " Y un refresco de %s." % Db.DRINKS[e]
			continue
		text += " Y limones." if e == "limon" else " Pásame " + SALSAS[e]
	return text

static func _veg_only(it: Order.Item) -> Array:
	return it.toppings.filter(func(t: String) -> bool: return t != "pina")

static func _veg_phrase(it: Order.Item) -> String:
	var v := _veg_only(it)
	if v.size() == 2:
		return "con todo"
	if v.is_empty():
		return "sin verdura"
	return "con pura cebolla" if v[0] == "cebolla" else "con puro cilantro"

static func _join(parts: Array[String]) -> String:
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, -1)) + " y " + parts[-1]
