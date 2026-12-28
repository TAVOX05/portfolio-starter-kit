class_name ChopPile
extends RefCounted
## Montón de carne sobre el tronco. El machete exige ritmo: ni aporrear ni dormirse.

const RHYTHM_MIN := 0.15   ## más rápido que esto, el golpe rebota y no corta
const RHYTHM_MAX := 0.9
const PUREE_EXTRA := 5     ## golpes de más antes de volverlo puré
const COLD_AFTER := 38.0
const GOOD_STATES := ["jugoso_sellado", "suave", "bien_dorada", "al_vapor"]

var portions := {}         ## carne -> raciones que entraron al montón (define la proporción)
var left := 0              ## raciones que quedan por servir
var state := ""
var green := 1.0           ## qué parte se sacó en verde; -1 = al vapor, que no lleva punto
var lean := 0.0            ## de qué lado falló lo demás (Punto.lean)
var gold := 0.0            ## y cuánto cayó en la franja perfecta
var hits := 0
var good_hits := 0
var last_hit := -10.0
var clock := 0.0
var age := 0.0

func is_empty() -> bool:
	return left <= 0

func is_mixed() -> bool:
	return portions.has("suadero") and portions.has("longaniza")

func kind() -> String:
	if is_empty():
		return ""
	return "campechano" if is_mixed() else String(portions.keys()[0])

## Solo suadero y longaniza se revuelven; lo demás es revoltura y no se acepta.
func accepts(meat: String) -> bool:
	if is_empty() or portions.has(meat):
		return true
	return meat in ["suadero", "longaniza"] and (portions.has("suadero") or portions.has("longaniza"))

func add(meat: String, n: int, p_state: String, p_green := 1.0, p_lean := 0.0, p_gold := 0.0) -> void:
	if is_empty():
		clear()
	# Un pedazo malo echa a perder el montón entero; suave con dorada queda «a medias».
	if state == "" or p_state not in GOOD_STATES:
		state = p_state
	elif state in GOOD_STATES and state != p_state:
		state = "a_medias"
	# La proporción cuenta lo que hay ahorita, no lo que ya se sirvió.
	if portions.size() == 1:
		portions[portions.keys()[0]] = left
	portions[meat] = int(portions.get(meat, 0)) + n
	green = p_green if left == 0 else (green * left + p_green * n) / (left + n)
	lean = p_lean if left == 0 else (lean * left + p_lean * n) / (left + n)
	gold = p_gold if left == 0 else (gold * left + p_gold * n) / (left + n)
	left += n
	_served = false
	hits = 0
	good_hits = 0
	age = 0.0

func required_hits(fewer: int) -> int:
	if is_empty():
		return 0
	return maxi(1 if fewer > 20 else 2, int(Db.meats[kind()]["golpes"]) + left - 1 - fewer)

## Devuelve true si el golpe cayó a ritmo.
func hit() -> bool:
	var gap := clock - last_hit
	last_hit = clock
	if gap < RHYTHM_MIN:
		return false
	hits += 1
	var on_beat := hits == 1 or gap <= RHYTHM_MAX
	if on_beat:
		good_hits += 1
	return on_beat

func is_chopped(fewer: int) -> bool:
	return not is_empty() and (hits >= required_hits(fewer) or _served)

func is_puree(fewer: int) -> bool:
	return not _served and hits > required_hits(fewer) + PUREE_EXTRA

func quality(fewer: int) -> float:
	if hits == 0:
		return 0.0
	if is_puree(fewer):
		return 0.3
	return float(good_hits) / float(hits)

var _served := false   ## ya se empezó a servir: no hay que volver a picar lo que queda

func take_one() -> void:
	_served = true
	left -= 1
	if left <= 0:
		clear()

func suadero_ratio() -> float:
	if not is_mixed():
		return 1.0
	return float(portions["suadero"]) / float(portions["suadero"] + portions["longaniza"])

func tick(dt: float) -> void:
	clock += dt
	if not is_empty():
		age += dt

## Se puede servir: buen término y todavía caliente.
func is_good() -> bool:
	return not is_empty() and state in GOOD_STATES and not is_cold()

func is_cold() -> bool:
	return age > COLD_AFTER

func clear() -> void:
	portions.clear()
	left = 0
	state = ""
	green = 1.0
	lean = 0.0
	gold = 0.0
	hits = 0
	good_hits = 0
	age = 0.0
	_served = false
