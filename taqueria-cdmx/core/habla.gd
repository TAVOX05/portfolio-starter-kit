class_name Habla
extends RefCounted
## Cómo pide la gente. En español la frase tiene sus mañas («un campechano», «uno al pastor»); en los demás
## idiomas se arma con las piezas de data/habla.json.

const NUM := ["", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete"]
const SALSAS := {
	"salsa_verde": "de la verde, por favor.",
	"salsa_roja": "de la roja, la asada.",
	"salsa_arbol": "de la que sí pica.",
}

static var _book := {}

static func order(o: Order) -> String:
	var text := _spanish(o) if Idioma.now == "es" else _build(o)
	if not o.change.is_empty():
		text += " " + change(o)
	return text

## Lo que cambió a medio corte.
static func change(o: Order) -> String:
	var fmt := Idioma.t(o.change[0])
	return fmt % Idioma.t(o.change[1]) if o.change.size() > 1 else fmt

static func _spanish(o: Order) -> String:
	var parts: Array[String] = []
	var same_veg := _same_veg(o)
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
	var text := "%s %s" % [o.hello, _join(parts, ", ", " y ")]
	if same_veg:
		text += ", todo " + _veg_phrase(o.items[0]) if o.items.size() > 1 else ", " + _veg_phrase(o.items[0])
	text += "."
	for e in o.extras:
		if e in Db.DRINKS:
			text += " Y un refresco de %s." % Db.DRINKS[e]
			continue
		text += " Y limones." if e == "limon" else " Pásame " + SALSAS[e]
	return text

## Los demás idiomas: mismas piezas, otro orden.
static func _build(o: Order) -> String:
	if _book.is_empty():
		_book = Db._load("habla")
	var b: Dictionary = _book[Idioma.now]
	var parts: Array[String] = []
	var same_veg := _same_veg(o)
	for it in o.items:
		var mods := ""
		if it.meat == "pastor" and "pina" not in it.toppings:
			mods += b["sin_pina"]
		if it.tortilla == "con_copia":
			mods += b["copia"]
		if not same_veg:
			mods += b["cada_uno"][_veg(it)]
		var meat: String = b["carne"][it.meat + ("_" + it.state if it.meat == "tripa" else "")]
		parts.append(String(b["taco"]).format({"n": b["num"][it.qty], "carne": meat, "mas": mods}))
	var text := "%s%s%s" % [Idioma.t(o.hello), b["hueco"], _join(parts, b["coma"], b["y"])]
	if same_veg:
		text += b["todos" if o.items.size() > 1 else "uno"][_veg(o.items[0])]
	text += b["punto"]
	for e in o.extras:
		text += b["hueco"] + (String(b["refresco"]) % Idioma.t(Db.DRINKS[e]) if e in Db.DRINKS else String(b[e]))
	return text

static func _same_veg(o: Order) -> bool:
	return o.items.all(func(it: Order.Item) -> bool: return _veg_only(it) == _veg_only(o.items[0]))

static func _veg_only(it: Order.Item) -> Array:
	return it.toppings.filter(func(t: String) -> bool: return t != "pina")

static func _veg(it: Order.Item) -> String:
	var v := _veg_only(it)
	return "todo" if v.size() == 2 else ("nada" if v.is_empty() else String(v[0]))

static func _veg_phrase(it: Order.Item) -> String:
	return {"todo": "con todo", "nada": "sin verdura", "cebolla": "con pura cebolla", "cilantro": "con puro cilantro"}[_veg(it)]

static func _join(parts: Array[String], comma: String, last: String) -> String:
	if parts.size() == 1:
		return parts[0]
	return comma.join(parts.slice(0, -1)) + last + parts[-1]
