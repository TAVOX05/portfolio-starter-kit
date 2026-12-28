class_name Ahorro
extends Node
## Cuida la pila sin que se note: nada de lo que se ve al jugar cambia. Tres cosas:
##   la tienda tapa todo el puesto, así que ahí el puesto ni se dibuja ni se mueve;
##   en la tienda la pantalla solo se vuelve a dibujar cuando algo cambia, y en la pausa cuando la tocas;
##   la pantalla se queda prendida mientras atiendes; en los menús, o si dejaste el teléfono, se apaga como siempre.

const BEAT := 0.5              ## de todos modos se dibuja dos veces por segundo: si el sistema tiró la imagen, regresa
const LIVE := 1.0              ## después de tocar, o de volver a la app, se dibuja todo este rato
const AWAY := 90.0             ## sin tocar nada tanto rato: ya no hay nadie jugando

var main: Node
var saving := false            ## solo se dibuja lo que cambia
var awake := true              ## la pantalla no se apaga sola
var _shop := false
var _flat := false             ## cómo estaba el 3D antes de abrir la tienda
var _beat := 0.0
var _idle := 0.0
var _live := 0.0
var _was_paused := false

func _init(p_main: Node) -> void:
	main = p_main
	process_mode = Node.PROCESS_MODE_ALWAYS
	p_main.shop.visibility_changed.connect(_on_shop)

func _exit_tree() -> void:
	OS.low_processor_usage_mode = false
	RenderingServer.render_loop_enabled = true

## En el mismo cuadro en que se abre o se cierra: si no, el puesto regresaría un cuadro tarde.
func _on_shop() -> void:
	var on: bool = main.shop.visible
	if on == _shop:
		return
	_shop = on
	var vp := main.get_viewport()
	if on:
		_flat = vp.disable_3d
	vp.disable_3d = on or _flat
	main.view.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	main.pace.rest(on)
	_process(0.0)

func _input(_e: InputEvent) -> void:
	_idle = 0.0
	_live = LIVE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_live = LIVE

func _process(dt: float) -> void:
	var paused := get_tree().paused
	if paused != _was_paused:
		_was_paused = paused
		_live = LIVE
	_idle += dt
	_live -= dt
	_beat -= dt
	var still := _shop or paused
	if still != saving:
		saving = still
		OS.low_processor_usage_mode = still
	var beat := _beat <= 0.0
	if beat:
		_beat = BEAT
		if _shop:
			get_viewport().canvas_transform = get_viewport().canvas_transform      # no cambia nada, pero pide dibujar
	# El vapor y la manteca se mueven solos aunque haya pausa, así que ahí hay que detener el dibujo a mano.
	RenderingServer.render_loop_enabled = not paused or _live > 0.0 or beat
	var on: bool = main.running and not paused and _idle < AWAY
	if on != awake:
		awake = on
		DisplayServer.screen_set_keep_on(on)
