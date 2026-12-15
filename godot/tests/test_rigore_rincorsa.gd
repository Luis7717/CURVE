# Rigore con "rifiniture" (Luis 2026-12-02: "nel rigore i giocatori avversari entrano in area di rigore e si mettono
# davanti alla porta", "nel rigore metti la rincorsa"): finché non si calcia nessuno (portieri a parte) entra in area
# né si avvicina al dischetto; il rigorista aspetta qualche metro indietro, prende la rincorsa e calcia dal pallone.
# Senza l'opzione tutto come prima (rigorista attaccato al pallone).
extends "test_base.gd"


# rigore della squadra 0 (CPU contro CPU): {dentro (giocatori di movimento in area prima del calcio), dist0 (rigorista
# dal pallone all'inizio), corsa (m percorsi dal rigorista prima del calcio), tiro (calcio partito)}
static func rigore(seme: int, rif: bool) -> Dictionary:
	var m := H.scene(seme, [false, false])
	m.rifiniture = rif
	m.setRestart("penalty", 0, 0.0, 0.0)
	var tk: R.Player = m.restart.taker
	var b := m.ball
	var dist0: float = C.hyp(tk.x - b.x, tk.y - b.y)
	var dentro := 0
	var corsa := 0.0
	var tiro := false
	var px: float = tk.x
	var py: float = tk.y
	var t := 0.0
	while t < 8.0 and not tiro:
		m.step(DT)
		t += DT
		for e: Dictionary in m.events:
			if e.type == "kick":
				tiro = true
		m.events.clear()
		if tiro:
			break
		corsa += C.hyp(tk.x - px, tk.y - py)
		px = tk.x
		py = tk.y
		for p: R.Player in m.players:
			if p.pos == "P" or p == tk or p.off:
				continue
			if absf(p.x) < C.BOX_W / 2.0 and p.y > C.HL - C.BOX_D:
				dentro += 1
	m.dispose()
	return {"dentro": dentro, "dist0": dist0, "corsa": corsa, "tiro": tiro}


func test_nessuno_in_area_e_rincorsa() -> bool:
	for seme in [1, 2, 3]:
		var r := rigore(seme, true)
		eq(int(r.dentro), 0, "seme %d: nessuno in area prima del calcio" % seme)
		# Luis 2026-12-15 ("corsa del rigore inesistente"): con 3,5 m da dietro la rincorsa quasi non si vedeva
		check(float(r.dist0) > 5.5, "seme %d: il rigorista aspetta indietro (%.1f m)" % [seme, r.dist0])
		check(float(r.corsa) > 4.5, "seme %d: prende la rincorsa (%.1f m)" % [seme, r.corsa])
		check(bool(r.tiro), "seme %d: il rigore viene calciato" % seme)
	return done()


func test_senza_rifiniture_come_prima() -> bool:
	var r := rigore(1, false)
	check(float(r.dist0) < 1.0, "rigorista attaccato al pallone (%.2f m)" % r.dist0)
	check(bool(r.tiro), "calciato")
	return done()
