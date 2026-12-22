# Tiro fuori sul fondo (sim/riprese.gd, opzione "riprese"; Luis 2026-12-04: "a volte i tiri fuori sembrano essere
# dentro, anche se escono si teletrasportano. Falli proseguire fino al pubblico e fai dare al raccattapalle un pallone
# nuovo"). Il pallone uscito non attraversa la rete, vola fino ai cartelloni o al pubblico senza salti; finito tra il
# pubblico il raccattapalle ne lancia uno nuovo e quello vecchio resta laggiù fino al calcio.
extends "test_base.gd"

const SALTO_PALLONE := 1.2   # m in un passo da 1/60 s: oltre è un teletrasporto (la presa al volo del pallonetto del
							 # raccattapalle, CATCH_R 1 m più il pallone davanti ai piedi, c'era già e vale ~1 m)


## partita CPU contro CPU giocata 3 s, poi un tiro della squadra 0 verso la porta in alto: pallone libero in (x, y, h)
## a velocità (vx, vy, vh)
func tiro(sd: int, x: float, y: float, h: float, vx: float, vy: float, vh: float, riprese := true) -> SimMatchScript:
	var m := H.newMatch(sd, 9999.0, [false, false], H.mkTeam("A", 65.0, sd * 7 + 1), H.mkTeam("B", 65.0, sd * 13 + 5), "", {"riprese": riprese})
	H.run(m, 3.0)
	m.phase = "play"
	m.restart = null
	var b := m.ball
	b.owner = null
	b.kick = null
	b.shot = null
	b.ct = 0.0
	b.x = x
	b.y = y
	b.h = h
	b.vx = vx
	b.vy = vy
	b.vh = vh
	b.last = m.team(0)[9]
	m.events.clear()
	_sgombra(m)
	return m


## tutti lontano dal volo del tiro (verso il centrocampo), così nessuno lo tocca: si guarda solo il pallone uscito
static func _sgombra(m: SimMatchScript) -> void:
	for p: R.Player in m.players:
		var x: float = clampf(p.x, -25.0, 25.0)
		var y: float = minf(p.y, C.HL - 30.0)
		if p.pos == "P" and p.team == 1:
			x = 25.0
		p.x = x
		p.y = y
		p.vx = 0.0
		p.vy = 0.0
		p.tx = x
		p.ty = y


## pallone dentro il telo vero della rete (lati sui pali, tetto sopra la traversa, fondo inclinato), visto da fuori
static func nella_rete(x: float, y: float, h: float) -> bool:
	var d: float = absf(y) - C.HL
	var fondo: float = 2.0 + (1.0 - 2.0) * clampf(h / C.GH, 0.0, 1.0)
	return d > 0.05 and d < fondo and absf(x) < C.GW / 2.0 + 0.06 and h < C.GH


## passi fino al calcio della ripresa (al massimo sec s). Ritorna: ok (ripresa calciata), rete (pallone mai nella rete),
## salti (salti del pallone in un passo oltre SALTO_PALLONE, quello del pallone nuovo escluso), max_y (|y| più lontano
## del pallone uscito), stati (del raccattapalle in alto), nuova (pallone nuovo preso), vecchio (pallone vecchio sempre
## oltre i cartelloni e senza salti), vecchio_fermo, vecchio_fine (sparito dopo il calcio), eventi
func segui(m: SimMatchScript, sec: float) -> Dictionary:
	var b := m.ball
	var bb: R.Raccatta = m.raccatte[1]
	var r := {"ok": false, "rete": true, "salti": 0, "salto_max": 0.0, "max_y": 0.0, "stati": [bb.stato], "nuova": false,
		"vecchio": true, "vecchio_fermo": false, "vecchio_visto": false, "vecchio_fine": false, "eventi": [], "scena_max": 0.0,
		"bordo_y": 0.0}
	var prima := Vector3(b.x, b.y, b.h)
	var vprima := Vector3.INF
	var scena := 0.0
	var calciato := false
	for i in int(sec * 60.0):
		m.step(DT)
		var nuova_ora := hasEvent(m.events, "palla_nuova")
		r.eventi.append_array(m.events)
		m.events.clear()
		if nuova_ora:
			r.nuova = true
		var q := Vector3(b.x, b.y, b.h)
		var salto := Vector2(q.x - prima.x, q.y - prima.y).length()
		if salto > SALTO_PALLONE and not nuova_ora:
			r.salti += 1
			r.salto_max = maxf(r.salto_max, salto)
		prima = q
		if b.owner == null and not m.raccattaHaPalla() and nella_rete(b.x, b.y, b.h):
			r.rete = false
		if m.phase == "restart" and not m.restart.rimando and b.owner == null and not m.raccattaHaPalla():
			r.max_y = maxf(r.max_y, absf(b.y))
		var v: R.Ball = m.pallaVecchia
		if v != null:
			r.vecchio_visto = true
			var vq := Vector3(v.x, v.y, v.h)
			if vprima != Vector3.INF and Vector2(vq.x - vprima.x, vq.y - vprima.y).length() > SALTO_PALLONE:
				r.vecchio = false
			if nella_rete(v.x, v.y, v.h):
				r.rete = false
			r.max_y = maxf(r.max_y, absf(v.y))
			r.bordo_y = minf(absf(v.y), r.bordo_y) if r.bordo_y > 0.0 else absf(v.y)
			if C.hyp(v.vx, v.vy) == 0.0 and v.h == 0.0:
				r.vecchio_fermo = true
			vprima = vq
		elif r.vecchio_visto and calciato:
			r.vecchio_fine = true
		if r.stati.back() != bb.stato:
			r.stati.append(bb.stato)
		if m.phase == "restart" and m.restart.scena != "":
			scena += DT
			r.scena_max = maxf(r.scena_max, scena)
		if hasEvent(r.eventi, "kick", func(k: Dictionary) -> bool: return m.restart == null or k.p == m.restart.taker) and m.phase == "play":
			calciato = true
			r.ok = true
			if not r.vecchio_visto or r.vecchio_fine:
				break
	return r


## Luis 2026-12-22, report della 0.1.36 "Ha bucato la porta…": tiro da 3 m che sale ed entra sotto la traversa; dopo il
## gol il pallone si fermava al fondo della rete ma continuava a salire fino a 6,9 m, attraverso il tetto
func test_dopo_il_gol_il_pallone_resta_sotto_il_tetto_della_rete() -> bool:
	for rif: bool in [true, false]:
		var m := H.newMatch(3, 9999.0, [false, false], H.mkTeam("A", 65.0, 22), H.mkTeam("B", 65.0, 44), "", {"riprese": true, "rifiniture": rif})
		H.run(m, 3.0)
		m.phase = "play"
		m.restart = null
		_sgombra(m)
		var b := m.ball
		b.owner = null
		b.kick = null
		b.shot = null
		b.x = -4.9
		b.y = C.HL - 2.8
		b.h = 0.6
		b.vx = 22.0
		b.vy = 23.0
		b.vh = 13.0
		b.last = m.team(0)[9]
		var gol := false
		var alto := 0.0
		for i in 120:
			m.step(1.0 / 60.0)
			if m.phase == "goal":
				gol = true
				alto = maxf(alto, b.h)
		check(gol, "è gol (rifiniture %s)" % rif)
		if rif:
			check(alto <= C.GH + 0.1, "dopo il gol il pallone non passa il tetto della rete (più alto %.2f m)" % alto)
		else:
			check(alto > C.GH + 1.0, "senza rifiniture come prima (più alto %.2f m)" % alto)
	return done()


func test_tiro_sopra_la_traversa_vola_fino_al_pubblico() -> bool:
	# tiro forte da 16 m che passa sopra la traversa: prima restava fermo 2,2 m dietro la linea e la grafica lo
	# disegnava dentro la rete; ora vola sopra i cartelloni fino al pubblico
	var m := tiro(1, 2.0, C.HL - 16.0, 0.3, 0.0, 26.0, 9.0)
	var r := segui(m, 20.0)
	var e: Variant = findEvent(r.eventi, "out")
	check(e != null and e.kind == "goalkick", "fuori sul fondo: rinvio dal fondo")
	check(not hasEvent(r.eventi, "goal"), "non è gol")
	check(r.rete, "il pallone non entra mai nella rete")
	check(r.max_y > m.STAND_Y - 1.0, "arriva fino al pubblico (%.1f m dietro la linea)" % (r.max_y - C.HL))
	check(r.max_y <= m.STAND_Y, "... e lì si ferma (%.1f m)" % (r.max_y - C.HL))
	check(r.nuova, "il raccattapalle prende un pallone nuovo")
	check(hasEvent(r.eventi, "ballboy"), "... e lo lancia")
	check(not r.stati.has("va"), "non va a prendere quello tra il pubblico (%s)" % str(r.stati))
	check(r.stati.has("raccogli") and r.stati.has("lancia"), "si china, prende il pallone nuovo e lo lancia (%s)" % str(r.stati))
	eq(r.salti, 0, "pallone senza teletrasporti (salto più grande %.2f m)" % r.salto_max)
	check(r.vecchio_visto and r.vecchio, "il pallone vecchio continua il suo volo senza salti")
	check(r.bordo_y > m.BOARD_Y, "il pallone vecchio resta oltre i cartelloni (%.1f m)" % (r.bordo_y - C.HL))
	check(r.vecchio_fermo, "... e si ferma laggiù")
	check(r.ok, "il rinvio viene battuto")
	check(r.vecchio_fine, "al calcio il pallone vecchio sparisce")
	check(r.scena_max < m.SCENE_MAX, "scena entro il massimo (%.1f s)" % r.scena_max)
	note("tiro alto: fino a %.1f m dietro la linea, scena %.1f s, raccattapalle %s" % [r.max_y - C.HL, r.scena_max, str(r.stati)])
	return done()


func test_tiro_largo_non_attraversa_la_rete_di_lato() -> bool:
	# rasoterra da destra verso il primo palo, largo di poco: dopo la linea andava verso il centro attraverso il telo
	var m := tiro(2, 14.0, C.HL - 10.0, 0.0, -13.9, 14.4, 0.0)
	var r := segui(m, 20.0)
	var e: Variant = findEvent(r.eventi, "out")
	check(e != null and e.kind == "goalkick", "fuori: rinvio dal fondo")
	check(r.rete, "il pallone non attraversa il telo di lato")
	eq(r.salti, 0, "pallone senza teletrasporti (salto più grande %.2f m)" % r.salto_max)
	check(not r.nuova, "è vicino: il pallone vecchio lo raccoglie qualcuno, niente pallone nuovo")
	check(r.ok and r.scena_max < m.SCENE_MAX, "ripresa battuta entro il massimo (%.1f s)" % r.scena_max)
	note("tiro largo: scena %.1f s, raccattapalle %s" % [r.scena_max, str(r.stati)])
	return done()


func test_pallonetto_sul_tetto_della_rete_scivola_dietro() -> bool:
	# pallonetto lento che scende sopra la porta: resta sul tetto, scivola dietro e cade fuori dalla rete
	var m := tiro(3, 0.5, C.HL - 1.0, 1.5, 0.0, 1.5, 6.5)
	var visto_tetto := false
	var dentro := false
	for i in int(4.0 * 60.0):
		m.step(DT)
		var b := m.ball
		if b.owner == null and absf(b.y) > C.HL + 0.1 and absf(b.y) < C.HL + 1.0 and absf(b.x) < C.GW / 2.0 and b.h > C.GH - 0.1:
			visto_tetto = true
		if b.owner == null and not m.raccattaHaPalla() and nella_rete(b.x, b.y, b.h):
			dentro = true
	check(m.score[0] == 0, "non è gol")
	check(visto_tetto, "il pallone passa sul tetto della rete")
	check(not dentro, "non buca il tetto né il fondo della rete")
	return done()


func test_rasoterra_forte_rimbalza_sui_cartelloni() -> bool:
	# rasoterra forte lontano dalla porta: rimbalza sui cartelloni, non li attraversa; poi la ripresa come sempre
	var m := tiro(4, 12.0, C.HL - 8.0, 0.0, 1.0, 28.0, 0.0)
	var r := segui(m, 20.0)
	check(r.max_y < m.BOARD_Y, "resta davanti ai cartelloni (%.1f m dietro la linea)" % (r.max_y - C.HL))
	check(r.max_y > C.HL + 4.0, "ma ci arriva (%.1f m)" % (r.max_y - C.HL))
	check(not r.nuova, "niente pallone nuovo: è raggiungibile")
	eq(r.salti, 0, "pallone senza teletrasporti (salto più grande %.2f m)" % r.salto_max)
	check(r.ok and r.scena_max < m.SCENE_MAX, "ripresa battuta entro il massimo (%.1f s)" % r.scena_max)
	note("rasoterra: fino a %.1f m, scena %.1f s, raccattapalle %s" % [r.max_y - C.HL, r.scena_max, str(r.stati)])
	return done()


func test_angolo_col_pallone_tra_il_pubblico() -> bool:
	# deviazione alta della difesa (ultimo tocco della squadra 1) che vola in tribuna di lato alla porta: angolo, il
	# raccattapalle lancia un pallone nuovo al battitore alla bandierina
	var m := tiro(5, 18.0, C.HL - 6.0, 1.0, 3.0, 22.0, 8.0)
	m.ball.last = m.team(1)[3]
	var r := segui(m, 20.0)
	var e: Variant = findEvent(r.eventi, "out")
	check(e != null and e.kind == "corner", "angolo")
	check(r.nuova and hasEvent(r.eventi, "ballboy"), "pallone nuovo lanciato dal raccattapalle")
	eq(r.salti, 0, "pallone senza teletrasporti (salto più grande %.2f m)" % r.salto_max)
	check(r.ok and r.scena_max < m.SCENE_MAX, "angolo battuto entro il massimo (%.1f s)" % r.scena_max)
	note("angolo dal pubblico: scena %.1f s" % r.scena_max)
	return done()


func test_scena_ripetibile_col_pallone_nuovo() -> bool:
	var a := tiro(6, 2.0, C.HL - 16.0, 0.3, 0.0, 26.0, 9.0)
	var b := tiro(6, 2.0, C.HL - 16.0, 0.3, 0.0, 26.0, 9.0)
	var vecchio := false
	for i in int(5.0 * 60.0):
		a.step(DT)
		b.step(DT)
		vecchio = vecchio or a.pallaVecchia != null
	var uguali: bool = a.ball.x == b.ball.x and a.ball.y == b.ball.y and a.ball.h == b.ball.h
	for k in a.players.size():
		uguali = uguali and a.players[k].x == b.players[k].x and a.players[k].y == b.players[k].y
	if a.pallaVecchia != null and b.pallaVecchia != null:
		uguali = uguali and a.pallaVecchia.x == b.pallaVecchia.x and a.pallaVecchia.y == b.pallaVecchia.y
	check(vecchio, "c'è stato il pallone nuovo")
	check(uguali, "stesso seme, stessa scena (pallone vecchio compreso)")
	return done()


func test_senza_riprese_come_prima() -> bool:
	var m := tiro(1, 2.0, C.HL - 16.0, 0.3, 0.0, 26.0, 9.0, false)
	for i in 60:
		m.step(DT)
		if m.phase == "restart":
			break
	eq(m.phase, "restart", "rinvio")
	eq(m.restart.scena, "", "senza l'opzione niente scena")
	check(m.pallaVecchia == null, "niente pallone vecchio")
	eq(m.ball.owner, m.restart.taker, "pallone subito al battitore (come sempre)")
	return done()


func test_partita_vera_senza_teletrasporti_dal_fondo() -> bool:
	# partita CPU contro CPU con le riprese: nessun pallone uscito sul fondo entra nella rete, nessuna scena al massimo
	var m := H.newMatch(11, 150.0, [false, false], H.mkTeam("A", 70.0, 21), H.mkTeam("B", 60.0, 33), "", {"riprese": true})
	var rete := true
	var nuovi := 0
	var fondo := 0
	var scena := 0.0
	var scena_max := 0.0
	var passi := 0
	while m.phase != "full" and passi < 60 * 60 * 12:
		m.step(DT)
		passi += 1
		if m.phase == "half":
			m.startSecondHalf()
		for e: Dictionary in m.events:
			if e.type == "palla_nuova":
				nuovi += 1
			elif e.type == "out" and e.kind != "throw":
				fondo += 1
		m.events.clear()
		var b := m.ball
		if m.phase == "restart" and b.owner == null and not m.raccattaHaPalla() and nella_rete(b.x, b.y, b.h):
			rete = false
		var v: R.Ball = m.pallaVecchia
		if v != null and (nella_rete(v.x, v.y, v.h) or not m.traPubblico(v.x, v.y) and absf(v.x) <= m.BB_MAX_X):
			rete = false
		if m.phase == "restart" and m.restart.scena != "":
			scena += DT
			scena_max = maxf(scena_max, scena)
		else:
			scena = 0.0
	check(rete, "nessun pallone fuori dentro la rete, pallone vecchio sempre tra il pubblico")
	check(scena_max < 8.0, "nessuna scena vicino al massimo (la più lunga %.1f s)" % scena_max)
	note("partita: %d uscite sul fondo, %d palloni nuovi, scena più lunga %.1f s" % [fondo, nuovi, scena_max])
	return done()
