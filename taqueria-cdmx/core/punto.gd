class_name Punto
extends RefCounted
## El semáforo de la carne y de la tortilla: amarillo, medio crudo; verde, en su punto; rojo, ya se
## está pasando. Con los tres se puede servir, pero solo el verde deja buena propina y buena fama.

enum { CRUDO, AMARILLO, VERDE, ROJO, PASADO, PERFECTO }      ## PERFECTO solo es para el letrero: vale como verde y algo más

const GREEN := Vector2(0.22, 0.76)      ## qué tramo de la ventana servible es verde

## Tramo verde dentro de una ventana servible [inicio, fin).
static func green(w: Vector2) -> Vector2:
	return Vector2(lerpf(w.x, w.y, GREEN.x), lerpf(w.x, w.y, GREEN.y))

## La franja del punto perfecto, a la mitad de lo verde. `size`: qué parte de lo verde ocupa; 0 = todavía no hay.
static func perfect(w: Vector2, size: float) -> Vector2:
	var g := green(w)
	return Vector2(lerpf(g.x, g.y, 0.5 - size * 0.5), lerpf(g.x, g.y, 0.5 + size * 0.5))

static func is_perfect(t: float, w: Vector2, size: float) -> bool:
	var p := perfect(w, size)
	return size > 0.0 and t >= p.x and t < p.y

static func of(t: float, w: Vector2) -> int:
	if t < w.x:
		return CRUDO
	if t >= w.y:
		return PASADO
	var g := green(w)
	return AMARILLO if t < g.x else (VERDE if t < g.y else ROJO)

## Lo que vale para la propina y la fama.
static func worth(level: int) -> float:
	return 1.0 if level == VERDE else 0.0

## De qué lado falló: -1 le faltó, +1 se pasó.
static func lean(level: int) -> float:
	return -1.0 if level <= AMARILLO else (1.0 if level >= ROJO else 0.0)

## Donde se detiene lo que alguien está cuidando: en lo perfecto, o al final del verde si no hay franja.
static func hold(w: Vector2, size := 0.0) -> float:
	return perfect(w, 0.0).x if size > 0.0 else green(w).y - 0.3
