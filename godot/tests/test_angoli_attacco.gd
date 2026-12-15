# Chi attacca sul nostro angolo con l'opzione "rifiniture" (sim/angoli.gd cornerOrder/cornerSpot; Luis 2026-12-15,
# report: "nel calcio d'angolo non ci sono i giocatori che colpiscono di testa, ne rimane solo 1... in area voglio i 2
# uomini più offensivi e i 2 migliori di testa. 4 persone in tutto"). Prima, finita la scena dell'angolo, tutti
# tornavano ai loro posti di squadra e col cross in volo correvano indietro.
extends "test_base.gd"

const ATTESA := 3.0 # secondi di partita col battitore pronto (la persona non ha ancora calciato)


func _angolo(sd: int) -> SimMatchScript:
	var m := H.newMatch(sd, 9999.0, [true, false], H.mkTeam("A", 60.0, sd * 7 + 1), H.mkTeam("B", 60.0, sd * 13 + 5), "", {"rifiniture": true})
	m.phase = "play"
	m.setRestart("corner", 0, C.HW, C.HL)
	m.events.clear()
	return m


func _in_area(m: SimMatchScript, tk: R.Player) -> Array:
	var out: Array = []
	for p: R.Player in m.players:
		if p.team == 0 and not p.off and p.pos != "P" and p != tk \
				and absf(p.x) < C.BOX_W / 2.0 and p.y > C.HL - C.BOX_D:
			out.append(p)
	return out


func _testa(p: R.Player) -> float:
	return p.st.tes + p.st.sv("ele")


func test_in_area_i_due_piu_offensivi_e_i_due_migliori_di_testa() -> bool:
	for sd in 4:
		var m := _angolo(sd + 1)
		var tk: R.Player = m.restart.taker
		var altri: Array = m.players.filter(func(p: R.Player) -> bool: return p.team == 0 and p.pos != "P" and p != tk)
		var ord: Array = m.cornerOrder(altri)
		# i primi due sono i più offensivi (attaccanti prima dei centrocampisti)
		for k in 2:
			for q: R.Player in ord.slice(2):
				check("ACD".find(ord[k].pos) <= "ACD".find(q.pos), "seme %d: %s (%s) prima di %s (%s)" % [sd, ord[k].name, ord[k].pos, q.name, q.pos])
		# gli altri due in area sono i migliori di testa tra i rimasti
		for k in [2, 3]:
			for q: R.Player in ord.slice(4):
				check(_testa(ord[k]) >= _testa(q), "seme %d: %s di testa peggio di %s" % [sd, ord[k].name, q.name])
		for i in int(ATTESA / DT):
			m.step(DT)
		eq(m.phase, "restart", "seme %d: l'angolo aspetta il dito" % sd)
		var area := _in_area(m, tk)
		eq(area.size(), 4, "seme %d: in area dopo %.0f s di attesa" % [sd, ATTESA])
		for k in 4:
			check(area.has(ord[k]), "seme %d: %s non è in area" % [sd, ord[k].name])
	return done()


func test_col_cross_in_volo_restano_in_area() -> bool:
	for sd in 4:
		var m := _angolo(sd + 11)
		var tk: R.Player = m.restart.taker
		for i in int(1.5 / DT):
			m.step(DT)
		m.kick(tk, {"type": "loft", "tx": 0.0, "ty": C.HL - 8.0})
		var minimo := 99
		for i in int(0.9 / DT):
			m.step(DT)
			if m.phase != "play" or m.ball.kick == null:
				break
			minimo = mini(minimo, _in_area(m, tk).size())
		check(minimo >= 4, "seme %d: col cross in volo in area ne restano %d" % [sd, minimo])
	return done()
