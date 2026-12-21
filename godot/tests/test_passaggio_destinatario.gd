# Report di Luis 2026-12-19 (0.1.32 "Dove va Paris?", 0.1.33 "Il giocatore che si può inserire si disinteressa del
# pallone"): il passaggio era per un compagno (Kick.mira) ma sul pallone andava solo chi ci arrivava prima (un altro,
# da lontano) e il destinatario restava fermo o tornava al suo posto. Con le rifiniture va anche lui sul pallone
# (Chase.pm in ai.gd _computeChase).
extends "res://tests/test_base.gd"


# il compagno c passa per `per` verso (14, 16); un altro compagno sta più vicino alla fine della linea
func _scena(rif: bool) -> Array:
	var m := H.newMatch(5, 9999.0, [true, false], H.mkTeam("A", 70, 11, "4-4-2"), H.mkTeam("B", 60, 22), "",
		{"rifiniture": rif, "attacco": true})
	m.phase = "play"
	m.restart = null
	var c: R.Player = m.players[6]
	var per: R.Player = m.players[9]
	var altro: R.Player = m.players[7]
	H.wake(c, 0.0, 0.0)
	H.give(m, c)
	H.wake(per, -4.0, 10.0)
	H.wake(altro, 18.0, 22.0)
	for o: R.Player in m.team(1):
		H.wake(o, -20.0 + (o.i % 5) * 3.0, 40.0)
	for q: R.Player in m.team(0):
		if q != c and q != per and q != altro and q.pos != "P":
			H.wake(q, -25.0 + q.i, -30.0)
	m.computeLines()
	m.kick(c, {"type": "ground", "tx": 14.0, "ty": 16.0, "per": per})
	var t := 0.0
	while t < 0.3:
		m.step(DT)
		t += DT
	return [m, per, altro]


func test_il_destinatario_va_sul_pallone() -> bool:
	var r := _scena(true)
	var m: SimMatchScript = r[0]
	var per: R.Player = r[1]
	var ch: R.Chase = m.chase[0]
	check(ch != null and ch.p != per, "sul pallone va prima un altro compagno")
	check(ch != null and ch.pm == per, "il destinatario va anche lui sul pallone")
	# la sua meta è sulla strada del pallone, da (0, 0) verso (14, 16)
	var ux: float = 14.0 / C.hyp(14.0, 16.0)
	var uy: float = 16.0 / C.hyp(14.0, 16.0)
	var lato: float = absf(per.tx * uy - per.ty * ux)
	note("meta del destinatario (%.1f, %.1f), %.1f m dalla strada del pallone" % [per.tx, per.ty, lato])
	check(lato < 1.5, "meta sulla strada del pallone")
	# Luis 2026-12-21 (report "perché il giocatore non è andato sul pallone?"): il controllo passa subito a lui, così la
	# telecamera e il triangolo seguono chi corre sul pallone
	eq(m.ctrl[0], per, "il controllo passa subito al destinatario")
	m.dispose()
	var prima := _scena(false)
	var m0: SimMatchScript = prima[0]
	check(m0.chase[0] == null or m0.chase[0].pm == null, "senza rifiniture come prima")
	m0.dispose()
	return done()
