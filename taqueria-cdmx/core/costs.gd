class_name Costs
extends RefCounted
## Lo que cuesta cada cosa que sale del puesto. Precios de compra en CDMX a diciembre de 2026
## (data/insumos.json; las fuentes están en docs/GDD.md).

const GROUPS := {"carne": "Carne y manteca", "tortillas": "Tortillas", "verdura": "Verdura y salsas", "refrescos": "Refrescos", "gas": "Gas", "platos": "Bolsas y servilletas"}

## Una ración: precio por kilo entre lo que rinde, por los gramos que lleva. En piezas, la pieza.
static func each(id: String) -> float:
	var d: Dictionary = Db.supplies[id]
	if d["por"] != "kilo":
		return float(d["precio"])
	return float(d["precio"]) / 1000.0 * float(d["gramos"]) / float(d["rinde"])

static func meat(kind: String) -> float:
	if kind == "campechano":
		return (meat("suadero") + meat("longaniza")) * 0.5
	if not Db.meats.has(kind):
		return 0.0
	return each(kind) + (each("manteca") if kind in Kitchen.FRY else 0.0)

static func tortilla(copia: bool) -> float:
	return each("tortilla") * (2.0 if copia else 1.0)

static func toppings(t: Taco) -> float:
	return t.toppings.reduce(func(a: float, x: String) -> float: return a + each(x), 0.0)

static func taco(t: Taco) -> float:
	return meat(t.meat) + tortilla(t.tortilla == "con_copia") + toppings(t)

## Un taco sencillo con todo, ya con su gas: para decir en la tienda cuánto deja cada carne.
static func full_taco(kind: String) -> float:
	return meat(kind) + tortilla(false) + each("cebolla") + each("cilantro") + each("gas") + (each("pina") if kind == "pastor" else 0.0)
