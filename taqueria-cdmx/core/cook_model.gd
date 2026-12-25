class_name CookModel
extends RefCounted
## Modelo de cocción. El tiempo se mide en «segundos-lumbre»: segundos reales
## multiplicados por la temperatura de la manteca. Contar en la cabeza no basta:
## si echas mucha carne fría, la manteca baja y la ventana se recorre.

## Color de cada fase en el eje 0..1 del shader (crudo -> suave -> dorado -> carbón).
const SHADER_KEYS := {
	"tripa": [[0.0, 0.0], [6.0, 0.28], [10.5, 0.40], [14.0, 0.62], [18.5, 0.74], [20.5, 0.86], [25.0, 1.0]],
	"suadero": [[0.0, 0.0], [5.0, 0.38], [11.5, 0.66], [17.0, 0.84], [22.0, 1.0]],
	"longaniza": [[0.0, 0.0], [7.5, 0.40], [13.0, 0.66], [16.0, 0.84], [20.0, 1.0]],
}

## Nombre de la fase en la que está una carne de choricera.
static func phase(meat: String, t: float) -> String:
	var phases: Dictionary = Db.meats[meat]["fases"]
	for key: String in phases:
		if t < float(phases[key]):
			return key
	return "quemada"

## Límites [inicio, fin) de una fase, en segundos-lumbre.
static func window(meat: String, wanted: String) -> Vector2:
	var start := 0.0
	var phases: Dictionary = Db.meats[meat]["fases"]
	for key: String in phases:
		if key == wanted:
			return Vector2(start, float(phases[key]))
		start = float(phases[key])
	return Vector2(start, INF)

## Avance visual 0..1 que consume carne_grasa.gdshader.
static func shader_doneness(meat: String, t: float) -> float:
	var keys: Array = SHADER_KEYS.get(meat, SHADER_KEYS["suadero"])
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return remap(t, keys[i - 1][0], keys[i][0], keys[i - 1][1], keys[i][1])
	return 1.0

## Fase correcta por omisión para una carne que no pide término.
static func default_state(meat: String) -> String:
	match meat:
		"suadero", "longaniza", "campechano": return "jugoso_sellado"
		"tripa": return "bien_dorada"
		"pastor": return "dorado"
	return "al_vapor"
