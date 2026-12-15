# Tiri acrobatici (sim/acrobazie.gd, Luis 2026-12-11): rovesciata con la porta alle spalle, mezza rovesciata con la
# porta di lato, scelti dall'altezza del pallone e da dove arriva; bravura = vol 60% + agi 40%, sotto ACRO_MIN niente.
extends "test_base.gd"

const Acro := preload("../sim/acrobazie.gd")
const Motion := preload("../sim/motion.gd")
const Figura := preload("res://scripts/partita/figura.gd")
const TV := preload("res://scripts/partita/texture_vista.gd")
const Coord := preload("res://scripts/coord.gd")


func _scena(rif: bool = true) -> SimMatchScript:
	var m := H.scene(3, [false, false])
	m.rifiniture = rif
	return m


# attaccante della squadra 0 (attacca verso +y, porta a y = 50) a 10 m dalla porta, bravura acrobatica `s`
func _attaccante(m: SimMatchScript, s: float = 80.0) -> R.Player:
	var p: R.Player = m.team(0)[9]
	H.wake(p, 0.0, 40.0)
	p.st.tir = s
	p.st.dri = s
	p.st.sub = {}
	return p


func test_costanti_copiate_uguali() -> bool:
	check(Acro.HEAD_LO_ACRO == Motion.HEAD_LO, "HEAD_LO")
	check(Acro.VOLLEY_V0_ACRO == Motion.VOLLEY_V0, "VOLLEY_V0")
	check(Acro.AIR_SHOT_RANGE_ACRO == Motion.AIR_SHOT_RANGE, "AIR_SHOT_RANGE")
	return done()


func test_tipo_secondo_posizione_del_pallone() -> bool:
	var m := _scena()
	var p := _attaccante(m)
	# pallone che va verso la porta (+y): arriva dal campo, chi lo guarda ha la porta alle spalle
	eq(m.acroTipo(p, 1.8, 0.0, 12.0), "rovesciata", "porta alle spalle, pallone alto")
	eq(m.acroTipo(p, 1.1, 0.0, 12.0), "rovesciata", "porta alle spalle, pallone a mezza altezza")
	eq(m.acroTipo(p, 0.6, 0.0, 12.0), "", "porta alle spalle, pallone basso: al volo di sempre")
	eq(m.acroTipo(p, 1.2, 12.0, 0.0), "mezza", "pallone dalla fascia: mezza rovesciata")
	eq(m.acroTipo(p, 2.1, 12.0, 0.0), "", "dalla fascia ma alto: di testa")
	eq(m.acroTipo(p, 1.2, 0.0, -12.0), "", "pallone che arriva dalla porta: di fronte, niente acrobazie")
	# Luis 2026-12-15, report "quella schifezza era una rovesciata? Non ha colpito la palla col piede": la CPU la
	# faceva col pallone a 2,5 m, dove il piede non arriva
	eq(m.acroTipo(p, 2.5, 0.0, 12.0), "", "porta alle spalle ma pallone a 2,5 m: di testa")
	eq(m.acroTipo(p, 2.05, 0.0, 12.0), "rovesciata", "pallone a 2,05 m: rovesciata")
	return done()


# la posa porta il piede che calcia all'altezza del pallone al contatto (mosse/acrobazia.gd alza; prima stava a ~1,4 m
# qualunque fosse il pallone)
func test_il_piede_della_rovesciata_arriva_al_pallone() -> bool:
	var f := Figura.new()
	f.prepara({"maglia": Color.RED, "calzoncini": Color.WHITE, "calzettoni": Color.RED, "bordino": Color.WHITE},
		{"pelle": Color.TAN, "capelli": Color.BLACK}, 0.0, TV.avviso())
	(Engine.get_main_loop() as SceneTree).root.add_child(f)
	for tipo: String in ["rovesciata", "mezza"]:
		var hs: Array = [1.0, 1.6, 2.05] if tipo == "rovesciata" else [1.0, 1.4, 1.75]
		for h: float in hs:
			var p := R.Player.new()
			p.state = "down"
			p.acro = tipo
			p.acroT = 0.0
			p.acroH = h
			p.fy = 1.0
			var c := {"t": 1.0, "phase": "play", "flip": 1.0, "yaw": 0.0, "ball": R.Ball.new(), "trick": null, "coreo": null,
				"m": null, "carica": {}, "replay": false}
			for k in 30:
				f.posa(p, DT, c)
			var piede := 0.0
			for osso: String in ["ball_r", "ball_l"]:
				f._gcache.clear()
				piede = maxf(piede, (f.transform * (f.corpo.transform * f.pos_corpo(osso))).y / Coord.SCALE)
			check(absf(piede - h) < 0.12, "%s: pallone a %.2f m, piede a %.2f m" % [tipo, h, piede])
	f.queue_free()
	return done()


func test_statistica_e_opzione() -> bool:
	var m := _scena()
	var p := _attaccante(m, 50.0)
	eq(m.acroTipo(p, 1.8, 0.0, 12.0), "", "bravura sotto ACRO_MIN: niente rovesciata")
	p.st.tir = 70.0
	p.st.dri = 70.0
	near(Acro.acroSkill(p), 70.0, 1e-6, "senza sotto-statistiche: vol = tir, agi = dri")
	p.st.sub = {"vol": 90.0, "agi": 40.0}
	near(Acro.acroSkill(p), 90.0 * 0.6 + 40.0 * 0.4, 1e-6, "vol 60% + agi 40%")
	var m2 := _scena(false)
	var p2 := _attaccante(m2)
	eq(m2.acroTipo(p2, 1.8, 0.0, 12.0), "", "senza rifiniture: motore di prima")
	p.x = 0.0
	p.y = 10.0
	eq(m.acroTipo(p, 1.8, 0.0, 12.0), "", "lontano dalla porta: niente")
	return done()


func test_piu_bravo_piu_preciso() -> bool:
	var m := _scena()
	var p := _attaccante(m, 90.0)
	var a: Array = m.acroTiro(p, "rovesciata", 1.0)
	p.st.tir = 60.0
	p.st.dri = 60.0
	var b: Array = m.acroTiro(p, "rovesciata", 1.0)
	var c: Array = m.acroTiro(p, "mezza", 1.0)
	note("errore rovesciata: bravura 90 %.1f°, 60 %.1f° · mezza 60 %.1f° (al volo normale 60: %.1f°)" % [a[0], b[0], c[0], 3.0 + 40.0 * 0.08])
	check(float(a[0]) < float(b[0]), "più bravo = meno errore")
	check(float(c[0]) < float(b[0]), "la mezza è più facile della rovesciata")
	check(float(b[0]) > 3.0 + 40.0 * 0.08, "più difficile del colpo al volo normale")
	check(float(a[1]) > float(b[1]), "più bravo = più forte")
	return done()


func _pallone_alle_spalle(m: SimMatchScript, h: float) -> void:
	var b := m.ball
	var q: R.Player = m.team(0)[7]
	H.wake(q, -10.0, 20.0)
	b.x = 0.0
	b.y = 39.4
	b.h = h
	b.vx = 0.0
	b.vy = 12.0
	b.vh = -1.0
	b.kick = R.Kick.make(0, q, "loft", 0.0, [], false)
	b.last = q


func test_rovesciata_in_partita_e_a_terra() -> bool:
	var m := _scena()
	var p := _attaccante(m)
	_pallone_alle_spalle(m, 1.6)
	var rng0: int = m.rng.a
	eq(m.airPlay(p), "volley", "pallone all'altezza della testa ma porta alle spalle: colpo al volo acrobatico")
	m.airHit(p, "volley")
	var e: Dictionary = {}
	for ev: Dictionary in m.events:
		if ev.type == "kick":
			e = ev
	eq(String(e.get("acro", "?")), "rovesciata", "evento del calcio con la rovesciata")
	eq(p.state, "down", "dopo la rovesciata resta a terra")
	eq(p.acro, "rovesciata", "segno per la grafica")
	check(m.ball.vy > 5.0, "il pallone va verso la porta (%.1f m/s)" % m.ball.vy)
	check(p.fy < -0.9, "girato verso dove arrivava il pallone")
	# stessi numeri casuali del colpo al volo di sempre
	var m2 := _scena()
	var p2 := _attaccante(m2, 40.0)
	_pallone_alle_spalle(m2, 1.2)
	check(m2.rng.a == rng0, "stessa partenza")
	m2.airHit(p2, "volley")
	eq(p2.acro, "", "scarso: colpo al volo normale")
	check(m.rng.a == m2.rng.a, "stessa sequenza di numeri casuali")
	# si rialza
	for i in 120:
		m.step(DT)
	eq(p.state, "play", "dopo due secondi è in piedi")
	eq(p.acro, "", "segno tolto")
	return done()


func test_previsione_per_la_grafica() -> bool:
	var m := _scena()
	var p := _attaccante(m)
	var q: R.Player = m.team(0)[7]
	var b := m.ball
	b.x = 0.0
	b.y = 37.0
	b.h = 2.2
	b.vx = 0.0
	b.vy = 12.0
	b.vh = 0.0
	b.kick = R.Kick.make(0, q, "loft", 0.0, [], false)
	var rng0: int = m.rng.a
	var pr: Dictionary = m.acroPrevisto(p)
	eq(String(pr.get("tipo", "")), "rovesciata", "previsto")
	check(float(pr.get("t", 9.0)) > 0.05 and float(pr.get("t", 9.0)) < 0.4, "in anticipo")
	check(m.rng.a == rng0, "nessun numero casuale")
	b.kick = R.Kick.make(1, m.team(1)[5], "loft", 0.0, [], false)
	check(m.acroPrevisto(p).is_empty(), "lancio dell'avversario: niente")
	return done()


# col motore che va da solo: il pallone alto arriva all'attaccante con la porta alle spalle (o dalla fascia) e lui
# fa la rovesciata (o la mezza rovesciata)
func test_rovesciata_coi_passi_del_motore() -> bool:
	return _coi_passi(false)


func test_mezza_coi_passi_del_motore() -> bool:
	return _coi_passi(true)


func _coi_passi(mezza: bool) -> bool:
	var m := _scena()
	var p := _attaccante(m)
	p.fy = -1.0
	var q: R.Player = m.team(0)[7]
	H.wake(q, -10.0, 20.0)
	var b := m.ball
	var da := Vector2(9.0, 0.0) if mezza else Vector2(0.0, -9.0)
	b.x = p.x + da.x
	b.y = p.y + da.y
	b.h = 3.0
	var T := 0.75
	b.vx = -da.x / T
	b.vy = -da.y / T
	b.vh = ((0.5 if mezza else 1.0) - 3.0 + 0.5 * C.G * T * T) / T
	b.kick = R.Kick.make(0, q, "loft", 0.0, [], false)
	b.last = q
	var acro := ""
	var visto := false
	for i in 90:
		if not m.acroPrevisto(p).is_empty():
			visto = true
		m.step(DT)
		for e: Dictionary in m.events:
			if e.type == "kick" and e.p == p:
				acro = String(e.get("acro", ""))
				note("colpo: %s %s a %.1f m di altezza" % [e.kind, acro, b.h])
		m.events.clear()
		if acro != "":
			break
	check(visto, "previsto prima del colpo")
	eq(acro, "mezza" if mezza else "rovesciata", "colpo acrobatico fatto dal motore")
	return done()
