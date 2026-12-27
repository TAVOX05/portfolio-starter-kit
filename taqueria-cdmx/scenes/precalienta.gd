class_name Precalienta
extends RefCounted
## Dibujar algo por primera vez obliga a compilar sus shaders. Si todo el puesto sale en el mismo
## cuadro, la imagen se congela; aquí sale de a un material por cuadro, detrás de la cortina.
## Solo toca la capa con que dibuja el motor: `visible` y `layers` de cada nodo siguen como estaban.

const SETTLE := 3
const SLOW := 1.0 / 28.0        ## si un cuadro tardó más que esto, y el doble de lo normal, dos de respiro para la animación

var _groups: Array = []
var _shown := 0
var at_once := 8 if LoadingScreen.plain else 1      ## las pruebas que dibujan sin GPU no ven la animación: de a ocho
var _line := Fila.new()         ## con todo escondido, los hilos del motor ya van compilando
var _ready := false
var _frames := 0
var _rest := 0
var _usual := 1.0               ## lo que tarda un cuadro cuando no hay nada que compilar

func _init(stand: Node) -> void:
	var by_look := {}
	for g: GeometryInstance3D in stand.find_children("*", "GeometryInstance3D", true, false):
		RenderingServer.instance_set_layer_mask(g.get_instance(), 0)
		var look := _look(g)
		if not by_look.has(look):
			by_look[look] = []
			_groups.append(by_look[look])
		by_look[look].append(g)

## Lo que decide si dos cosas comparten compilación: material, y si es de muchos o con esqueleto.
static func _look(g: GeometryInstance3D) -> Array:
	var out: Array = [g.get_class(), g.material_override]
	if g is MeshInstance3D and g.material_override == null and (g as MeshInstance3D).mesh != null:
		out.append((g as MeshInstance3D).skin != null)
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			out.append((g as MeshInstance3D).get_active_material(i))
	return out

## Devuelve si ya salió todo.
func step(dt: float) -> bool:
	if not _ready:                  # el motor pide otra tanda al ver las luces, un cuadro después
		_frames += 1
		_ready = _frames > SETTLE and _line.is_clear(dt)
		return false
	_usual = minf(_usual, dt)
	_rest = 2 if _rest == 0 and dt > maxf(SLOW, _usual * 2.0) else maxi(_rest - 1, 0)
	for _i in at_once:
		if _rest == 0 and _shown < _groups.size():
			_reveal(_groups[_shown])
			_shown += 1
	return _shown >= _groups.size()

func is_ready() -> bool:
	return _ready

func share() -> float:
	return float(_shown) / maxf(_groups.size(), 1.0)

func _reveal(group: Array) -> void:
	for g: Variant in group:
		if is_instance_valid(g):        # alguien pudo irse mientras tanto
			RenderingServer.instance_set_layer_mask((g as GeometryInstance3D).get_instance(), (g as GeometryInstance3D).layers)
