extends SceneTree
## La gente camina de verdad: llega a su lugar viendo a la barra, el pie de apoyo no patina,
## hace sus gestos (también con la cara) y al irse desaparece.
##   godot --headless --fixed-fps 60 --path . -s tests/people.gd
const DT := 1.0 / 60.0
const MAX_SLIDE := 0.22          ## m/s promedio del pie apoyado (el cuerpo va a 1.3)
const MIN_GAP := 0.42            ## m entre centros, los dos caminando: hombro con hombro
const MIN_BEHIND := 0.38         ## por detrás de uno ya parado de frente a la barra (cabe en 0.33)

## Todos parpadean, el que se desespera frunce la cara y el que come abre la boca.
func _faces() -> bool:
	for who: String in Person.WHO:
		var p := Person.create(who)
		root.add_child(p)
		var top := {"parpadea": 0.0, "feliz": 0.0, "molesto": 0.0, "abre": 0.0}
		if p._features.size() < 2:
			_bad("la cara de %s no se mueve" % who)
			return true
		for f: Array in p._features:
			for g: String in f[1]:
				if f[1][g] < 0:
					_bad("a %s le falta el gesto «%s»" % [who, g])
					return true
		for step: Array in ([["pica", "espera"], ["posa", "espera"]] if who == "taquero" else [["espera", "espera"], ["saluda", "espera"], ["reniega", "apura"], ["come", "come"]]):
			p._mood = step[1]
			p._play(step[0], 0.0)
			for i in 140:
				p._left = 9.0
				p._gesture(DT)
				for g: String in top:
					top[g] = maxf(top[g], (p._features[0][0] as MeshInstance3D).get_blend_shape_value(p._features[0][1][g]))
		p._blink = 0.0
		for i in 12:
			p._gesture(DT)
			top["parpadea"] = maxf(top["parpadea"], p._now["parpadea"])
		if p._now["parpadea"] != 0.0:
			_bad("%s se queda con los ojos cerrados" % who)
			return true
		for g: String in (["parpadea", "feliz"] if who == "taquero" else top.keys()):
			if top[g] < 0.25:
				_bad("%s no hace el gesto «%s» (%.2f)" % [who, g, top[g]])
				return true
		p.free()
	print("caras: %d personas parpadean, sonríen, se enojan y mastican" % Person.WHO.size())
	return false

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	if await _faces():
		return
	for who: String in Person.WHO:
		if who == "taquero":
			continue
		for x: float in Layout.SEATS:
			var spot := Vector3(x, 0, Layout.SEAT_Z)
			var p := Person.create(who)
			root.add_child(p)
			p.walk_in(spot)
			var sk := p.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var feet := [sk.find_bone("ball_l"), sk.find_bone("ball_r")]
			var before: Array = [null, null]
			var slide := 0.0
			var n := 0
			var yaw := 0.0
			var secs := 0.0
			while p.mode == Person.Mode.WALK:
				secs += DT
				if secs > 6.0:
					return _bad("%s no llega al lugar %.2f" % [who, x])
				await process_frame
				var now: Array = feet.map(func(b: int) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(b).origin)
				var low := 0 if (now[0] as Vector3).y < (now[1] as Vector3).y else 1
				if before[low] != null and secs > 0.3 and p._v > 1.0 and absf(angle_difference(yaw, p.rotation.y)) < 0.6 * DT:      # en la curva el pie sí gira
					var d: Vector3 = now[low] - before[low]
					slide += Vector2(d.x, d.z).length() / DT
					n += 1
				before = now
				yaw = p.rotation.y
			slide /= maxf(n, 1.0)
			if p.position.distance_to(spot) > 0.03 or absf(angle_difference(p.rotation.y, p._face)) > 0.6:
				return _bad("%s queda mal parado en %.2f" % [who, x])
			if slide > MAX_SLIDE:
				return _bad("a %s le patinan los pies: %.2f m/s" % [who, slide])
			for mood: String in ["apura", "come", "paga"]:
				p._left = 0.0
				p.feel(mood)
				await process_frame
				await process_frame
				if p._anim.current_animation not in Person.MOODS[mood]:
					return _bad("%s no hace «%s» sino «%s»" % [who, mood, p._anim.current_animation])
			p.walk_out(x > 0.0)
			var out := 0.0
			while is_instance_valid(p):
				out += DT
				if out > 7.0:
					return _bad("%s no se va" % who)
				await process_frame
			if x == Layout.SEATS[1]:
				print("%s: llega en %.1f s, se va en %.1f s, pie apoyado %.2f m/s" % [who, secs, out, slide])
	# Uno se va y otro llega, en todos los lugares y a destiempo: ni se enciman ni se atoran.
	var closest := 9.0
	var behind := 9.0
	var worst := ""
	var slowest := 0.0
	for i in Layout.SEATS.size():
		for j in Layout.SEATS.size():
			for delay: int in [-150, -110, -80, -50, -20, 0, 30, 60, 90, 120]:
				var a := Person.create("taxista")
				var b := Person.create("vecina")
				root.add_child(a)
				root.add_child(b)
				b.position = Vector3(9, 0, 0)
				a.settle(Vector3(Layout.SEATS[i], 0, Layout.SEAT_Z))
				if i == j and delay < 0:      # nadie llega a un lugar ocupado
					a.free()
					b.free()
					continue
				if delay < 0:
					b.walk_in(Vector3(Layout.SEATS[j], 0, Layout.SEAT_Z))
				else:
					a.walk_out(true)
				for k in absi(delay):
					await process_frame
				if delay < 0:
					a.walk_out(true)
				else:
					b.walk_in(Vector3(Layout.SEATS[j], 0, Layout.SEAT_Z))
				var wait := 0.0
				while is_instance_valid(a) or b.mode == Person.Mode.WALK:
					wait += DT
					if wait > 12.0:
						return _bad("se atoraron al cruzarse (%d, %d, %d)" % [i, j, delay])
					if is_instance_valid(a) and b.mode == Person.Mode.STAND:
						behind = minf(behind, a.position.distance_to(b.position))
					elif is_instance_valid(a) and a.position.distance_to(b.position) < closest:
						closest = a.position.distance_to(b.position)
						worst = "sale %d, llega %d, %d cuadros" % [i, j, delay]
					await process_frame
				slowest = maxf(slowest, wait)
				b.free()
	print("cruce más cerrado: %.2f m (%s); por detrás de uno parado: %.2f m; el más tardado %.1f s" % [closest, worst, behind, slowest])
	if closest < MIN_GAP or behind < MIN_BEHIND:
		return _bad("se enciman al cruzarse")
	print("gente: todo bien")
	quit(0)

func _bad(why: String) -> void:
	printerr("FALLA: ", why)
	quit(1)
