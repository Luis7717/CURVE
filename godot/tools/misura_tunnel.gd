# Tunnel e pallonetti: il portatore va a riprendersi il pallone o lo supera e torna indietro? (Luis 2026-12-29, "Correggi il
# tunnel"). Per ogni seme: verso del pallone rispetto alla porta avversaria, di quanto il portatore lo supera, la
# svolta più grande della corsa, tempo dal calcio alla presa, distanza minima dal difensore.
#   $G --headless --path godot -s res://tools/misura_tunnel.gd [-- --id=tunnel --semi=24]
extends SceneTree

const TD := preload("res://tests/test_dribbling.gd")
const DT := 1.0 / 60.0


func _init() -> void:
	var opz := {}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opz[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for id: String in ([String(opz.id)] if opz.has("id") else ["tunnel", "sombrero", "bicicletta"]):
		var n := 0
		var somma := {}
		var peggio := {}
		for sd in range(1, int(opz.get("semi", "24")) + 1):
			var r := misura(sd, id)
			if r.is_empty():
				continue
			n += 1
			for k: String in r:
				somma[k] = float(somma.get(k, 0.0)) + float(r[k])
				peggio[k] = maxf(float(peggio.get(k, -INF)), float(r[k]) * (-1.0 if k == "vicino" else 1.0))
		print("%s (%d riusciti)" % [id, n])
		for k: String in somma:
			print("   %-10s media %6.2f   peggiore %6.2f" % [k, somma[k] / n, absf(peggio[k])])
	quit()


static func misura(sd: int, id: String) -> Dictionary:
	var r := TD.book_and_resolve(sd, true, id)
	var m: Object = r[0]
	var p: Object = r[1]
	var o: Object = r[2]
	if r[3] == null or not r[3].ok:
		m.dispose()
		return {}
	m.portaAuto = true
	var out := {"diagonale": 0.0, "supera": 0.0, "svolta": 0.0, "tempo": 9.0, "vicino": 99.0, "indietro": 0.0}
	var via := false
	var t := 0.0
	var v0 := Vector2.ZERO
	var y_max: float = -INF
	for i in 420:
		m.step(DT)
		var fine := false
		for e: Dictionary in m.events:
			if e.type == "dribble_palla":
				via = true
				out.diagonale = rad_to_deg(absf(Vector2(m.ball.finto.vx, m.ball.finto.vy).angle_to(Vector2(0, 1))))
				v0 = Vector2(m.ball.finto.vx, m.ball.finto.vy).normalized()
			elif e.type == "dribble_presa":
				out.tempo = t if e.ok else 9.0
				fine = true
		m.events.clear()
		if fine:
			break
		if not via:
			continue
		t += DT
		out.vicino = minf(out.vicino, Vector2(p.x - o.x, p.y - o.y).length())
		y_max = maxf(y_max, p.y)
		out.indietro = maxf(out.indietro, y_max - p.y)
		if m.ball.finto != null:
			out.supera = maxf(out.supera, (Vector2(p.x, p.y) - Vector2(m.ball.finto.x, m.ball.finto.y)).dot(v0))
		var v := Vector2(p.vx, p.vy)
		if v.length() > 2.0:
			out.svolta = maxf(out.svolta, rad_to_deg(absf(v.angle_to(Vector2(0, 1)))))
	m.dispose()
	return out
