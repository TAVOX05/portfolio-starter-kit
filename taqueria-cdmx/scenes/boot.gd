extends Node
## Arranque: pone la pantalla de carga de inmediato y surte el puesto en otros hilos. Luego lo arma por
## partes, una por cuadro, y `main.tscn` sigue con la misma pantalla mientras compila los shaders.

const GAME := "res://scenes/main.tscn"
const READ := 0.45             ## qué parte de la barra es leer
const MIX := 0.12              ## y cuánto preparar los materiales; el resto, armar y compilar
## Despiertan antes que los demás; en el orden que tienen en la escena, para que cada una regrese a su
## capa. El puesto no: moverlo ya armado repite la compilación.
const PARTS := ["Capa/Hud", "Capa/Inicio"]

var _screen := LoadingScreen.new()
var _errand := Surtido.new()
var _asked := false
var _dressed := false
var _game: Node
var _line := Fila.new()
var _parts: Array[Dictionary] = []

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_screen)
	await get_tree().process_frame
	await get_tree().process_frame       # primero que se vea, luego a cargar
	_errand.add([GAME, "res://assets/music/%s.ogg" % Sfx.song()])
	_errand.add(Surtido.basics())
	_asked = true

func _process(dt: float) -> void:
	if not _asked:
		return
	if _game != null:
		if _line.is_clear(dt):
			_assemble()
		return
	_errand.tick()
	if not _dressed and Surtido.has(GAME):       # ya con los scripts: qué trae puesto el taquero
		_dressed = true
		_errand.add((load("res://scenes/main.gd") as GDScript).call("wardrobe"))
	# Nunca se adelanta a la entrada del rótulo: así la barra no llega y se queda esperando.
	var mixed := 0.0
	if _dressed and _errand.is_done():
		mixed = (load("res://view/material_lib.gd") as GDScript).call("mix")
	_screen.goal = minf(READ * _errand.share() + MIX * mixed, (READ + MIX) * Rotulo.clock / Rotulo.READY)
	if mixed >= 1.0 and Rotulo.clock >= Rotulo.READY and _line.is_clear(dt):
		(load("res://scenes/main.gd") as GDScript).call("prepare", get_window())
		_game = (Surtido.take(GAME) as PackedScene).instantiate()
		for path: String in PARTS:
			var part := _game.get_node(path)
			_parts.append({"node": part, "home": part.get_parent(), "at": part.get_index()})

## Cada parte despierta sola, cuando ya se compiló lo de la anterior, y luego se acomoda en su lugar.
func _assemble() -> void:
	for p: Dictionary in _parts:
		var n: Node = p["node"]
		if n.is_inside_tree():
			continue
		n.owner = null
		n.set("visible", false)
		(p["home"] as Node).remove_child(n)
		add_child(n)
		_screen.goal += 0.015
		return
	set_process(false)
	for p: Dictionary in _parts:
		remove_child(p["node"])
	for p: Dictionary in _parts:
		(p["home"] as Node).add_child(p["node"])
	for p: Dictionary in _parts:
		(p["home"] as Node).move_child(p["node"], p["at"])
	get_tree().root.add_child(_game)
	get_tree().current_scene = _game
	queue_free()
