# Distanza sulle riprese avversarie anche per strada (sim/ai.gd distanzaRipresa, opzione "rifiniture"; Luis
# 2026-12-15, report: "il Campione sta andando a prendere la palla ma sulle punizioni ci deve essere la distanza").
# Prima la meta era fuori dal cerchio intorno al pallone, ma chi stava dall'altra parte ci passava in mezzo.
extends "test_base.gd"

const RR := 8.5


func test_chi_passerebbe_sul_pallone_gira_intorno() -> bool:
	var m := H.newMatch(1, 9999.0, [true, false], H.mkTeam("A", 60.0, 1), H.mkTeam("B", 60.0, 2), "", {"rifiniture": true})
	m.phase = "play"
	m.setRestart("freekick", 1, 2.0, 5.0)
	var r: R.Restart = m.restart
	var p: R.Player = m.players[9]
	p.x = r.x
	p.y = r.y - 14.0
	p.tx = r.x + 0.5
	p.ty = r.y + 14.0
	m.distanzaRipresa(p, r, RR)
	var d: float = C.hyp(p.tx - r.x, p.ty - r.y)
	check(d >= RR, "la meta della strada è fuori dal cerchio: %.1f m" % d)
	check(absf(p.tx - r.x) > RR * 0.7, "gira di lato: x %.1f (pallone %.1f)" % [p.tx, r.x])
	# chi è già dentro esce dritto via dal pallone
	p.x = r.x + 2.0
	p.y = r.y - 1.0
	p.tx = r.x + 20.0
	p.ty = r.y + 20.0
	m.distanzaRipresa(p, r, RR)
	check(C.hyp(p.tx - r.x, p.ty - r.y) >= RR and p.tx > r.x and p.ty < r.y, "esce dal suo lato: (%.1f, %.1f)" % [p.tx, p.ty])
	# chi passa lontano non cambia strada
	p.x = r.x + 15.0
	p.y = r.y - 10.0
	p.tx = r.x + 15.0
	p.ty = r.y + 10.0
	m.distanzaRipresa(p, r, RR)
	near(p.tx, r.x + 15.0, 1e-6, "strada lontana: x")
	near(p.ty, r.y + 10.0, 1e-6, "strada lontana: y")
	return done()


# punizioni della CPU in partite vere: chi parte fuori dal cerchio non ci entra mentre si aspetta il calcio
func test_nelle_punizioni_nessuno_entra_nel_cerchio() -> bool:
	var peggio := 99.0
	for sd in 12:
		var m := H.newMatch(sd + 1, 9999.0, [true, false], H.mkTeam("A", 60.0, sd * 7 + 1), H.mkTeam("B", 60.0, sd * 13 + 5), "", {"rifiniture": true})
		m.phase = "play"
		m.setRestart("freekick", 1, -6.0 + sd, 4.0 - sd * 1.5)
		var r: R.Restart = m.restart
		var fuori := {}
		for p: R.Player in m.players:
			if p.team == 0 and not p.off and p.wall == null and C.hyp(p.x - r.x, p.y - r.y) >= RR:
				fuori[p.i] = true
		while m.phase == "restart":
			m.step(DT)
			if m.phase != "restart":
				break
			for p: R.Player in m.players:
				if fuori.has(p.i) and p.team == 0:
					peggio = minf(peggio, C.hyp(p.x - r.x, p.y - r.y))
	check(peggio > RR - 1.0, "un nostro giocatore è passato a %.1f m dal pallone" % peggio)
	note("distanza minima dal pallone: %.1f m" % peggio)
	return done()


# Report di Luis 2026-12-17 (0.1.32, "il portiere stava andando addosso al mio giocatore che stava battendo la
# punizione"): sulle nostre riprese il portiere andava sempre a 9 m dalla porta, al centro, anche con la punizione
# proprio lì. Con le rifiniture resta ad almeno GK_RIPRESA_M dal pallone, verso la porta.
func test_portiere_non_va_addosso_a_chi_batte_la_punizione() -> bool:
	var m := H.newMatch(1, 9999.0, [true, false], H.mkTeam("A", 60.0, 1), H.mkTeam("B", 60.0, 2), "", {"rifiniture": true})
	m.phase = "play"
	m.setRestart("freekick", 0, 0.5, -40.2)
	var gk: R.Player = m.players[0]
	check(gk.pos == "P" and gk.team == 0, "il portiere della squadra che batte")
	m.gkAI(gk)
	var r: R.Restart = m.restart
	var d: float = C.hyp(gk.tx - r.x, gk.ty - r.y)
	note("meta del portiere (%.1f, %.1f), %.1f m dal pallone" % [gk.tx, gk.ty, d])
	check(d >= 4.9, "lontano dal pallone")
	check(gk.ty < r.y and gk.ty > -50.0, "tra il pallone e la porta")
	# punizione lontana: il solito posto a 9 m dalla porta
	m.setRestart("freekick", 0, 10.0, -10.0)
	m.gkAI(gk)
	near(gk.tx, 0.0, 1e-6, "lontano: al centro")
	near(gk.ty, -41.0, 1e-6, "lontano: a 9 m dalla porta")
	return done()
