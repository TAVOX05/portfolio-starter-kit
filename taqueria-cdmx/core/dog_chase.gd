class_name DogChase
extends RefCounted
## Mini juego: un perro viene por la carne y hay que correrlo a jicarazos de agua.
## El agua tarda en caer, así que se apunta a donde VA el perro, no a donde está.
## Regla pura, sin nodos: posiciones en metros sobre la banqueta (x, z).

signal thrown
signal landed(at: Vector2, hit: bool)

enum State { READY, RUN, SNIFF, FLEE, DONE }

const START_Z := -3.95
const GOAL := Vector2(0.0, -2.15)       ## la orilla del puesto: aquí ya se robó algo
const SIDE := 1.45                      ## qué tanto se abre a los lados
const FROM := Vector2(0.25, -1.45)      ## de dónde sale la jícara
const HIT_R := 0.36                     ## qué tan cerca tiene que caer
const COOLDOWN := 0.55
const READY_SEC := 1.3
const OUT_SEC := 1.3                    ## lo que se ve del final antes de volver a la cocina

var pos := Vector2(-SIDE, START_Z)
var heading := Vector2.RIGHT            ## hacia dónde mira
var state := State.READY
var speed := 1.5
var need := 1                           ## jicarazos que aguanta
var hits := 0
var throws := 0
var won := false
var drops: Array[Dictionary] = []       ## agua en el aire: {to, t, dur}
var cooldown := 0.0
var _left := READY_SEC                  ## lo que falta del estado actual
var _to := Vector2.ZERO
var _rng: RandomNumberGenerator

func _init(day: int, tame: bool, rng: RandomNumberGenerator) -> void:
	_rng = rng
	need = (1 if day == 1 else (2 if day < 5 else 3)) - int(tame and day > 1)
	speed = minf(1.35 + 0.12 * day, 2.3)
	pos.x = -SIDE if rng.randf() < 0.5 else SIDE
	heading = Vector2(-signf(pos.x), 0.0)
	_next_leg()

func is_over() -> bool:
	return state == State.DONE and _left <= 0.0

func can_throw() -> bool:
	return cooldown <= 0.0 and state in [State.RUN, State.SNIFF, State.FLEE]

## Qué tan cerca está de la carne, 0 a 1.
func danger() -> float:
	return clampf((pos.y - START_Z) / (GOAL.y - START_Z), 0.0, 1.0)

static func flight(to: Vector2) -> float:
	return 0.30 + 0.10 * FROM.distance_to(to)

## Dónde va a estar el perro cuando caiga el agua, si sigue derecho.
func lead() -> Vector2:
	if state != State.RUN:
		return pos
	return pos.move_toward(_to, speed * flight(pos))

func throw_at(to: Vector2) -> bool:
	if not can_throw():
		return false
	cooldown = COOLDOWN
	throws += 1
	drops.append({"to": to, "t": 0.0, "dur": flight(to)})
	thrown.emit()
	return true

func tick(dt: float) -> void:
	cooldown -= dt
	_left -= dt
	match state:
		State.READY:
			if _left <= 0.0:
				state = State.RUN
		State.RUN:
			_walk(speed * dt)
			if pos.distance_to(_to) < 0.02:
				if _to == GOAL:
					_finish(false)
				elif _rng.randf() < 0.45:      # se para a olfatear: es tu oportunidad
					state = State.SNIFF
					_left = _rng.randf_range(0.45, 0.75)
				else:
					_next_leg()
		State.SNIFF:
			if _left <= 0.0:
				state = State.RUN
				_next_leg()
		State.FLEE:
			_walk(3.0 * dt)
			if _left <= 0.0:
				state = State.RUN
				_next_leg()
		State.DONE:
			_walk(3.6 * dt)
	for d in drops.duplicate():
		d["t"] += dt
		if d["t"] >= d["dur"]:
			drops.erase(d)
			_splash(d["to"])

func _walk(step: float) -> void:
	var go := _to - pos
	if go.length() > 0.01:
		heading = go.normalized()
	pos = pos.move_toward(_to, step)

## Zigzaguea: cada tramo cruza hacia el otro lado y se acerca un poco más.
func _next_leg() -> void:
	if pos.y > GOAL.y - 0.55:
		_to = GOAL
		return
	var side := -1.0 if pos.x > 0.0 else 1.0
	_to = Vector2(side * _rng.randf_range(0.35, SIDE), minf(pos.y + _rng.randf_range(0.26, 0.46), GOAL.y - 0.2))

func _splash(at: Vector2) -> void:
	var hit := state in [State.RUN, State.SNIFF] and at.distance_to(pos) <= HIT_R
	if hit:
		hits += 1
	landed.emit(at, hit)
	if not hit:
		return
	if hits >= need:
		_finish(true)
	else:                                      # se sacude, retrocede y vuelve a intentar
		state = State.FLEE
		_left = 0.55
		_to = Vector2(clampf(pos.x + _rng.randf_range(-0.8, 0.8), -SIDE, SIDE), maxf(pos.y - 1.1, START_Z))

func _finish(ok: bool) -> void:
	won = ok
	state = State.DONE
	_left = OUT_SEC
	drops.clear()
	_to = Vector2(signf(pos.x + 0.01) * 4.5, START_Z - 0.2)

## Ni un jicarazo de más: vale doble.
func is_perfect() -> bool:
	return won and throws == need
