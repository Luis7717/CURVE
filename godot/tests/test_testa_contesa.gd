# Salto conteso del colpo di testa (sim/testa.gd, kind "def" e "pass", Luis 2026-11-24): fermatempo in difesa sui
# palloni alti avversari e sui nostri passaggi alti, solo con un avversario attaccato e se il nostro vince il salto
# (deciso prima col seme); senza linea, o col salto perso, colpisce l'avversario. Senza avversario attaccato tutto come
# prima: il lancio sulla fascia si controlla e si corre.
extends "test_base.gd"


## cross della CPU (squadra 1, attacca verso −y) dalla destra verso il suo n. 10 al limite della nostra area, col nostro
## difensore attaccato. Ritorna [m, nostro difensore, attaccante avversario]
func cross_cpu(sd: int, mio_tes: float = 90.0, suo_tes: float = 40.0, testa: bool = true) -> Array:
	var m := H.scene(sd, [true, false])
	m.headCtl = testa
	var att: R.Player = m.team(1)[9]
	var cr: R.Player = m.team(1)[7]
	var d: R.Player = m.team(0)[3]
	H.wake(att, 1.0, -(C.HL - 10.0))
	H.wake(cr, -24.0, -(C.HL - 12.0))
	H.wake(d, 1.8, -(C.HL - 10.6))
	d.st.tes = mio_tes
	att.st.tes = suo_tes
	H.give(m, cr)
	m.ctrl[0] = d
	m.kick(cr, {"type": "loft", "tx": att.x - 1.5, "ty": att.y - 1.0})
	m.events.clear()
	return [m, d, att]


## nostro lancio alto (squadra 0) dal centrocampo al n. 10 a 30 m dalla porta; `marcato` = difensore attaccato a lui.
## Ritorna [m, ricevitore, difensore]
func lancio(sd: int, marcato: bool, mio_tes: float = 90.0, suo_tes: float = 40.0, x: float = -6.0, y: float = 20.0) -> Array:
	var m := H.scene(sd, [true, false])
	m.headCtl = true
	var pas: R.Player = m.team(0)[6]
	var rc: R.Player = m.team(0)[9]
	var df: R.Player = m.team(1)[3]
	H.wake(pas, x - 4.0, y - 24.0)
	H.wake(rc, x, y)
	if marcato:
		H.wake(df, x + 0.9, y + 0.9)
	else:
		H.wake(df, x + 16.0, y + 12.0)
	rc.st.tes = mio_tes
	df.st.tes = suo_tes
	H.give(m, pas)
	m.ctrl[0] = pas
	m.kick(pas, {"type": "loft", "tx": x, "ty": y + 1.5})
	m.events.clear()
	return [m, rc, df]


## passi finché non succede uno degli eventi `tipi` (al massimo `sec` s); ritorna l'evento o null
func fino_a(m: SimMatchScript, tipi: Array, sec: float) -> Variant:
	for i in int(sec * 60.0):
		m.step(DT)
		for e: Dictionary in m.events:
			if e.type in tipi:
				m.events.clear()
				return e
		m.events.clear()
	return null


func test_difesa_salto_vinto_apre_il_fermatempo() -> bool:
	var aperti := 0
	for sd in range(1, 9):
		var a := cross_cpu(sd)
		var m: SimMatchScript = a[0]
		var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
		if e == null or e.type != "head_win":
			continue
		aperti += 1
		eq(e.kind, "def", "seme %d: fermatempo in difesa" % sd)
		eq(e.p, a[1], "seme %d: colpisce il nostro difensore" % sd)
		eq(e.o, a[2], "seme %d: contro l'attaccante attaccato" % sd)
		check(m.headFor(0), "seme %d: si aspetta la linea" % sd)
		eq(m.ctrl[0], a[1], "seme %d: comanda il difensore" % sd)
		check(not m.headCanShoot(), "seme %d: in difesa niente tiro" % sd)
		check(m.headLeft() >= m.HEAD_WIN_MIN and m.headLeft() <= m.HEAD_WIN_T, "seme %d: colpo tra poco (%s s)" % [sd, m.headLeft()])
	check(aperti >= 5, "difensore più bravo di testa: fermatempo in %d casi su 8" % aperti)
	return done()


func test_difesa_linea_e_un_passaggio_di_testa() -> bool:
	var colpi := 0
	for sd in range(1, 9):
		var a := cross_cpu(sd)
		var m: SimMatchScript = a[0]
		var q: R.Player = m.team(0)[6]
		H.wake(q, -12.0, -(C.HL - 30.0))
		var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
		if e == null or e.type != "head_win":
			continue
		# anche una linea "in porta" in difesa diventa un passaggio: qui verso il compagno
		check(m.userHeader(0, {"goal": true, "tx": 0.0, "th": 1.0}), "seme %d: linea accettata" % sd)
		check(not m.headWin.goal, "seme %d: la linea in porta in difesa non è un tiro" % sd)
		m.headWin.ax = q.x
		m.headWin.ay = q.y
		var k: Variant = fino_a(m, ["kick"], 2.0)
		if not check(k != null, "seme %d: colpo partito" % sd):
			continue
		colpi += 1
		eq(k.p, a[1], "seme %d: colpisce il nostro difensore" % sd)
		check(k.get("guidato", false) and k.get("sponda", false) and k.get("difesa", false), "seme %d: passaggio di testa guidato in difesa" % sd)
		check(m.ball.shot == null and m.ball.kick != null and m.ball.kick.team == 0, "seme %d: pallone nostro, non un tiro" % sd)
		var b := m.ball
		var cosa: float = (b.vx * (q.x - b.x) + b.vy * (q.y - b.y)) / (C.hyp(b.vx, b.vy) * C.hyp(q.x - b.x, q.y - b.y))
		check(cosa > 0.85, "seme %d: verso il compagno (coseno %.2f)" % [sd, cosa])
	check(colpi >= 5, "passaggi di testa in difesa: %d su 8" % colpi)
	return done()


# Luis 2026-11-24: senza linea entro i 3 s il colpo lo vince l'avversario che se lo contendeva
func test_difesa_senza_linea_colpisce_l_avversario() -> bool:
	var ceduti := 0
	for sd in range(1, 9):
		var a := cross_cpu(sd)
		var m: SimMatchScript = a[0]
		var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
		if e == null or e.type != "head_win":
			continue
		m.headExpire() # i 3 s veri finiti senza linea (lo fa il gioco)
		check(m.headWin == null and m.headGive != null, "seme %d: salto passato all'avversario" % sd)
		var evs := H.run(m, 2.0)
		check(not hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == a[1]), "seme %d: il nostro difensore non colpisce" % sd)
		check(not hasEvent(evs, "control", func(x: Dictionary) -> bool: return x.p == a[1]), "seme %d: né controlla" % sd)
		if hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == a[2] and x.kind in ["header", "volley"]):
			ceduti += 1
	check(ceduti >= 4, "l'attaccante colpisce di testa in %d casi" % ceduti)
	return done()


func test_difesa_salto_perso_niente_fermatempo() -> bool:
	var persi := 0
	for sd in range(1, 9):
		var a := cross_cpu(sd, 20.0, 99.0)
		var m: SimMatchScript = a[0]
		var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
		if e == null or e.type != "head_give":
			continue
		persi += 1
		check(not m.headFor(0), "seme %d: nessun fermatempo" % sd)
		var evs := H.run(m, 2.0)
		check(not hasEvent(evs, "head_win"), "seme %d: e non si apre dopo" % sd)
		check(not hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == a[1]), "seme %d: il nostro non colpisce" % sd)
	check(persi >= 5, "difensore scarso di testa: salto perso in %d casi su 8" % persi)
	return done()


func test_difesa_senza_opzione_come_prima() -> bool:
	for sd in range(1, 5):
		var a := cross_cpu(sd, 90.0, 40.0, false)
		var evs := H.run(a[0], 3.0)
		check(not hasEvent(evs, "head_win") and not hasEvent(evs, "head_give") and not hasEvent(evs, "aerial_pre"), "seme %d: senza opzione niente salto conteso" % sd)
	return done()


func test_passaggio_alto_con_difensore_attaccato() -> bool:
	var aperti := 0
	for sd in range(1, 9):
		var a := lancio(sd, true)
		var m: SimMatchScript = a[0]
		var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
		if e == null or e.type != "head_win":
			continue
		aperti += 1
		eq(e.kind, "pass", "seme %d: fermatempo sul passaggio" % sd)
		eq(e.p, a[1], "seme %d: colpisce il ricevitore" % sd)
		eq(e.o, a[2], "seme %d: contro il difensore attaccato" % sd)
		check(not m.headCanShoot(), "seme %d: a 30 m dalla porta niente tiro" % sd)
		var q: R.Player = m.team(0)[10]
		H.wake(q, 6.0, 30.0)
		m.userHeader(0, {"goal": false, "tx": q.x, "ty": q.y})
		var k: Variant = fino_a(m, ["kick"], 2.0)
		check(k != null and k.p == a[1] and k.get("sponda", false), "seme %d: sponda di testa del ricevitore" % sd)
	check(aperti >= 5, "passaggio alto conteso: fermatempo in %d casi su 8" % aperti)
	return done()


func test_passaggio_alto_senza_linea_colpisce_il_difensore() -> bool:
	var ceduti := 0
	for sd in range(1, 9):
		var a := lancio(sd, true)
		var m: SimMatchScript = a[0]
		var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
		if e == null or e.type != "head_win":
			continue
		m.headExpire()
		var evs := H.run(m, 2.0)
		check(not hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == a[1]), "seme %d: il ricevitore non colpisce" % sd)
		check(not hasEvent(evs, "control", func(x: Dictionary) -> bool: return x.p == a[1]), "seme %d: né controlla" % sd)
		if hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == a[2] and x.kind == "header"):
			ceduti += 1
	check(ceduti >= 4, "il difensore colpisce di testa in %d casi" % ceduti)
	return done()


# il salto conteso è un momento speciale: sul nostro passaggio solo oltre HEAD_PASS_ZONE nella metà avversaria
# (a centrocampo resta automatico come prima, niente fermatempo e niente esito deciso prima)
func test_passaggio_conteso_a_centrocampo_resta_automatico() -> bool:
	for sd in range(1, 7):
		var a := lancio(sd, true, 90.0, 40.0, -6.0, 4.0)
		var evs := H.run(a[0], 3.0)
		check(not hasEvent(evs, "head_win") and not hasEvent(evs, "head_give") and not hasEvent(evs, "aerial_pre"), "seme %d: a centrocampo niente salto conteso" % sd)
	return done()


# Luis 2026-11-24: lancio alto sulla fascia a un compagno senza difensore attaccato = controllo e corsa, non testa
func test_lancio_sulla_fascia_senza_difensore_si_controlla() -> bool:
	var controllati := 0
	for sd in range(1, 9):
		var a := lancio(sd, false, 90.0, 40.0, -25.0, 24.0)
		var m: SimMatchScript = a[0]
		var evs := H.run(m, 4.0)
		check(not hasEvent(evs, "head_win") and not hasEvent(evs, "head_give"), "seme %d: niente salto conteso" % sd)
		if hasEvent(evs, "control", func(x: Dictionary) -> bool: return x.p == a[1]):
			controllati += 1
		check(not hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == a[1] and x.kind == "header"), "seme %d: nessun colpo di testa" % sd)
	check(controllati >= 6, "lancio controllato dal compagno in %d casi su 8" % controllati)
	return done()


func test_cross_in_area_resta_come_prima() -> bool:
	# il cross in area del nostro attaccante, anche marcato, apre il fermatempo di sempre (kind "att", si può tirare)
	var m := H.scene(3, [true, false])
	m.headCtl = true
	var p: R.Player = m.team(0)[9]
	var k: R.Player = m.team(0)[7]
	H.wake(p, 1.0, C.HL - 9.0)
	H.wake(k, 24.0, C.HL - 12.0)
	H.wake(m.team(1)[3], 1.6, C.HL - 8.4)
	H.give(m, k)
	m.ctrl[0] = k
	m.kick(k, {"type": "loft", "tx": p.x - 1.5, "ty": p.y + 1.0})
	m.events.clear()
	var e: Variant = fino_a(m, ["head_win", "head_give"], 3.0)
	check(e != null and e.type == "head_win" and e.get("kind", "att") == "att", "fermatempo del cross come prima")
	check(m.headCanShoot(), "dal cross si tira")
	return done()


func test_frequenza_in_partita() -> bool:
	var tot := {"def": 0, "pass": 0, "att": 0, "give": 0}
	var conta := func(m: SimMatchScript) -> void:
		for e: Dictionary in m.events:
			if e.type == "head_win" and e.team == 0:
				tot[String(e.get("kind", "att"))] += 1
			elif e.type == "head_give" and e.team == 0:
				tot.give += 1
	# 9 partite (prima 3): è raro, 0-2 a partita, e cambia molto da seme a seme (2026-12-11, stanchezza sulle statistiche)
	for sd in range(1, 10):
		var res := H.playMatch({"seed": sd, "mode": "bot", "halfLen": 150.0, "testa": true, "extra": {"rifiniture": true, "attacco": true}}, conta)
		res.m.dispose()
	note("9 partite da 2×150 s: fermatempi in difesa %d, sui passaggi %d, cross %d, salti ceduti all'avversario %d" % [tot.def, tot.pass, tot.att, tot.give])
	check(tot.def + tot.pass >= 1, "il salto conteso capita (%d)" % (tot.def + tot.pass))
	check(tot.def + tot.pass <= 9 * 8, "ma è un momento speciale, non continuo (%d in 9 partite)" % (tot.def + tot.pass))
	return done()


# Luis 2026-11-24: "passaggio alto filtrante che supera la difesa e va sul mio attaccante: mi dà solo il colpo di testa,
# quando in realtà l'attaccante la riceverebbe, la controllerebbe e andrebbe avanti". Lancio dritto dal centro verso la
# porta = filtrante: niente fermatempo del colpo di testa, l'attaccante lo controlla. Il cross resta come prima.
func test_filtrante_dritto_si_controlla_non_testa() -> bool:
	var aperti_prima := 0
	var controllati := 0
	var colpi := 0
	for sd in range(1, 11):
		var m := H.scene(sd, [true, false])
		m.headCtl = true
		var pas: R.Player = m.team(0)[6]
		var rc: R.Player = m.team(0)[9]
		H.wake(pas, 0.0, C.HL - 40.0)
		H.wake(rc, 1.0, C.HL - 13.0)
		H.wake(m.team(1)[3], 14.0, C.HL - 20.0) # nessun difensore attaccato
		H.give(m, pas)
		m.ctrl[0] = pas
		m.kick(pas, {"type": "loft", "tx": rc.x, "ty": rc.y + 4.0})
		m.events.clear()
		var evs: Array = []
		var visto := false
		for i in 240:
			if not visto and m.ball.owner == null and m.ball.kick != null:
				var w := m.headFind(0)
				if w != null:
					visto = true
					aperti_prima += 1 # col codice di prima qui si apriva il colpo di testa verso la porta
					check(not m.headCross(m.ball.kick, w.x, w.y), "seme %d: lancio dritto dal centro = filtrante" % sd)
			m.step(DT)
			evs.append_array(m.events)
			m.events.clear()
		check(not hasEvent(evs, "head_win"), "seme %d: niente fermatempo del colpo di testa" % sd)
		if hasEvent(evs, "control", func(x: Dictionary) -> bool: return x.p == rc):
			controllati += 1
		if hasEvent(evs, "kick", func(x: Dictionary) -> bool: return x.p == rc and x.kind == "header"):
			colpi += 1
	note("filtranti dritti: colpo di testa possibile prima %d/10, controllati ora %d/10, colpi di testa %d" % [aperti_prima, controllati, colpi])
	check(aperti_prima >= 5, "la prova riproduce il caso (pallone ad altezza di testa vicino alla porta: %d/10)" % aperti_prima)
	check(controllati >= 7, "l'attaccante controlla il filtrante (%d/10)" % controllati)
	eq(colpi, 0, "nessun colpo di testa automatico verso la porta")
	return done()


func test_cross_o_filtrante_dalla_provenienza() -> bool:
	var m := H.scene(1, [true, false])
	var k := R.Kick.make(0, m.team(0)[7], "loft")
	var porta_y: float = C.HL - 10.0
	k.x0 = 0.0
	k.y0 = C.HL - 40.0
	check(not m.headCross(k, 1.0, porta_y), "dal centro dritto verso la porta: filtrante")
	k.x0 = 22.0
	check(m.headCross(k, 1.0, porta_y), "dalla fascia: cross")
	k.x0 = 10.0
	k.y0 = C.HL - 16.0
	check(m.headCross(k, -2.0, porta_y), "di traverso dentro l'area: cross")
	k.x0 = 0.0
	k.y0 = C.HL - 40.0
	k.rs = "freekick"
	check(m.headCross(k, 1.0, porta_y), "da punizione: cross")
	k.rs = "corner"
	check(m.headCross(k, 1.0, porta_y), "da calcio d'angolo: cross")
	return done()


# rinvio alto del portiere avversario (Luis 2026-12-08, "quando il portiere avversario rinvia non posso mai
# intervenire... se rinvia alto e il mio giocatore è in traiettoria si avvii il timer per il colpo di testa"):
# fermatempo anche a centrocampo e senza avversario attaccato. marcato = un avversario attaccato al nostro
func rinvio(sd: int, marcato: bool, testa: bool = true) -> Array:
	var m := H.scene(sd, [true, false])
	m.headCtl = testa
	var g: R.Player = m.gk(1)
	var mio: R.Player = m.team(0)[6]
	var av: R.Player = m.team(1)[9]
	H.wake(g, 0.0, C.HL - 8.0)
	H.wake(mio, 3.0, 4.0)
	H.wake(av, 3.9 if marcato else 20.0, 4.9 if marcato else -10.0)
	for o: R.Player in m.team(1):
		if o != g and o != av:
			H.wake(o, o.x, maxf(o.y, 25.0)) # gli altri lontani dal punto
	for q: R.Player in m.team(0):
		if q != mio and q.pos != "P":
			H.wake(q, q.x, minf(q.y, -18.0))
	H.give(m, g)
	m.ctrl[0] = mio
	m.kick(g, {"type": "loft", "tx": mio.x, "ty": mio.y})
	m.events.clear()
	return [m, mio, av]


func test_rinvio_del_portiere_apre_il_colpo_di_testa_anche_a_centrocampo() -> bool:
	var aperti := 0
	for sd in range(1, 7):
		var a := rinvio(sd, false)
		var m: SimMatchScript = a[0]
		var e: Variant = fino_a(m, ["head_win", "head_give"], 4.0)
		if e == null or e.type != "head_win":
			continue
		aperti += 1
		eq(e.p, a[1], "seme %d: colpisce il nostro sulla traiettoria" % sd)
		eq(e.kind, "def", "seme %d: respinta" % sd)
		check(e.o == null, "seme %d: nessun avversario attaccato" % sd)
		check(m.headFor(0), "seme %d: si aspetta la linea" % sd)
		check(m.userHeader(0, {"tx": 0.0, "ty": 25.0}), "seme %d: linea = colpo di testa in avanti" % sd)
		var k: Variant = fino_a(m, ["kick"], 3.0)
		check(k != null and k.p == a[1] and k.kind == "header", "seme %d: colpo di testa del nostro" % sd)
	eq(aperti, 6, "fermatempo a ogni rinvio verso di lui")
	# senza linea: pallone perso (come nel cross), non lo prende l'avversario lontano
	var b := rinvio(3, false)
	var mb: SimMatchScript = b[0]
	fino_a(mb, ["head_win"], 4.0)
	mb.headExpire()
	check(mb.headWin == null or mb.headWin.lost, "senza linea il pallone è perso")
	# col salto conteso resta il sorteggio di prima
	var aperti_marcato := 0
	var ceduti := 0
	for sd in range(1, 9):
		var c := rinvio(sd, true)
		var e2: Variant = fino_a(c[0], ["head_win", "head_give"], 4.0)
		if e2 != null and e2.type == "head_win":
			aperti_marcato += 1
			check(e2.o == null or e2.o == c[2], "seme %d: se c'è salto conteso è contro l'avversario attaccato" % sd)
		elif e2 != null:
			ceduti += 1
	check(aperti_marcato + ceduti >= 6 and aperti_marcato > 0, "marcato: fermatempo o salto perso (%d aperti, %d persi)" % [aperti_marcato, ceduti])
	# senza colpo di testa controllato (confronti col JS) niente
	var d := rinvio(1, false, false)
	eq(fino_a(d[0], ["head_win", "head_give"], 4.0), null, "senza opzione testa come prima")
	return done()


# rinvio (Luis 2026-12-14, report: "fai che il rallenty del colpo di testa si avvii poco prima del colpo così che posso
# passarla a un giocatore"): il colpo è prenotato subito (il nostro corre sul punto, tempo normale), il fermatempo si
# apre quando al colpo mancano HEAD_RINVIO_FERMA s, non 1,6 s prima
func test_rinvio_fermatempo_poco_prima_del_colpo() -> bool:
	var aperti := 0
	for sd in range(1, 7):
		var a := rinvio(sd, false)
		var m: SimMatchScript = a[0]
		var prenotato := false
		var e: Variant = null
		for i in 240:
			m.step(DT)
			if m.headPre != null:
				prenotato = true
				check(not m.headFor(0), "seme %d: prenotato, niente fermatempo ancora" % sd)
			for ev: Dictionary in m.events:
				if ev.type == "head_win":
					e = ev
			m.events.clear()
			if e != null:
				break
		if e == null:
			continue
		aperti += 1
		check(prenotato, "seme %d: prima prenotato" % sd)
		check(float(e.t) <= m.HEAD_RINVIO_FERMA + 0.02, "seme %d: si apre a %.2f s dal colpo" % [sd, float(e.t)])
		check(a[1].tx == m.headWin.x and a[1].ty == m.headWin.y, "seme %d: intanto corre sul punto" % sd)
	eq(aperti, 6, "fermatempo a ogni rinvio")
	return done()


## lancio lungo della CPU verso la nostra area che detectShot segna come "tiro" (per il portiere, parata.gd paraLancio):
## [m, nostro difensore, attaccante]. Il difensore sta sulla traiettoria dove il pallone scende a ~2 m (dal primo giro
## a vuoto, stesso seme: nella scena nessuno si muove), l'attaccante dove cade
func lancio_su_difensore(sd: int, rif: bool, punto: Variant) -> Array:
	var m := H.scene(sd, [true, false])
	m.rifiniture = rif
	var att: R.Player = m.team(1)[9]
	var cr: R.Player = m.team(1)[7]
	var d: R.Player = m.team(0)[3]
	H.wake(cr, 15.0, -24.0)
	H.wake(att, 4.0, -42.0)
	H.wake(d, punto.x if punto != null else 25.0, punto.y if punto != null else 0.0)
	H.give(m, cr)
	m.ctrl[0] = m.team(0)[5]
	m.kick(cr, {"type": "loft", "tx": 4.0, "ty": -42.0})
	m.events.clear()
	return [m, d, att]


# Luis 2026-12-17 (report: "Perché il mio difensore non è andato di testa?"): il lancio cadeva sul difensore a 0,8 m
# ma, segnato come tiro per il portiere, nessuno poteva colpirlo di testa e l'attaccante l'ha stoppato sotto di lui
func test_lancio_segnato_come_tiro_il_difensore_lo_respinge_di_testa() -> bool:
	var a := lancio_su_difensore(4, true, null)
	var m0: SimMatchScript = a[0]
	var punto: Variant = null
	var segnato := false
	for i in 240:
		m0.step(DT)
		m0.events.clear()
		if m0.ball.shot != null:
			segnato = true
		if punto == null and m0.ball.vh < 0.0 and m0.ball.h < 2.2 and m0.ball.h > 1.6:
			punto = Vector2(m0.ball.x, m0.ball.y)
		if m0.ball.owner != null:
			break
	check(segnato, "il lancio è segnato come tiro (per il portiere)")
	check(punto != null, "il pallone scende sotto i 2,2 m")
	if punto == null:
		return done()
	for rif: bool in [true, false]:
		var b := lancio_su_difensore(4, rif, punto)
		var m: SimMatchScript = b[0]
		var chi: R.Player = null
		var come := ""
		for i in 240:
			m.step(DT)
			for e: Dictionary in m.events:
				if chi == null and (e.type == "kick" or e.type == "control"):
					chi = e.p
					come = String(e.get("kind", e.type))
			m.events.clear()
			if chi != null:
				break
		if rif:
			check(chi == b[1], "il difensore tocca per primo (%s)" % (chi.name if chi != null else "nessuno"))
			check(come in ["clear", "header"], "di testa (%s)" % come)
		else:
			check(not (chi == b[1] and come in ["clear", "header"]), "senza rifiniture come prima: niente testa del difensore (%s %s)" % [chi.name if chi != null else "nessuno", come])
	return done()


# Report di Luis 2026-12-19 (0.1.33, "Colpo di testa ma nel frattempo sono cambiate le posizioni dei giocatori. Non lo
# avevamo corretto facendo che si attivava poco prima del colpo?"): era corretto solo sul rinvio del portiere. Con le
# rifiniture anche il salto conteso sui lanci e sui cross ("def", "pass") è prima prenotato e il fermatempo si apre a
# HEAD_RINVIO_FERMA dal colpo
func test_salto_conteso_fermatempo_poco_prima_del_colpo() -> bool:
	var aperti := 0
	for sd in range(1, 9):
		var a := cross_cpu(sd)
		var m: SimMatchScript = a[0]
		m.rifiniture = true
		var prenotato := false
		var e: Variant = null
		for i in 240:
			m.step(DT)
			if m.headPre != null:
				prenotato = true
			for ev: Dictionary in m.events:
				if ev.type == "head_win" or ev.type == "head_give":
					e = ev
			m.events.clear()
			if e != null:
				break
		if e == null or e.type != "head_win":
			continue
		aperti += 1
		check(prenotato, "seme %d: prima prenotato" % sd)
		check(float(e.t) <= m.HEAD_RINVIO_FERMA + 0.02, "seme %d: si apre a %.2f s dal colpo" % [sd, float(e.t)])
	check(aperti >= 5, "fermatempo in %d casi su 8" % aperti)
	return done()


## Luis 2026-12-22, report della 0.1.36 "Fuori? È una follia.": colpo di testa disegnato da 9 m con Colpo di testa ~55
## e avversario attaccato sbagliava di ~9,4° (σ). Col gioco (rifiniture) l'errore è un terzo più piccolo
func test_colpo_di_testa_disegnato_piu_preciso_col_gioco() -> bool:
	var m := H.newMatch(1, 9999.0, [true, false], H.mkTeam("A", 65.0, 3), H.mkTeam("B", 65.0, 5), "", {"testa": true, "rifiniture": true})
	var con := m.headSig(55.0, true, 1.3)
	near(con, (4.0 + 45.0 * 0.09) * 1.3 * 0.6, 1e-6, "errore col gioco (%.2f°)" % con)
	check(con < 6.5, "sotto 6,5° (era 9,4°)")
	var senza := H.newMatch(1, 9999.0, [true, false], H.mkTeam("A", 65.0, 3), H.mkTeam("B", 65.0, 5), "", {"testa": true})
	near(senza.headSig(55.0, true, 1.3), (4.0 + 45.0 * 0.09) * 1.3 * 0.9, 1e-6, "senza rifiniture come prima")
	return done()
