# Passaggi della CPU e fuorigioco (Luis 2026-12-06, "ho notato spesso l'avversario in fuorigioco"): con le rifiniture
# la CPU non passa (né in profondità) a chi è già oltre la linea; senza, come prima.
extends "res://tests/test_base.gd"


# squadra 0 col pallone a centrocampo, un attaccante 6 m oltre la linea del fuorigioco e nessun altro compagno libero
func _scena(rif: bool) -> Array:
	var m := H.newMatch(3, 9999.0, [false, false], H.mkTeam("A", 70, 11, "4-4-2"), H.mkTeam("B", 60, 22), "",
		{"rifiniture": rif, "attacco": true})
	m.phase = "play"
	m.restart = null
	var c: R.Player = m.players[6]
	H.wake(c, 0.0, 0.0)
	H.give(m, c)
	# difesa avversaria alta a 20 m: penultimo difensore lì
	for o: R.Player in m.team(1):
		if o.pos == "P":
			H.wake(o, 0.0, 45.0)
		else:
			H.wake(o, (o.i % 5 - 2) * 9.0, 20.0 + (o.i % 3))
	var punta: R.Player = m.players[9]
	H.wake(punta, 2.0, 26.0) # oltre la linea
	for q: R.Player in m.team(0):
		if q != c and q != punta and q.pos != "P":
			H.wake(q, q.x, -30.0) # gli altri dietro e lontani
	m.computeLines()
	return [m, c, punta]


func test_niente_passaggi_a_chi_e_in_fuorigioco() -> bool:
	var s := _scena(true)
	var m: SimMatchScript = s[0]
	var volte := 0
	for k in 60:
		var o: Variant = m.passOptions(s[1])
		if o != null and o.m == s[2]:
			volte += 1
	eq(volte, 0, "con le rifiniture mai alla punta in fuorigioco (né filtrante)")
	m.dispose()
	# senza rifiniture il filtrante a lui c'era (motore di prima, confronti col JS)
	var s2 := _scena(false)
	var m2: SimMatchScript = s2[0]
	var prima := 0
	for k in 60:
		var o2: Variant = m2.passOptions(s2[1])
		if o2 != null and o2.m == s2[2]:
			prima += 1
	note("senza rifiniture: %d/60 alla punta in fuorigioco" % prima)
	m2.dispose()
	return done()


# chi era in fuorigioco al calcio del compagno lascia correre il pallone: non ci va e non lo tocca
func test_chi_e_in_fuorigioco_lascia_correre() -> bool:
	var s := _scena(true)
	var m: SimMatchScript = s[0]
	var c: R.Player = s[1]
	var punta: R.Player = s[2]
	# passaggio rasoterra della squadra 0 che arriva addosso alla punta in fuorigioco
	m.kick(c, {"type": "ground", "tx": punta.x, "ty": punta.y})
	check(m.ball.kick != null and m.ball.kick.off.has(punta), "la punta è segnata in fuorigioco al calcio")
	check(m.lasciaFuorigioco(punta), "la lascia correre")
	check(not m.lasciaFuorigioco(c), "chi calcia no")
	var fischi := 0
	var sua := false
	for k in 240:
		m.step(1.0 / 60.0)
		for e: Dictionary in m.events:
			if String(e.type) == "offside":
				fischi += 1
		m.events.clear()
		if m.ball.owner == punta:
			sua = true
		if m.phase != "play":
			break
	eq(fischi, 0, "niente fischio")
	check(not sua, "la punta non l'ha presa")
	m.dispose()
	# senza rifiniture come prima
	var s2 := _scena(false)
	var m2: SimMatchScript = s2[0]
	m2.kick(s2[1], {"type": "ground", "tx": s2[2].x, "ty": s2[2].y})
	check(not m2.lasciaFuorigioco(s2[2]), "senza rifiniture niente cambia")
	m2.dispose()
	return done()


# squadra 0 della persona col pallone, la punta 6 m oltre la linea e un compagno in regola a sinistra
func _scena_persona(rif: bool) -> Array:
	var m := H.newMatch(3, 9999.0, [true, false], H.mkTeam("A", 70, 11, "4-4-2"), H.mkTeam("B", 60, 22), "",
		{"rifiniture": rif, "attacco": true, "zone": true, "cervello": true})
	m.phase = "play"
	m.restart = null
	var s := _scena_su(m)
	var amico: R.Player = m.players[7]
	H.wake(amico, -14.0, 8.0) # in regola
	m.ctrl[0] = s[1]
	m.computeLines()
	return [m, s[1], s[2], amico]


func _scena_su(m: SimMatchScript) -> Array:
	var c: R.Player = m.players[6]
	H.wake(c, 0.0, 0.0)
	H.give(m, c)
	for o: R.Player in m.team(1):
		if o.pos == "P":
			H.wake(o, 0.0, 45.0)
		else:
			H.wake(o, (o.i % 5 - 2) * 9.0, 20.0 + (o.i % 3))
	var punta: R.Player = m.players[9]
	H.wake(punta, 2.0, 26.0)
	for q: R.Player in m.team(0):
		if q != c and q != punta and q.pos != "P":
			H.wake(q, q.x, -30.0)
	return [m, c, punta]


# Luis 2026-12-14, report "passaggio per Palumbo che si è disinteressato dell'azione quando avrebbe dovuto andare":
# il passaggio della persona nello spazio davanti alla punta in fuorigioco è per lei: ci va (e si fischia)
func test_passaggio_della_persona_alla_punta_in_fuorigioco_lei_ci_va() -> bool:
	var s := _scena_persona(true)
	var m: SimMatchScript = s[0]
	var punta: R.Player = s[2]
	H.wake(s[1], 4.5, 12.0) # tra due difensori: passaggio rasoterra
	H.give(m, s[1])
	H.wake(punta, 4.0, 26.0)
	m.computeLines()
	check(m.userKick(0, {"type": "auto", "tx": 4.0, "ty": 31.0, "curve": 0.0, "tratto": true}), "passaggio partito")
	note("tipo del passaggio: %s" % m.ball.kick.type)
	check(m.ball.kick.off.has(punta), "la punta è in fuorigioco al calcio")
	eq(m.ball.kick.mira, punta, "il passaggio è per la punta (la più vicina alla fine della linea)")
	check(not m.lasciaFuorigioco(punta), "quindi non lo lascia correre")
	var fischio := false
	for k in 300:
		m.step(1.0 / 60.0)
		for e: Dictionary in m.events:
			if String(e.type) == "offside":
				fischio = true
		m.events.clear()
		if m.phase != "play":
			break
	check(fischio, "ci è andata ed è fuorigioco")
	m.dispose()
	return done()


# Luis 2026-12-14, report "Palumbo nonostante sia in fuorigioco continua a correre in avanti": passaggio della persona a
# un altro compagno; la punta in fuorigioco al calcio non continua la corsa in avanti, rientra dietro la linea
func test_in_fuorigioco_col_passaggio_a_un_altro_rientra() -> bool:
	var s := _scena_persona(true)
	var m: SimMatchScript = s[0]
	var punta: R.Player = s[2]
	var amico: R.Player = s[3]
	check(m.userKick(0, {"type": "auto", "tx": amico.x, "ty": amico.y + 6.0, "curve": 0.0, "tratto": true}), "passaggio partito")
	check(m.ball.kick.off.has(punta), "la punta è in fuorigioco al calcio")
	eq(m.ball.kick.mira, amico, "il passaggio è per il compagno")
	var y0: float = punta.y
	var y_max: float = punta.y
	for k in 60:
		m.step(1.0 / 60.0)
		y_max = maxf(y_max, punta.y)
		if m.ball.owner != null:
			break
	check(y_max < y0 + 1.0, "non corre avanti (da %.1f al massimo %.1f)" % [y0, y_max])
	check(punta.ty < float(m.offLine[0]), "la meta è dietro la linea (%.1f, linea %.1f)" % [punta.ty, float(m.offLine[0])])
	m.dispose()
	return done()


# Luis 2026-12-14, report "il Campione era in fuorigioco ed è tornato indietro troppo": punta con Viene incontro 8 m
# oltre la linea, il pallone nostro molto indietro. Rientra sotto la linea di INCONTRO_DIETRO_RIF, non di 11 m
func test_viene_incontro_dal_fuorigioco_non_torna_troppo() -> bool:
	for rif: bool in [true, false]:
		var s := _scena_persona(rif)
		var m: SimMatchScript = s[0]
		var c: R.Player = s[1]
		var punta: R.Player = s[2]
		H.wake(c, 0.0, -15.0)
		H.give(m, c)
		punta.src["istr"] = {"movimento": "incontro"}
		punta.ruolo = "ATT"
		for o: R.Player in m.team(1):
			if o.pos != "P":
				H.wake(o, o.x, o.y - 13.0) # linea a ~7 m
		H.wake(punta, 2.0, 15.0)
		m.computeLines()
		for k in 6:
			m.step(1.0 / 60.0)
		var line: float = float(m.offLine[0])
		var giu: float = line - punta.ty
		if rif:
			check(giu <= m.INCONTRO_DIETRO_RIF + 0.5, "rientra di poco sotto la linea (%.1f m, linea %.1f)" % [giu, line])
			check(punta.ty < line, "ma sotto la linea")
		else:
			check(giu > m.INCONTRO_DIETRO_RIF + 0.5, "senza rifiniture più giù, come prima (%.1f m)" % giu)
		m.dispose()
	return done()
