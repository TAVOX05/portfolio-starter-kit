class_name Trompo
extends RefCounted
## Trompo al pastor: 12 caras que se doran frente a la lumbre mientras gira.
## Rebanar una cara la deja cruda otra vez; hay que leer el color, no el reloj.

const FACES := 12
const SPIN := TAU / 14.0      ## una vuelta cada 14 s
const FLAME_ANGLE := PI       ## la lumbre queda atrás, el cuchillo adelante
const BASE_RATE := 0.13
const HOLD_ABOVE := 0.62       ## ya dorada, la cara se reseca despacio en vez de dorarse
const HOLD_RATE := 0.22
const LOW_FLAME := 0.25       ## lumbre baja entre rachas: guarda el trompo, pero no dora

var angle := 0.0
var faces := PackedFloat32Array()
var portions := 0
var low_flame := false

func _init(p_portions: int) -> void:
	portions = p_portions
	faces.resize(FACES)
	for i in FACES:
		faces[i] = 0.35 + 0.4 * float(i % 4) / 4.0

func front_face() -> int:
	return posmod(roundi(-angle / TAU * FACES), FACES)

func tick(dt: float, heat: float, wet: bool) -> void:
	angle = fposmod(angle + SPIN * dt, TAU)
	if portions <= 0:
		return
	for i in FACES:
		var a := angle + TAU * float(i) / FACES
		var facing := maxf(0.0, cos(a - FLAME_ANGLE))
		var rate := BASE_RATE * facing * heat * (0.25 if wet else 1.0) * (LOW_FLAME if low_flame else 1.0)
		if faces[i] > HOLD_ABOVE:
			rate *= HOLD_RATE
		faces[i] = minf(faces[i] + rate * dt, 1.5)

func front_state() -> String:
	var d := faces[front_face()]
	var w: Array = Db.meats["pastor"]["ventana_dorado"]
	if d < w[0]:
		return "crudo"
	return "dorado" if d <= w[1] else "quemada"

## straightness: 0..1 qué tan vertical fue el tajo. seconds: duración del gesto.
func slice(straightness: float, seconds: float) -> Dictionary:
	if portions <= 0:
		return {"ok": false, "motivo": "Se acabó el trompo."}
	var clean := straightness > 0.86 and seconds > 0.08 and seconds < 0.55
	var state := front_state()
	var f := front_face()
	faces[f] = 0.12
	faces[posmod(f + 1, FACES)] *= 0.7
	faces[posmod(f - 1, FACES)] *= 0.7
	# Un tajo chueco saca un cacho grueso: gasta doble ración.
	var used := 1 if clean else mini(2, portions)
	portions -= used
	return {"ok": true, "state": state, "quality": 1.0 if clean else 0.45, "used": used}
