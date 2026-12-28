class_name Idioma
extends RefCounted
## En qué idioma habla el juego. El original es el español y cada frase en español es su propia clave:
## la traducción sale de data/idiomas.json, que trae los cuatro idiomas juntos en cada renglón.
## Los letreros y botones se traducen solos; lo que se arma con números o se dibuja a mano pasa por `t`.

const ALL: Array[String] = ["es", "en", "nah", "ja", "zh"]
const NAME := {"es": "Español", "en": "English", "nah": "Náhuatl", "ja": "日本語", "zh": "中文"}
const FONTS := "res://assets/fonts/"
## Las letras del puesto no traen japonés ni chino: cada una lleva su pareja con el mismo aire.
const PAIR := {"PassionOne-Bold": "titulo", "BarlowCondensed-SemiBold": "texto", "PermanentMarker-Regular": "plumon"}

static var now := "es"
static var _words: Translation
static var _table := {}
static var _kept: Array[Font] = []       ## si nadie las sostiene, al volver a cargarlas pierden a su pareja

static func use(id: String) -> void:
	id = id if id in ALL else "es"
	if id == now and not _kept.is_empty():
		return
	now = id
	if _words != null:
		TranslationServer.remove_translation(_words)
		_words = null
	if id != "es":
		_words = Translation.new()
		_words.locale = id
		var col := _column(id)
		for k: String in _table:
			_words.add_message(k, _table[k][col])
		TranslationServer.add_translation(_words)
	TranslationServer.set_locale(id)
	_kept.clear()
	for base: String in PAIR:
		var f := load(FONTS + base + ".woff2") as FontFile
		f.fallbacks = _pairs(PAIR[base])
		_kept.append(f)

## Japonés y chino comparten letras, pero cada quien las dibuja distinto: va primero la del idioma en uso.
static func _pairs(style: String) -> Array[Font]:
	var out: Array[Font] = []
	for id: String in (["zh", "ja"] if now == "zh" else ["ja", "zh"]):
		out.append(load("%s%s_%s.woff2" % [FONTS, id, style]))
	return out

static func _column(id: String) -> int:
	if _table.is_empty():
		_table = Db._load("idiomas")
	return (_table["_"] as Array).find(id)

## Una frase en un idioma que no es el que va: cada cartulina saluda en el suyo.
static func say(id: String, text: String) -> String:
	return text if id == "es" else String(_table[text][_column(id)]) if not _table.is_empty() or _column(id) >= 0 else text

## El plumón de cada idioma.
static func pen(id: String) -> Font:
	return load("%s%s_plumon.woff2" % [FONTS, id]) if id in ["ja", "zh"] else load(FONTS + "PermanentMarker-Regular.woff2")

static func t(text: String) -> String:
	return TranslationServer.translate(text) if _words != null else text

## Cómo se llama algo del puesto a media frase: "pina" -> "piña" -> "pineapple".
static func thing(id: String) -> String:
	return t({"pina": "piña", "limon": "limones", "salsa_verde": "salsa verde", "salsa_roja": "salsa roja", "salsa_arbol": "salsa de árbol"}.get(id, id))

## El del teléfono, si es uno de los nuestros; si no, inglés.
static func of_phone() -> String:
	var lang := OS.get_locale_language()
	return {"nah": "nah", "nhn": "nah", "nci": "nah", "cmn": "zh"}.get(lang, lang if lang in ALL else "en")
