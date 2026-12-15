# Report di Luis 2026-12-15, "serie di rimpalli a centrocampo, rendono la situazione strana": due della CPU a 0,7 m
# si passavano il pallone per un terzo e lo fermava subito quello accanto, 4 volte in mezzo secondo. Con le rifiniture
# un passaggio con destinatario (Kick.mira) non lo fermano gli altri compagni nei primi MATE_PASS_T.
extends "res://tests/test_base.gd"


# chi controlla per primo il passaggio di c per lontano, con vicino un compagno a 0,7 m davanti sulla linea
func _primo(rif: bool) -> Array:
	var m := H.newMatch(5, 9999.0, [false, false], H.mkTeam("A", 70, 11, "4-4-2"), H.mkTeam("B", 60, 22), "",
		{"rifiniture": rif, "attacco": true})
	m.phase = "play"
	m.restart = null
	var c: R.Player = m.players[6]
	var vicino: R.Player = m.players[7]
	var lontano: R.Player = m.players[9]
	H.wake(c, 0.0, 0.0)
	H.give(m, c)
	H.wake(vicino, 0.5, 0.5)
	H.wake(lontano, 12.0, 8.0)
	for o: R.Player in m.team(1):
		H.wake(o, (o.i % 5 - 2) * 9.0, 30.0 + (o.i % 3))
	for q: R.Player in m.team(0):
		if q != c and q != vicino and q != lontano and q.pos != "P":
			H.wake(q, q.x, -30.0)
	m.computeLines()
	m.kick(c, {"type": "ground", "tx": lontano.x, "ty": lontano.y, "per": lontano})
	m.events.clear()
	var chi := ""
	var t := 0.0
	while t < 0.5 and chi == "":
		m.step(DT)
		t += DT
		for e: Dictionary in m.events:
			if e.type == "control" and chi == "":
				chi = "vicino" if e.p == vicino else ("lontano" if e.p == lontano else str(e.p.name))
		m.events.clear()
	var dist: float = C.hyp(m.ball.x, m.ball.y)
	m.dispose()
	return [chi, t, dist]


func test_il_compagno_accanto_non_ferma_il_passaggio_per_un_altro() -> bool:
	var r := _primo(true)
	check(r[0] != "vicino", "il compagno a 0,7 m lascia passare il passaggio (lo ha preso %s dopo %.2f s)" % [r[0], r[1]])
	check(float(r[2]) > 2.0, "il pallone si allontana (%.1f m)" % r[2])
	var prima := _primo(false)
	note("senza rifiniture (motore di prima): primo a prenderlo %s dopo %.2f s" % [prima[0], prima[1]])
	return done()
