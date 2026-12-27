class_name LoadingScreen
extends Control
## La primera pantalla: baja el rótulo, caen las letras y se va prendiendo el quemador, que es la
## barra de avance. Sale dos veces seguidas, en `boot.tscn` mientras se lee el juego y en `main.tscn`
## mientras se compilan los shaders; comparten reloj y avance, así que se ve como una sola.

signal gone

const OUT := 1.0
const BAR := Vector2(760, 74)
const LINES := ["Prendiendo la lumbre…", "Picando cebolla y cilantro…", "Montando el trompo…", "Moliendo la salsa…", "Calentando las tortillas…", "¡Ya quedó, pásele!"]

static var shown := 0.0        ## lo que marca la barra; nunca va para atrás
static var plain := false      ## sin fondo: para las pruebas que dibujan por software

const AHEAD := 0.14            ## hasta cuánto se le adelanta la barra a lo ya hecho
const CREEP := 0.03            ## y a qué paso, por segundo: nunca se queda quieta

var goal := 0.0
var _out := -1.0               ## segundos desde que empezó a irse; negativo si sigue cargando
var _to := Rect2()
var _bg := ColorRect.new()
var _sign := Rotulo.new()
var _tube := Control.new()
var _fire := ColorRect.new()
var _line := Ui.label(LINES[0], 32, Ui.PAPEL)
var _count := Ui.label("0 %", 30, Ui.FOSFO, true)
var _bg_mat := ShaderMaterial.new()
var _fire_mat := ShaderMaterial.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Ui.theme()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_mat.shader = preload("res://shaders/cortina.gdshader")
	_bg_mat.set_shader_parameter("foto", load("res://assets/ui/carga.png"))     # load: se suelta al terminar
	var grain := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7                      # la misma en las dos pantallas: el humo no brinca
	for _i in 64 * 64:
		grain.append(rng.randi() % 256)
	_bg_mat.set_shader_parameter("grano", ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_L8, grain)))
	_bg.material = _bg_mat
	_fire_mat.shader = preload("res://shaders/lumbre.gdshader")
	_fire.material = _fire_mat
	_fire.size = BAR
	_tube.draw.connect(_draw_tube)
	for c: Control in [_bg, _sign, _tube, _fire, _line, _count]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for l: Label in [_line, _count]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		l.add_theme_constant_override("outline_size", 8)
	_bg.visible = not plain
	_sign.beat.connect(_sound)
	goal = shown                      # la segunda pantalla sigue donde iba la primera
	_process(0.0)

## Ya está todo: el rótulo vuela a `to`, su lugar en la pantalla de inicio, y el fondo se abre.
func leave(to: Rect2) -> void:
	_to = to
	_out = 0.0
	goal = 1.0
	Sfx.play("whoosh", -12.0)

func leaving() -> bool:
	return _out >= 0.0

func _process(dt: float) -> void:
	if not visible:
		return
	var real := minf(dt, 0.3)
	dt = minf(dt, 0.05)                 # si el teléfono se traba compilando, la animación espera; la barra no
	Rotulo.clock += dt
	if goal - shown > 0.004:
		shown = minf(goal, shown + real * (0.18 + 2.5 * (goal - shown)))
	elif shown > 0.0:                   # lo que sigue va tardado: avanza despacito, cada vez menos
		var room := clampf((1.0 - goal) * 0.6, 0.005, AHEAD)      # cerca del final se adelanta menos: que no se le acabe la barra
		shown = minf(shown + real * CREEP * clampf(1.0 - (shown - goal) / room, 0.0, 1.0), 0.995)
	var k := 0.0
	if _out >= 0.0:
		_out += dt
		shown = 1.0
		k = clampf(_out / OUT, 0.0, 1.0)
	var lamps := clampf((Rotulo.clock - Rotulo.LAMPS_AT) / 0.6, 0.0, 1.0)
	_bg_mat.set_shader_parameter("reloj", Rotulo.clock)
	_bg_mat.set_shader_parameter("prendido", lamps)
	_bg_mat.set_shader_parameter("fuera", k)
	_bg_mat.set_shader_parameter("formato", size.x / maxf(size.y, 1.0))
	_fire_mat.set_shader_parameter("reloj", Rotulo.clock)
	_fire_mat.set_shader_parameter("avance", shown)
	# El rótulo al centro, tan grande como quepa sin tocar la barra.
	var w := minf(size.x * 0.56, (size.y - 190.0) * 1200.0 / 620.0)
	var home := Rect2((size.x - w) * 0.5, maxf((size.y - 150.0 - Rotulo.height_for(w)) * 0.5, 10.0), w, Rotulo.height_for(w))
	var e := smoothstep(0.0, 1.0, clampf(k / 0.85, 0.0, 1.0))
	_sign.power = 1.0 - e if _out >= 0.0 else 0.0
	_sign.fit(Rect2(home.position.lerp(_to.position, e), home.size.lerp(_to.size, e)) if _out >= 0.0 else home)
	var inn := clampf((Rotulo.clock - 0.5) / 0.5, 0.0, 1.0) * (1.0 - clampf(k / 0.35, 0.0, 1.0))
	var at := Vector2((size.x - BAR.x) * 0.5, size.y - 150.0 + 26.0 * (1.0 - inn))
	_tube.position = at + Vector2(0, BAR.y - 6.0)
	_fire.position = at
	_line.position = at + Vector2(2, BAR.y + 18.0)
	_count.position = at + Vector2(BAR.x - 162.0, BAR.y + 18.0)
	_count.size.x = 160.0
	_line.text = LINES[mini(int(shown * (LINES.size() - 1) + 0.001), LINES.size() - 1)]
	_count.text = "%d %%" % int(round(shown * 100.0))
	for c: Control in [_tube, _fire, _line, _count]:
		c.modulate.a = inn
	if k >= 1.0:
		visible = false
		_bg_mat.set_shader_parameter("foto", null)
		set_process(false)
		gone.emit()

func _draw_tube() -> void:
	var s := Ui.box(Color("2a2725"), 9, 0, 0)
	s.border_width_top = 2
	s.border_color = Color("8a8279")
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 6
	_tube.draw_style_box(s, Rect2(-14, 0, BAR.x + 28, 18))
	for i in 36:
		_tube.draw_circle(Vector2((i + 0.5) * BAR.x / 36.0, 5.0), 3.0, Color("0c0a09"))

func _sound(what: String) -> void:
	match what:
		"letra": Sfx.play("chop", -10.0)
		"liston": Sfx.play("whoosh", -16.0)
		"pina": Sfx.play("catch", -9.0)
		"focos": Sfx.play("sizzle_drop", -13.0)
