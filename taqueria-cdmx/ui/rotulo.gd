class_name Rotulo
extends Control
## El rótulo «Tacos el Paisa»: placa con focos que baja en sus cadenas, letras que caen una por una,
## el trompo que hace de «i» y su piña. Las piezas y sus lugares salen de `tools/make_signs.py`.
## El reloj es uno solo para la pantalla de carga y la de inicio: al pasar de una a otra no brinca nada.

signal beat(what: String)          ## golpes de la entrada, para ponerles sonido

const TEX: Texture2D = preload("res://assets/ui/titulo.png")
const LETTER_AT := 0.70            ## cuándo cae la primera letra
const LETTER_GAP := 0.13
const RIBBON_AT := 1.42
const PINE_AT := 1.62
const LAMPS_AT := 1.95
const READY := 2.6                 ## ya entró todo
const SLICES := 9

static var clock := 0.0
static var data := {}

var power := 0.0                   ## de 0 a 1: todos los focos a tope
var _last := -1.0
var _back := Control.new()
var _glow := Control.new()
var _rear := Control.new()
var _face := Control.new()
var _sparks := Control.new()
var _shine := ShaderMaterial.new()

func _init() -> void:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string("res://data/titulo.json"))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.shader = preload("res://shaders/brillo.gdshader")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_sparks.material = add
	_face.material = _shine
	for layer: Array in [[_back, _draw_back], [_glow, _draw_glow], [_rear, _draw_rear], [_face, _draw_face], [_sparks, _draw_sparks]]:
		var c := layer[0] as Control
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c.draw.connect(layer[1])
		add_child(c)

static func height_for(width: float) -> float:
	return width * float(data["alto"]) / float(data["ancho"])

func fit(r: Rect2) -> void:
	position = r.position
	size = r.size

func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _last >= 0.0:
		for i in 5:
			_cross(LETTER_AT + LETTER_GAP * i + 0.16, "letra")
		_cross(RIBBON_AT, "liston")
		_cross(PINE_AT + 0.24, "pina")
		_cross(LAMPS_AT, "focos")
	_last = clock
	_shine.set_shader_parameter("pasada", fposmod(clock - READY + 0.2, 5.0) / 0.95 if clock > READY - 0.2 else -1.0)
	for c: Control in [_back, _glow, _rear, _face, _sparks]:
		c.queue_redraw()

func _cross(at: float, what: String) -> void:
	if _last < at and clock >= at:
		beat.emit(what)

## Cuelga del borde de arriba: baja, rebota en las cadenas y se queda meciendo.
func _hang() -> Transform2D:
	var s := size.x / float(data["ancho"])
	var top := -global_position.y - 30.0
	var drop := -(size.y - top + 60.0) * exp(-5.2 * clock) * cos(7.5 * clock) if clock > 0.0 else -9999.0
	var jolt := 0.0
	for i in 5:
		var q := clock - (LETTER_AT + LETTER_GAP * i + 0.16)
		if q > 0.0:
			jolt += 5.0 * exp(-13.0 * q) * cos(30.0 * q)
	var a := deg_to_rad(2.6 * exp(-0.9 * clock) * sin(4.4 * clock) + 0.55 * sin(clock * 0.95))
	var pivot := Vector2(size.x * 0.5, top)
	return Transform2D(a, pivot + Vector2(0, drop + jolt * s)) * Transform2D(0.0, -pivot) * Transform2D(0.0, Vector2(s, s), 0.0, Vector2.ZERO)

func _put(ci: Control, piece: String, tint := Color.WHITE) -> void:
	var p: Array = data["piezas"][piece]
	ci.draw_texture_rect_region(TEX, Rect2(p[4], p[5], p[2], p[3]), Rect2(p[0], p[1], p[2], p[3]), tint)

func _draw_back() -> void:
	var h := _hang()
	var link: Array = data["piezas"]["eslabon"]
	var s := size.x / float(data["ancho"])
	var top := (-global_position.y - 30.0) / s
	for x: float in [250.0, 950.0]:
		var y := 132.0
		var n := 0
		while y > top - 400.0:          # los de canto se ven delgados
			var thin := 0.42 if n % 2 else 1.0
			_back.draw_set_transform_matrix(h * Transform2D(0.0, Vector2(thin, 1.0), 0.0, Vector2(x, y)))
			_back.draw_texture_rect_region(TEX, Rect2(-14, -38, 28, 44), Rect2(link[0], link[1], link[2], link[3]))
			y -= 31.0
			n += 1
	_back.draw_set_transform_matrix(h)
	_put(_back, "placa")
	var spots: Array = data["focos"]
	for i in spots.size():
		_back.draw_set_transform_matrix(h * Transform2D(0.0, Vector2(spots[i][0] - 20.0, spots[i][1] - 20.0)))
		_put(_back, "foco0")
		_put(_back, "foco1", Color(1, 1, 1, _lamp(i)))

## Brillo de cada foco: prenden en fila, luego corren de tres en tres. Uno anda fallando, como siempre.
func _lamp(i: int) -> float:
	var q := clock - LAMPS_AT - i * 0.011
	if q < 0.0:
		return 0.0
	var wave := 0.5 + 0.5 * cos(TAU * (float(i) / 3.0 - clock * 1.1))
	var b := lerpf(0.42 + 0.58 * wave * wave, 1.0, maxf(power, exp(-3.0 * q)))
	if i == 37 and sin(clock * 2.3) + sin(clock * 7.1) > 1.1 and power < 0.5:
		b *= 0.15 + 0.5 * absf(sin(clock * 41.0))
	return b

func _draw_glow() -> void:
	var h := _hang()
	var g: Array = data["piezas"]["luz"]
	var spots: Array = data["focos"]
	for i in spots.size():
		var b := _lamp(i)
		if b > 0.02:
			var r := 46.0 + 26.0 * b
			_glow.draw_set_transform_matrix(h * Transform2D(0.0, Vector2(spots[i][0], spots[i][1])))
			_glow.draw_texture_rect_region(TEX, Rect2(-r, -r, 2 * r, 2 * r), Rect2(g[0], g[1], g[2], g[3]), Color(1, 1, 1, 0.75 * b))

## Transformación de la letra `k`: cae de cerca, golpea y se aplasta tantito. Vacía si aún no sale.
func _letter(k: int) -> Transform2D:
	var l: Array = data["letras"][k]
	var u := (clock - LETTER_AT - LETTER_GAP * k) / 0.16
	if u <= 0.0:
		return Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO)
	var sc := Vector2.ONE
	var lift := 0.0
	if u < 1.0:
		sc *= lerpf(2.5, 1.0, u * u)
		lift = -150.0 * (1.0 - u * u)
	else:
		var q := (u - 1.0) * 0.16
		var j := 0.16 * exp(-9.0 * q) * cos(24.0 * q)
		sc = Vector2(1.0 + j, 1.0 - j)
		var w := fposmod(clock - READY - 2.2 - k * 0.09, 5.0)     # de vez en cuando brincan en ola
		if clock > READY + 2.0 and w < 0.5:
			lift = -20.0 * sin(w / 0.5 * PI)
			sc = Vector2(1.0 - 0.04 * sin(w / 0.5 * PI), 1.0 + 0.05 * sin(w / 0.5 * PI))
	return Transform2D(0.0, sc, 0.0, Vector2(float(l[1]), float(l[2]) + lift))

func _pine() -> Transform2D:
	var l: Array = data["letras"][2]
	var u := clock - PINE_AT
	if u <= 0.0:
		return Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO)
	var y := 0.0
	var turn := 0.05 * sin(clock * 2.6)
	if u < 0.24:
		y = -260.0 * (1.0 - pow(u / 0.24, 2.0))
		turn = -1.6 * (1.0 - u / 0.24)
	elif u < 0.60:
		y = -46.0 * sin((u - 0.24) / 0.36 * PI)
		turn = 0.35 * sin((u - 0.24) / 0.36 * PI)
	return Transform2D(turn, Vector2(float(l[1]), float(l[2]) - 192.0 + y + _letter(2).origin.y - float(l[2])))

func _ribbon() -> Transform2D:
	var u := clampf((clock - RIBBON_AT) / 0.42, 0.0, 1.0)
	var back := 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0)      # se pasa y regresa
	var p := Vector2(580, 130)
	return Transform2D(0.012 * sin(clock * 1.4), Vector2(maxf(back, 0.0) if u > 0.0 else 0.0, 1.0 if u > 0.0 else 0.0), 0.0, p) * Transform2D(0.0, -p)

func _draw_rear() -> void:
	var h := _hang()
	for k in 5:
		_rear.draw_set_transform_matrix(h * _letter(k))
		_put(_rear, "%s0" % data["letras"][k][0])
	_rear.draw_set_transform_matrix(h * _pine())
	_put(_rear, "o0")

func _draw_face() -> void:
	var h := _hang()
	for k in 5:
		var id: String = data["letras"][k][0]
		_face.draw_set_transform_matrix(h * _letter(k))
		if id != "i":
			_put(_face, id + "1")
			continue
		# La carne va en rebanadas que se corren de lado: así parece que gira.
		var p: Array = data["piezas"]["i1"]
		var step := float(p[3]) / SLICES
		for i in SLICES:
			var dx := 3.2 * sin(clock * 3.4 + i * 1.9)
			_face.draw_texture_rect_region(TEX, Rect2(p[4] + dx, p[5] + step * i, p[2], step), Rect2(p[0], p[1] + step * i, p[2], step))
	_face.draw_set_transform_matrix(h * _pine())
	_put(_face, "o1")
	_face.draw_set_transform_matrix(h * _ribbon())
	_put(_face, "liston")

## Chispas donde pega cada letra. Todo sale del reloj: no hay partículas que simular.
func _draw_sparks() -> void:
	if clock > READY + 1.0:
		return
	var h := _hang()
	var g: Array = data["piezas"]["luz"]
	for k in 5:
		var q := clock - (LETTER_AT + LETTER_GAP * k + 0.16)
		if q < 0.0 or q > 0.75:
			continue
		var at := Vector2(float(data["letras"][k][1]) + (0.0 if k == 2 else 90.0), float(data["letras"][k][2]))
		for i in 16:
			var a := -PI * fposmod(0.618 * i + 0.13 * k, 1.0)
			var v := Vector2.from_angle(a) * (320.0 + 420.0 * fposmod(0.377 * i + 0.2 * k, 1.0))
			var r := 15.0 * (1.0 - q / 0.75)
			_sparks.draw_set_transform_matrix(h * Transform2D(0.0, at + v * q + Vector2(0, 900.0 * q * q)))
			_sparks.draw_texture_rect_region(TEX, Rect2(-r, -r, 2 * r, 2 * r), Rect2(g[0], g[1], g[2], g[3]))
