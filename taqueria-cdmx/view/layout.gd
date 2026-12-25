class_name Layout
extends RefCounted
## Dónde está cada cosa sobre la cubierta. La vista y el tacto leen de aquí,
## así lo que se ve y lo que se toca no se pueden desfasar.

const TOP := 0.95
const POT := Vector3(-0.12, TOP, -0.30)
const POT_R := 0.40
const RING_R := 0.275                         ## radio del canal donde nadan las tandas
const TROMPO := Vector3(-1.03, TOP, -0.27)
const STEAMER := Vector3(0.78, TOP, -0.28)
const LID_OPEN := Vector3(1.20, TOP + 0.23, -0.40)
const BLOCK := Vector3(0.70, TOP, 0.17)
const BLOCK_R := 0.25
const PILES := [Vector3(-0.115, 0.118, -0.06), Vector3(0.115, 0.118, -0.06), Vector3(0.0, 0.118, 0.10)]
const COMAL := Vector3(-0.86, TOP, 0.16)
const STACK := Vector3(-1.16, TOP, 0.16)       ## montón de tortillas en su servilleta
const PLATES := [Vector3(-0.46, TOP, 0.17), Vector3(-0.09, TOP, 0.17), Vector3(0.27, TOP, 0.17)]
const TRAYS := {"suadero": Vector3(-0.66, TOP, -0.45), "longaniza": Vector3(-0.66, TOP, -0.17), "tripa": Vector3(0.42, TOP, -0.45)}
const BOWLS := {"cebolla": Vector3(1.05, TOP, 0.08), "cilantro": Vector3(1.05, TOP, 0.26), "pina": Vector3(0.42, TOP, -0.19)}
const EXTRAS := {"limon": Vector3(1.22, TOP, 0.17), "salsa_verde": Vector3(-0.18, 1.074, -0.80), "salsa_roja": Vector3(0.02, 1.074, -0.80), "salsa_arbol": Vector3(0.22, 1.074, -0.80)}
const SEATS := [-0.92, -0.30, 0.42, 1.02, -1.48, 1.62]
const SEAT_Z := -1.17

static func pot_slot(i: int) -> Vector3:
	var a := -PI * 0.5 + TAU * float((i * 2) % 9) / 9.0
	return POT + Vector3(cos(a) * RING_R, 0.057, sin(a) * RING_R)

static func comal_slot(i: int) -> Vector3:
	return COMAL + Vector3(-0.135 + 0.135 * (i % 3), 0.038, -0.068 + 0.136 * (i / 3))

## Hasta 8 tacos por plato, en dos hileras traslapadas.
static func taco_slot(plate: int, i: int) -> Vector3:
	return PLATES[plate] + Vector3(-0.099 + 0.066 * (i % 4), 0.013 + 0.0015 * i, -0.048 + 0.092 * (i / 4))
