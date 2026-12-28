extends Node
## Audio diegético. La manteca es la interfaz: tres capas en loop cuyo volumen
## sale de la tanda que está más cerca de pasarse. En nivel 4+ es la única ayuda.

const LOOPS := {"low": "sizzle_low_loop", "crisp": "sizzle_high_pitch_crisp", "burn": "sizzle_burn_loop", "calle": "calle_loop", "lluvia": "lluvia_loop", "gente": "gente_loop"}
const SHOTS := ["sizzle_drop", "sizzle_pull", "chop_0", "chop_1", "chop_2", "chop_3", "slice", "whoosh", "catch", "lid", "plastico", "bottle", "coin", "bill", "fail", "perfect", "cash", "tick", "combo", "star", "party", "banda"]

## Canciones del autor del juego (data/canciones.json). `playlist` son las que ya son tuyas.
var playlist: Array[String] = ["el_sazon_de_la_esquina", "noche_en_san_felipe"]
const MUSIC_DB := -15.0      ## por debajo de la manteca: el chisporroteo avisa cuándo sacar la carne

var music_on: bool:
	get: return Ajustes.musica != "no"
var _music := AudioStreamPlayer.new()
var _song := "el_sazon_de_la_esquina"
var _bag: Array[String] = []     ## las que faltan de sonar en esta vuelta, ya revueltas
var _music_db := MUSIC_DB
var _loops := {}
var _shout := AudioStreamPlayer.new()      ## el grito dura casi cinco segundos: en `_pool` lo cortaría otro sonido. Se calla con la pausa
var _after: Tween
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0

## La muestra de una canción que todavía no es tuya: `done`, se acabó sola.
signal taste_over(id: String, done: bool)
const TASTE := 12.0          ## segundos que dura; de ahí en adelante, comprada
const TASTE_IN := 0.3
const TASTE_OUT := 1.6
var _taste := AudioStreamPlayer.new()
var _taste_id := ""
var _taste_left := 0.0
var _slide: Tween                ## la que está moviendo el volumen de la bocina: una a la vez

func _ready() -> void:
	set_process(false)
	_taste.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_taste)
	Ajustes.changed.connect(_on_settings)
	_heard = Ajustes.musica
	_song = playlist.pick_random()
	_music.process_mode = Node.PROCESS_MODE_ALWAYS      # en la pausa sigue sonando la bocina
	add_child(_music)
	_music.finished.connect(next_song)
	for id: String in SHOTS:
		_streams[id] = load("res://assets/audio/%s.wav" % id)
	for id: String in LOOPS:
		var st := (load("res://assets/audio/%s.wav" % LOOPS[id]) as AudioStreamWAV).duplicate() as AudioStreamWAV
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		_loops[id] = p
	_shout.stream = load("res://assets/audio/es_fiesta.wav")
	add_child(_shout)
	for _i in 10:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS       # los botones suenan aunque el puesto esté en pausa
		add_child(p)
		_pool.append(p)

## Prende la bocina con `song` ("" deja la que ya suena). Al acabar una rola sigue la otra.
func music(db := MUSIC_DB, song := "") -> void:
	_music_db = db
	stop_taste()
	_music.pitch_scale = 1.0
	if song != "" and song != _song:
		_song = song
		_music.stop()
	if not music_on:
		_music.stop()
		return
	if _music.playing:
		_loud(db + _trim(), 0.8)
		return
	_loud(0.0, 0.0)
	_music.volume_db = db + _trim()
	_music.stream = load("res://assets/music/%s.ogg" % _song)
	_music.play()

## Unos segundos de lo más pegajoso de una canción que no es tuya (`muestra` en data/canciones.json: en qué
## segundo empieza). La tuya espera callada y luego sigue donde iba. Se oye aunque la música esté apagada:
## alguien pidió oírla.
func taste(id: String) -> void:
	var was := _taste_id
	_taste_id = id
	_taste_left = TASTE
	_taste.stream = load("res://assets/music/%s.ogg" % id)
	_taste.volume_db = -80.0
	_taste.play(maxf(0.0, float(Db.songs[id]["muestra"]) - TASTE_IN))
	set_process(true)
	if was != "":
		taste_over.emit(was, false)
	elif _music.playing:
		_loud(-60.0, 0.35).tween_callback(_music.set_stream_paused.bind(true))

func _loud(db: float, sec: float) -> Tween:
	if _slide != null:
		_slide.kill()
	if sec <= 0.0:
		return null
	_slide = create_tween()
	_slide.tween_property(_music, "volume_db", db, sec)
	return _slide

func stop_taste(done := false) -> void:
	if _taste_id == "":
		return
	var id := _taste_id
	_taste_id = ""
	set_process(false)
	_taste.stop()
	_taste.stream = null
	_music.stream_paused = false
	if music_on:
		_loud(_music_db + _trim(), 0.8)
	taste_over.emit(id, done)

## Cuál se está probando, y qué tanto lleva (0 a 1).
func tasting() -> String:
	return _taste_id

func taste_share() -> float:
	return clampf(1.0 - _taste_left / TASTE, 0.0, 1.0)

func _process(dt: float) -> void:
	_taste_left -= dt
	if _taste_left <= 0.0:
		stop_taste(true)
		return
	var k := minf(minf((TASTE - _taste_left) / TASTE_IN, _taste_left / TASTE_OUT), 1.0)
	_taste.volume_db = linear_to_db(maxf(k, 0.0001)) - 9.0 + (_trim() if music_on else 0.0)

## La Fiesta: gritan «¡Es hora de la fiesta!» y, en cuanto acaban, entran las trompetas y la bocina a todo lo que da.
func party(on: bool) -> void:
	create_tween().tween_property(_music, "pitch_scale", 1.07 if on else 1.0, 0.4)
	_hush()
	if not on:
		_loud(MUSIC_DB + _trim(), 0.4)
		return
	if Ajustes.efectos == "no":
		_blast()
		return
	_shout.volume_db = -3.0 + float(Ajustes.VOLUME[Ajustes.efectos])
	_shout.play()
	_after = create_tween()
	_after.tween_callback(_blast).set_delay(_shout.stream.get_length() - 0.25)

func _blast() -> void:
	_loud(MUSIC_DB + _trim() + 8.0, 0.4)
	play("party", -3.0, 1.0)

func _hush() -> void:
	if _after != null:
		_after.kill()
	_shout.stop()

## Con la banda encima la rola se acelera tantito y se oye el murmullo del puesto lleno, un poco abajo de la canción.
func rush(on: bool) -> void:
	_crowd = 0.32 if on else 0.0
	create_tween().tween_property(_music, "pitch_scale", 1.05 if on else 1.0, 0.8)

func next_song() -> void:
	music(_music_db, shuffled())

## La que sigue, al azar: suenan todas las tuyas antes de que se repita una, y nunca la misma dos veces seguidas.
func shuffled() -> String:
	_bag = _bag.filter(func(x: String) -> bool: return x in playlist and x != _song)
	if _bag.is_empty():
		_bag = playlist.filter(func(x: String) -> bool: return x != _song)
		_bag.shuffle()
	return _bag.pop_back() if not _bag.is_empty() else _song

func song_title() -> String:
	return Db.songs[_song]["nombre"]

func song() -> String:
	return _song

func _trim() -> float:
	return maxf(Ajustes.VOLUME[Ajustes.musica], -20.0)

func set_music(on: bool) -> void:
	Ajustes.put("musica", "normal" if on else "no")

var _heard := "normal"
var _crowd := 0.0                ## qué tan fuerte se oye el murmullo de la gente

func _on_settings() -> void:
	if _heard != Ajustes.musica:
		_heard = Ajustes.musica
		music(_music_db)
	if Ajustes.efectos == "no":
		stop_ambience()

## `pitch` en 0 varía tantito cada vez; con valor fijo sirve para que la escala suba con el combo.
func play(id: String, db := -4.0, pitch := 0.0) -> void:
	if id == "chop":
		id = "chop_%d" % (randi() % 4)
	if not _streams.has(id) or Ajustes.efectos == "no":
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[id]
	p.pitch_scale = pitch if pitch > 0.0 else randf_range(0.95, 1.06)
	p.volume_db = db + float(Ajustes.VOLUME[Ajustes.efectos])
	p.play()

func stop_ambience() -> void:
	_crowd = 0.0
	_hush()
	for id: String in _loops:
		(_loops[id] as AudioStreamPlayer).stop()

func _fade(id: String, linear: float) -> void:
	var p := _loops[id] as AudioStreamPlayer
	if Ajustes.efectos == "no":
		return
	var goal := linear_to_db(maxf(linear, 0.0001)) + float(Ajustes.VOLUME[Ajustes.efectos])
	p.volume_db = lerpf(p.volume_db, goal, 0.12)
	if linear > 0.001 and not p.playing:
		p.play(randf() * p.stream.get_length())      # que no empiece siempre igual
	elif linear <= 0.001 and p.playing and p.volume_db < -60.0:
		p.stop()

## `focus`: la tanda que trae el jugador en la pinza; acercar el oído cuenta.
func update_kitchen(k: Kitchen, focus: MeatPiece) -> void:
	var low := 0.05 * k.heat
	var crisp := 0.0
	var burn := 0.0
	for p in k.pieces:
		var w := p.window()
		var g := Punto.green(w)
		# Truena agudo mientras está en verde y empieza a sonar a quemado en cuanto entra a lo rojo.
		var done := smoothstep(g.x - 0.4, g.x + 0.6, p.cook)
		var late := smoothstep(g.y - 0.2, w.y, p.cook)
		var near := 1.0 if p == focus else (0.55 if focus == null else 0.25)
		low += near * 0.20 * k.heat * (1.0 - 0.8 * done)
		crisp = maxf(crisp, near * k.heat * done * (1.0 - 0.8 * late))
		burn = maxf(burn, near * late)
	_fade("low", minf(low, 0.8))
	_fade("crisp", crisp * 0.8)
	_fade("burn", burn * 0.8)
	_fade("calle", 0.35)
	_fade("lluvia", 0.5 if k.wet else 0.0)
	_fade("gente", _crowd)
