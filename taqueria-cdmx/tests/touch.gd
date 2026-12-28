extends SceneTree
## Juega el día 1 completo con toques sintéticos que entran por Input, igual que
## los del digitalizador: cocina, entrega, estrellas, mejoras y a abrir el día 2.
##   godot --headless --fixed-fps 60 --path . -s tests/touch.gd
var main: Node
var _q: Array = []            ## [segundos de espera, "down"|"move"|"up", posición]
var _wait := 0.0
var _t := 0.0
var _stage := "cortina"
var _log := {}
var _money := 0.0
var _served := 0
var _day1: Shift

func _initialize() -> void:
	# Mismo turno en cada corrida; TURNO=n prueba otra clientela.
	seed(int(OS.get_environment("TURNO")) if OS.has_environment("TURNO") else 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://partida.json"))
	speak("es")
	# Sin pantalla la ventana es de 64x64: se estira para que el lienzo siga siendo 1600x720.
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)

## Como quien ya escogió idioma: la computadora de las pruebas puede estar en cualquiera.
static func speak(id: String) -> void:
	(Engine.get_main_loop() as SceneTree).root.get_node("Ajustes").idioma = id
	Idioma.use(id)

var _finger := Vector2.ZERO

func _send(kind: String, pos: Vector2) -> void:
	pos = root.get_final_transform() * pos
	if kind == "move":
		var d := InputEventScreenDrag.new()
		d.position = pos
		d.relative = pos - _finger
		Input.parse_input_event(d)
	else:
		var e := InputEventScreenTouch.new()
		e.position = pos
		e.pressed = kind == "down"
		Input.parse_input_event(e)
	_finger = pos

## TEMBLOR=mm: el dedo cae hasta a esa distancia de donde apuntó y resbala otro tanto, como en la vida real.
var _shake := float(OS.get_environment("TEMBLOR")) * 1600.0 / 148.0 if OS.has_environment("TEMBLOR") else 0.0
var _dice := RandomNumberGenerator.new()

func tap(pos: Vector2, hold := 0.06) -> void:
	if _shake > 0.0:
		pos += Vector2.from_angle(_dice.randf() * TAU) * _shake * sqrt(_dice.randf())
		var slip := Vector2.from_angle(_dice.randf() * TAU) * _shake * _dice.randf()
		_q.append_array([[0.05, "down", pos], [0.03, "move", pos + slip * 0.5], [hold, "up", pos + slip]])
		return
	_q.append_array([[0.05, "down", pos], [hold, "up", pos]])

func drag(points: Array, grip := 0.05) -> void:
	_q.append([0.05, "down", points[0]])
	for i in range(1, points.size()):
		for s in 5:
			_q.append([grip if i == 1 and s == 0 else 0.02, "move", (points[i - 1] as Vector2).lerp(points[i], (s + 1) / 5.0)])
	_q.append([0.04, "up", points[-1]])

var _sign_text := ""
var _sign_px := 0

## El recuadro del compadre: una frase, un solo tamaño de letra, y sin taparse con nada. "" si todo bien.
func sign_trouble() -> String:
	var l: Label = main.hud._coach
	if not main.hud.visible or not l.visible or l.text == "":
		return ""
	var px := l.get_theme_font_size("font_size")
	if l.text == _sign_text and px != _sign_px:
		return "la letra del recuadro brinca de %d a %d: «%s»" % [_sign_px, px, l.text]
	_sign_text = l.text
	_sign_px = px
	if absf(l.size.x - 32.0 - Ui.text_font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) > 6.0:
		return "el recuadro no mide lo que su frase: «%s»" % l.text
	var r := l.get_global_rect()
	if r.end.x > main.hud.size.x - 60.0:
		return "el recuadro se sale: «%s»" % l.text
	for n: Control in [main.hud.score, main.hud._trash, main.hud._list, main.hud.get_node("Pausa")]:
		if n.visible and n.get_global_rect().intersects(r):
			return "el recuadro se encima con %s: «%s»" % [n.name, l.text]
	return ""

func press(text: String) -> bool:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(text):
			tap(b.get_global_rect().get_center())
			_log["boton"] = int(_log.get("boton", 0)) + 1
			return true
	return false

func _process(dt: float) -> bool:
	_t += dt
	if OS.get_cmdline_user_args().has("traza") and int(_t) != int(_t - dt) and main.shift != null:
		var s: Shift = main.shift
		print("%d %s q=%d cl=%s plato=%s comal=%d fr=%d montones=%s combo=%d" % [int(_t), _stage, _q.size(), s.customers.map(func(c: Customer) -> String: return "%d:%d/%d" % [c.phase, c.order.pending.size(), int(c.patience)]), s.kitchen.plates[0].tacos.map(func(t: Taco) -> String: return t.meat.left(3) + str(t.toppings.size())), s.kitchen.comal.size(), s.kitchen.pieces.size(), s.kitchen.piles.map(func(p: ChopPile) -> String: return p.kind().left(3) + str(p.left)), s.combo()])
	if _t > 400.0 or _t > 40.0 and main.shift == null:
		return _end("se acabó el tiempo en %s" % _stage)
	if not _q.is_empty():
		_wait += dt
		if _wait >= float(_q[0][0]):
			_wait = 0.0
			var g: Array = _q.pop_front()
			_send(g[1], g[2])
		return false
	_wait += dt
	if _wait < 0.12:
		return false
	_wait = 0.0
	match _stage:
		"cortina":
			if main.running:
				var far := _too_far()
				if far != "":
					return _end("muy a la orilla: " + far)
				_stage = "turno"
				main.shift.level = main.shift.level.duplicate()
				main.shift.level["estrellas"] = [40, 240, 380]      # este robot es torpe y aquí se prueba el toque, no la suerte
			else:                # con el tutorial ya visto, un toque basta para estar vendiendo
				main.career.learn("tutorial")
				seed(int(OS.get_environment("TURNO")) if OS.has_environment("TURNO") else 2)
				press("¡Pásele!")
		"turno":
			if main.running:
				_cook()
			elif main.result.visible:
				_day1 = main.shift
				_served = _day1.served
				_stage = "corte"
		"corte":
			main.career.money = maxf(main.career.money, 100.0)      # aquí se prueba el toque, no la suerte: que alcance
			if not main.result._books.visible:
				press("Ver cuentas")
			elif main.career.day == 2 and press("Mejorar el puesto"):
				_stage = "mejoras"
				_money = main.career.money
		"mejoras":
			if main.shop.visible and main.career.upgrades.is_empty():
				press("$100")
			elif main.shop.visible:
				if main.career.money != _money - 100.0:
					return _end("la mejora no costó lo que dice")
				if press("Abrir día 2"):
					_stage = "dia2"
		"dia2":
			if main.running and int(main.shift.level["dia"]) == 2:
				return _end("" if _served >= 6 else "números raros")
	return false

## Nada que se toque puede quedar en el 6 % de las orillas.
func _too_far() -> String:
	var v: PuestoView = main.view
	var spots := {"montón de tortillas": Layout.STACK, "comal": Layout.comal_slot(0), "trompo": Layout.TROMPO + Vector3(0, 0.6, 0), "tapa": Layout.LID_OPEN, "vaporera": Layout.STEAMER}
	for group: Dictionary in [Layout.TRAYS, Layout.BOWLS, Layout.EXTRAS, Layout.DRINKS]:
		spots.merge(group)
	for i in 3:
		spots["plato %d" % i] = Layout.PLATES[i]
		spots["montón %d" % i] = Layout.BLOCK + Layout.PILES[i]
	for id: String in spots:
		var x := v.screen(spots[id]).x / v.get_viewport().get_visible_rect().size.x
		if x < 0.06 or x > 0.94:
			return "%s (%.2f)" % [id, x]
	return ""

func _end(err: String) -> bool:
	var s: Shift = _day1 if _day1 != null else main.shift
	if s == null:
		printerr("FALLA: nunca abrió el turno; ", err)
		quit(1)
		return true
	print("tacto: servidos=%d perfectos=%d perdidos=%d combo=%d ventas=%d dinero=%d dia=%d botones=%d" % [_served, s.perfects, s.lost, s.best_combo, s.earned, main.career.money, main.career.day, _log.get("boton", 0)])
	if err != "":
		printerr("FALLA: ", err)
	quit(1 if err != "" else 0)
	return true

func _cook() -> void:
	var s: Shift = main.shift
	var v: PuestoView = main.view
	var k := s.kitchen
	if s.busy > 0.0:
		return
	if s.event != "":
		_event(s)
		return
	var c: Customer = null
	for w in s.customers:
		if w.phase == Customer.Phase.WAITING and (c == null or w.patience < c.patience):
			c = w
	if c == null:
		return
	# Sacar lo que ya está.
	for p in k.pieces:
		if p.is_ready():
			var to := -1
			for i in k.piles.size():
				if to < 0 and k.piles[i].is_empty():
					to = i
			if to < 0:
				to = 2
				drag([v.screen(Layout.BLOCK + Layout.PILES[2]), main.touch.trash_rect.get_center()])
				return
			drag([v.screen(Layout.pot_slot(p.slot)), v.screen(Layout.BLOCK + Layout.PILES[to])], 0.02)   # rápido, como lo hace la gente
			return
	var pl := k.plates[0]
	k.active_plate = 0
	var need: Array = c.order.pending.duplicate()
	for t in pl.tacos:
		if t.is_filled():
			for u: Order.Item in need:
				if u.meat == t.meat:
					need.erase(u)
					break
	need = need.slice(0, Plate.CAPACITY)
	if need.is_empty() and not pl.tacos.is_empty():
		for x: String in ["cebolla", "cilantro"]:
			var path: Array = [v.screen(Layout.BOWLS[x] + Vector3(0, 0.05, 0))]
			var spare := c.order.pending.duplicate()
			for i in pl.tacos.size():
				for u: Order.Item in spare:
					if u.meat == pl.tacos[i].meat:
						if x in u.toppings and x not in pl.tacos[i].toppings:
							# Entra por abajo del plato para no rozar los demás.
							var at := Layout.taco_slot(0, i)
							path.append(v.screen(at + Vector3(0, 0.05, 0.0)))
						spare.erase(u)
						break
			if path.size() > 1:
				drag(path)
				return
		for x in c.order.extras:
			if x not in pl.extras:
				drag([v.screen(Layout.extra_at(x)), v.screen(Layout.PLATES[0] + Vector3(0, 0.05, 0))])
				return
		drag([v.screen(Layout.PLATES[0] + Vector3(0, 0.05, 0)), v.customer_screen(c)])
		return
	for i in k.piles.size():
		if k.piles[i].is_empty():
			continue
		var at := v.screen(Layout.BLOCK + Layout.PILES[i])
		if not k.piles[i].is_chopped(k.chop_bonus()):
			for _j in k.piles[i].required_hits(k.chop_bonus()):
				_q.append_array([[0.16, "down", at], [0.06, "up", at]])
			return
		if need.any(func(u: Order.Item) -> bool: return u.meat == k.piles[i].kind()):
			for j in pl.tacos.size():
				if not pl.tacos[j].is_filled():
					drag([at, v.screen(Layout.taco_slot(0, j) + Vector3(0, 0.05, 0))])
					return
	# Carne que falta.
	for u: Order.Item in need:
		if u.meat in Kitchen.FRY and not k.pieces.any(func(p: MeatPiece) -> bool: return p.meat == u.meat) and not k._in_piles(u.meat):
			for _j in mini(3, need.filter(func(x: Order.Item) -> bool: return x.meat == u.meat).size()):
				tap(v.screen(Layout.TRAYS[u.meat] + Vector3(0, 0.05, 0)))
			return
	# Tortillas en el orden del pedido.
	var bare := pl.tacos.filter(func(t: Taco) -> bool: return not t.is_filled()).size()
	for i in k.comal.size():
		if k.tortilla_punto(k.comal[i]) >= Punto.VERDE and bare < need.size():
			tap(v.screen(Layout.comal_slot(i)))
			return
	if bare + k.comal.size() < need.size():
		tap(v.screen(Layout.STACK + Vector3(0, 0.05, 0)))

func _event(s: Shift) -> void:
	var r: Rect2 = main.hud._event.button()
	match Db.events[s.event]["gesto"]:
		"swipe":
			drag([r.position + Vector2(40, 40), r.position + Vector2(340, 60)])
		"steps":
			tap(r.get_center())
		"tap":
			tap(r.get_center(), 0.03)
