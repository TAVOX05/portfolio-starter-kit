class_name Layout
extends RefCounted
## Dónde está cada cosa sobre la cubierta. La vista y el tacto leen de aquí,
## así lo que se ve y lo que se toca no se pueden desfasar.

const TOP := 0.95
const POT := Vector3(-0.12, TOP, -0.30)
const POT_R := 0.40
const RING_R := 0.275                         ## radio del canal donde nadan las tandas
const TROMPO := Vector3(-0.92, TOP, -0.27)
const STEAMER := Vector3(0.76, TOP, -0.28)
const STEAM_TOP := 0.10                        ## alto al que queda la carne en la charola
const LID_OPEN := Vector3(0.76, TOP + 0.13, -0.42)   ## el plástico ya recogido, en la orilla de atrás
const BLOCK := Vector3(0.69, TOP, 0.19)
const BLOCK_R := 0.25
const PILES := [Vector3(-0.115, 0.118, -0.06), Vector3(0.115, 0.118, -0.06), Vector3(0.0, 0.118, 0.10)]
const COMAL := Vector3(-0.82, TOP, 0.19)
const COMAL_SCALE := 0.9
const STACK := Vector3(-0.84, TOP, -0.045)     ## montón de tortillas, atrás del comal
const PLATES := [Vector3(-0.44, TOP, 0.19), Vector3(-0.09, TOP, 0.19), Vector3(0.26, TOP, 0.19)]
const TRAYS := {"suadero": Vector3(-0.63, TOP, -0.45), "longaniza": Vector3(-0.63, TOP, -0.17), "tripa": Vector3(0.42, TOP, -0.465)}
## La verdura va pegada a los platos: es lo que más se usa.
const BOWLS := {"cebolla": Vector3(0.345, TOP, -0.02), "cilantro": Vector3(0.505, TOP, -0.085), "pina": Vector3(0.42, TOP, -0.24)}
const EXTRAS := {"limon": Vector3(0.42, 1.074, -0.80), "salsa_verde": Vector3(-0.18, 1.074, -0.80), "salsa_roja": Vector3(0.02, 1.074, -0.80), "salsa_arbol": Vector3(0.22, 1.074, -0.80)}
## Botellas en la barra, de pie junto a los limones.
const DRINKS := {"refresco_cola": Vector3(0.60, 1.074, -0.80), "refresco_toronja": Vector3(0.735, 1.074, -0.80), "refresco_manzana": Vector3(0.87, 1.074, -0.80)}
const SEATS := [-0.92, -0.30, 0.42, 1.02, -1.48, 1.62]
const SEAT_Z := -1.17

static func pot_slot(i: int) -> Vector3:
	var a := -PI * 0.5 + TAU * float((i * 2) % 9) / 9.0
	return POT + Vector3(cos(a) * RING_R, 0.057, sin(a) * RING_R)

static func comal_slot(i: int) -> Vector3:
	return COMAL + Vector3(-0.125 + 0.125 * (i % 3), 0.038, -0.068 + 0.136 * (i / 3))

## Hasta 8 tacos por plato, en dos hileras traslapadas.
static func taco_slot(plate: int, i: int) -> Vector3:
	return PLATES[plate] + Vector3(-0.099 + 0.066 * (i % 4), 0.013 + 0.0015 * i, -0.048 + 0.092 * (i / 4))

## Punto donde se toca una salsa, los limones o un refresco.
static func extra_at(x: String) -> Vector3:
	return DRINKS[x] + Vector3(0, 0.10, 0) if x in DRINKS else EXTRAS[x] + Vector3(0, 0.05, 0)
