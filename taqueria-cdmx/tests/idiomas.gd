extends "res://tests/touch.gd"
## Los cinco idiomas: que no falte ni una frase, que cada letra tenga con qué dibujarse, y que al empezar
## de cero —recién instalado o por Opciones— se escoja idioma con toques, se quede y cambie todo.
##   godot --headless --fixed-fps 60 --path . -s tests/idiomas.gd
const TEXTS := {"etapas": ["nombre", "reto"], "archetypes": ["saludo"], "atuendos": ["nombre", "desc"], "calendario": ["titulo"], "events": ["titulo", "texto", "exito", "falla"], "insumos": ["nombre"], "levels": ["titulo"], "meats": ["nombre"], "upgrades": ["nombre", "desc"]}
## Lo que no lee el jugador: identificadores, formatos sueltos, y la forma de pedir en español.
const NOT_TEXT := ["ORD_%s_%02d", "PRACTICA_%d", "JSON inválido: %s", "x%d %s", "Label", "Button", "PanelContainer", "GeometryInstance3D", "Idiomas", "Anillo"]
const ONLY_SPANISH := ["res://core/habla.gd", "res://core/idioma.gd"]

var _step := 0
var _checks := 0
var _bad_ones := PackedStringArray()

func _initialize() -> void:
	super()
	_ok(_table_is_whole(), "tabla")
	main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://partida.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://ajustes.cfg"))
	speak("")                            # recién instalado
	Idioma.use("en")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)

func _ok(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_bad_ones.append(what)

func _table_is_whole() -> bool:
	var table: Dictionary = Db._load("idiomas")
	var langs: Array = table["_"]
	_ok(langs.size() + 1 == Idioma.ALL.size() and langs.all(func(x: String) -> bool: return x in Idioma.ALL), "columnas: %s" % str(langs))
	var need := {}
	for file: String in TEXTS:
		_gather(Db._load(file), TEXTS[file], need, file)
	for dir: String in ["core", "ui", "scenes", "view", "autoload"]:
		for f in DirAccess.get_files_at("res://" + dir):
			var path := "res://%s/%s" % [dir, f]
			if f.ends_with(".gd") and path not in ONLY_SPANISH and (dir != "view" or f == "touch_input.gd"):
				_read_code(path, need)
	_ok(need.size() > 450, "solo encontró %d frases: ¿sí está leyendo el código?" % need.size())
	for text: String in need:
		_ok(table.has(text), "sin traducir (%s): «%s»" % [need[text], text])
	var holes := RegEx.create_from_string("%(\\.\\d+f|[sd%])")
	var fonts := [Ui.title_font, Ui.text_font, load("res://assets/fonts/PermanentMarker-Regular.woff2")]
	for text: String in table:
		if text == "_":
			continue
		var want := holes.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())
		for i in langs.size():
			var said: String = table[text][i]
			_ok(said.strip_edges() != "", "%s vacío: «%s»" % [langs[i], text])
			_ok(holes.search_all(said).map(func(m: RegExMatch) -> String: return m.get_string()) == want, "%s cambia los datos de «%s»: «%s»" % [langs[i], text, said])
			_ok(said.count("\n") == text.count("\n"), "%s cambia los renglones de «%s»" % [langs[i], text])
			_drawable(said, langs[i], fonts)
	for f: FontFile in fonts:            # si la pareja es más alta crecen todos los renglones y la tienda ya no cabe
		var alone := f.duplicate() as FontFile
		alone.fallbacks = [] as Array[Font]
		for px: int in [22, 30, 60]:
			_ok(absf(f.get_height(px) - alone.get_height(px)) < 1.1, "la pareja de %s le cambia el alto al renglón: %.1f y era %.1f" % [f.resource_path.get_file(), f.get_height(px), alone.get_height(px)])
	var talk: Dictionary = Db._load("habla")
	for id: String in langs:
		_drawable(JSON.stringify(talk[id], "", false), id, fonts)
		_ok(talk[id].keys() == talk["en"].keys(), "a la forma de pedir en %s le falta algo" % id)
		_speech(id)
	Idioma.use("es")
	return true

## Todos los pedidos posibles se dicen, sin huecos y sin que cambie qué se pidió.
func _speech(id: String) -> void:
	Idioma.use("es")
	var dice := [RandomNumberGenerator.new(), RandomNumberGenerator.new()]
	for d: RandomNumberGenerator in dice:
		d.seed = 5
	var here := OrderGenerator.new(dice[0])
	var there := OrderGenerator.new(dice[1])
	var kinds := Db.archetypes.keys()
	for i in 120:
		var level := Db.level(1 + i % 14).duplicate()
		level["carnes"] = Db.meats.keys()
		level["refrescos"] = true
		Idioma.use("es")
		var a := here.make(level, Db.archetypes[kinds[i % kinds.size()]])
		Idioma.use(id)
		var b := there.make(level, Db.archetypes[kinds[i % kinds.size()]])
		_ok(a.items.size() == b.items.size() and a.extras == b.extras and a.items[0].same_as(b.items[0]), "el idioma cambia el pedido")
		_ok("%" not in b.dialogue and "{" not in b.dialogue and b.dialogue != a.dialogue, "%s pide raro: «%s»" % [id, b.dialogue])

func _drawable(text: String, id: String, fonts: Array) -> void:
	for style in ["titulo", "texto", "plumon"]:
		var base: Font = fonts[["titulo", "texto", "plumon"].find(style)]
		var pair: Font = load("res://assets/fonts/%s_%s.woff2" % [id, style]) if id in ["ja", "zh"] else null
		for c in text:
			var u := c.unicode_at(0)
			if u > 32 and not _has(base, u) and (pair == null or not _has(pair, u)):
				_ok(false, "«%s» no se puede escribir en %s con la letra de %s: %s" % [c, id, style, text.left(40)])

static var _known := {}

static func _has(f: Font, u: int) -> bool:
	if not _known.has(f):
		var set_of := {}
		for c in f.get_supported_chars():
			set_of[c.unicode_at(0)] = true
		_known[f] = set_of
	return _known[f].has(u)

func _gather(o: Variant, fields: Array, need: Dictionary, from: String) -> void:
	if o is Dictionary:
		for k: String in o:
			if k in fields:
				for x: String in (o[k] if o[k] is Array else [o[k]]):
					if x != "":
						need[x] = from
			else:
				_gather(o[k], fields, need, from)
	elif o is Array:
		for x: Variant in o:
			_gather(x, fields, need, from)

## Cada literal que parece frase: trae espacio, acento o empieza con mayúscula.
func _read_code(path: String, need: Dictionary) -> void:
	var quoted := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"|(#.*)")
	var phrase := RegEx.create_from_string("[ ¡¿ÁÉÍÓÚÑáéíóúñ]|^[A-Z]")
	var letters := RegEx.create_from_string("[A-Za-zÁ-ú]")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		for m in quoted.search_all(line):
			var s := m.get_string(1)
			if m.get_string(2) != "":
				break
			if s in NOT_TEXT or s.begins_with("res://") or s.begins_with("user://") or "/" in s and " " not in s or s.is_valid_html_color() or letters.search(s.replace("%s", "").replace("%d", "")) == null or phrase.search(s) == null:
				continue
			need[s.c_unescape()] = path.get_file()

func _process(dt: float) -> bool:
	_t += dt
	if _t > 90.0:
		return _done("se atoró en el paso %d" % _step)
	if not _q.is_empty():
		_wait += dt
		if _wait >= float(_q[0][0]):
			_wait = 0.0
			var g: Array = _q.pop_front()
			_send(g[1], g[2])
		return false
	_wait += dt
	if _wait < 1.5:                      # que acaben de caer los papeles
		return false
	_wait = 0.0
	var pick: Control = main.languages
	match _step:
		0:
			if main.curtain.visible or pick.visible and pick._t < pick.TURN + 0.5:
				return false
			if not pick.visible or main.title.visible or main.running:
				return _done("recién instalado no pregunta el idioma")
			if FileAccess.file_exists("user://partida.json"):
				return _done("guarda partida antes de que escojan idioma")
			var shown := Rect2(Vector2.ZERO, pick.size)
			for b: Button in pick._cards.values() + [pick._star]:
				_ok(shown.encloses(_body(b)), "%s se sale de la pantalla" % b.name)
				for o: Button in pick._cards.values() + [pick._star]:
					_ok(o == b or not _body(o).intersects(_body(b)), "%s y %s se enciman" % [b.name, o.name])
			_ok(pick._asking != "en", "la pregunta no va pasando por todos los idiomas")
			_ok(pick._logo.is_visible_in_tree(), "el rótulo no llegó a la pantalla de idioma")
			tap(pick._cards["ja"].get_global_rect().get_center())
		1:
			_ok(pick.pick == "ja" and pick._star.text == "いらっしゃい！" and pick._question.text == "何語でお出ししましょう？", "tocar una cartulina no la prueba")
			tap(pick._cards["zh"].get_global_rect().get_center())
		2:
			_ok(pick._star.text == "里边请！", "no deja cambiar de opinión")
			tap(pick._cards["ja"].get_global_rect().get_center())
		3:
			tap(pick._star.get_global_rect().get_center())
		4:
			if pick.visible or not main.title.visible:
				return _done("la estrella no lleva al inicio")
			var cfg := ConfigFile.new()
			cfg.load("user://ajustes.cfg")
			_ok(cfg.get_value("juego", "idioma", "") == "ja", "no se guarda el idioma")
			_ok(Idioma.now == "ja" and Idioma.t("Opciones") == "設定" and main.title._tag.text == "屋台を開ける", "el inicio no sale en japonés")
			_ok(Ui.title_font.get_string_size("屋台", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x > 60.0, "la letra del puesto no trae su pareja japonesa")
			press("Opciones")
		5:
			if not main.options.visible:
				return _done("no abre Opciones en japonés")
			tap((main.options.find_child("idioma_en", true, false) as Button).get_global_rect().get_center())
		6:
			_ok(Idioma.now == "en" and main.title._tag.text == "open the stand", "Opciones no cambia el idioma al momento")
			main.options.close()
			main.career.day = 4          # con partida empezada ya se puede empezar de cero
			main.career.money = 900.0
			main._save_game()
			main.options.open(true, false, false)
		7:
			press("Empezar de cero")
		8:
			press("¿Seguro?")
		9:
			if not pick.visible or main.title.visible or main.career.day != 1:
				return _done("empezar de cero no vuelve a preguntar el idioma: día %d, opciones %s «%s», inicio %s" % [main.career.day, main.options.visible, main.options._restart.text, main.title.visible])
			_ok(pick.pick == "en", "no recuerda el idioma que ibas usando")
			tap(pick._star.get_global_rect().get_center())
		10:
			if not main.title.visible:
				return _done("no regresa al inicio")
			press("¡Pásele!")
		11:
			if not main.shift is Practice:
				return _done("empezar de cero no lleva al tutorial")
			if main.shift.customers.is_empty():
				_step -= 1
			else:
				main._set_paused(true)
				var c: Customer = main.shift.customers[0]
				_ok(c.order.dialogue.ends_with("one suadero, with everything."), "en inglés pide: «%s»" % c.order.dialogue)
				root.get_node("Ajustes").put("idioma", "zh")
				_ok(c.order.dialogue.ends_with("一个牛腩，全加。"), "cambiar a media venta no traduce lo pedido: «%s»" % c.order.dialogue)
				_ok(main.hud._lesson._title.text.begins_with("教程"), "la lección no cambia de idioma")
				main._set_paused(false)
		12:
			return _done("")
	_step += 1
	return false

## El papel sin sus picos ni su vaivén.
static func _body(b: Button) -> Rect2:
	return Rect2(b.get_global_transform() * (b.size * 0.5) - b.size * 0.44, b.size * 0.88)

func _done(why: String) -> bool:
	if why != "":
		_bad_ones.append(why)
	for x in _bad_ones:
		printerr("FALLA: ", x)
	print("idiomas: %d comprobaciones, %d fallas" % [_checks, _bad_ones.size()])
	quit(0 if _bad_ones.is_empty() else 1)
	return true
