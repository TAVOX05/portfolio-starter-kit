class_name PuntoRings
extends Control
## Los aros de punto de todo lo que está en la lumbre: carne y tortillas. Amarillo, medio crudo;
## verde, en su punto (y desde la tercera etapa, una franja clara: perfecto); rojo, se está pasando. Si llega al final ya se echó a perder.

const MEAT_R := 62.0
const TORTILLA_R := 37.0
const RIM := 0.74                ## R de punto.gdshader

var view: PuestoView
var shift: Shift

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true        # los números y el dedo del compadre van encima
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/punto.gdshader")
	for i in 3:
		m.set_shader_parameter(["amarillo", "verde", "rojo"][i], Ui.PUNTO[i + 1])
	material = m

var _busy := true
var _size := 0.0                 ## la franja del punto perfecto de esta etapa

func _process(_dt: float) -> void:
	var was := _busy
	_busy = shift != null and not (shift.kitchen.comal.is_empty() and shift.kitchen.pieces.is_empty())
	if _busy or was:
		queue_redraw()

func _draw() -> void:
	if shift == null or view == null:
		return
	var k := shift.kitchen
	if _size != k.perfect:
		_size = k.perfect
		(material as ShaderMaterial).set_shader_parameter("perfecto", _size)
	var goal := TacoQueue.tripa_goal(shift) if k.pieces.any(func(p: MeatPiece) -> bool: return p.meat == "tripa") else ""
	for i in k.comal.size():
		_ring(view.screen(Layout.comal_slot(i)), TORTILLA_R, k.tortilla_window(), k.comal[i].t)
	for p in k.pieces:
		_ring(view.screen(view.held_pos if p == view.held else Layout.pot_slot(p.slot) + Vector3(0, 0.03, 0)), MEAT_R, p.window(goal), INF if p.is_ruined() else p.cook)

func _ring(c: Vector2, r: float, w: Vector2, t: float) -> void:
	var half := Vector2.ONE * r / RIM
	var g := Punto.green(w)
	draw_rect(Rect2(c - half, half * 2.0), Color(w.x / w.y, g.x / w.y, g.y / w.y, clampf(t / w.y, 0.004, 1.0)))
