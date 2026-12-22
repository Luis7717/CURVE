# Istruzioni ai giocatori (Luis 2026-11-28): dati (sim/istruzioni.gd), carriera (s.istruzioni → istr della copia del
# giocatore), squadre della CPU e motore (sim/istruzioni_gioco.gd).
extends "res://tests/test_base.gd"

const Istr := preload("res://sim/istruzioni.gd")
const SALVA := "user://test_istruzioni.json"


func _carriera() -> Carriera:
	Carriera.nomi_web = false # test_carriera.gd lo accende per i confronti col JS: rosa diversa da quella del gioco
	var c := Carriera.new()
	c.percorso = SALVA
	c.create("Prova", 1, 4321)
	return c


func _fine() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVA))


func _partita(mia: Dictionary, avv: Dictionary) -> SimMatchScript:
	return SimMatchScript.new({"seed": 9, "halfLen": 150, "human": [false, false], "teams": [mia, avv], "kickoff": 0,
		"rifiniture": true, "riprese": true, "falli": true, "contatti": true, "testa": true, "attacco": true})


# indice del primo posto col ruolo r nella squadra 0, -1 se non c'è
func _posto(m: SimMatchScript, r: String) -> int:
	for p: R.Player in m.team(0):
		if p.ruolo == r:
			return p.i
	return -1


# posto in campo (anchor) del giocatore i della squadra 0 con le istruzioni ist, a pallone fermo in (bx, by) e squadra
# che attacca `att`
func _anchor(c: Carriera, i: int, ist: Dictionary, bx: float, by: float, att: int) -> PackedFloat64Array:
	var mia := c.squadraPartita()
	var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
	if not ist.is_empty():
		mia.players[i]["istr"] = ist
	var m := _partita(mia, avv)
	m.ball.x = bx
	m.ball.y = by
	m.att = att
	var a := m.anchor(m.team(0)[i])
	m.dispose()
	return a


func test_dati_di_ogni_ruolo() -> bool:
	for r: String in ["P", "TD", "TS", "DC", "CDC", "CC", "ED", "ES", "COC", "ATT", "AD", "AS"]:
		var ks: Array = Istr.del_ruolo(r)
		eq(ks.size(), 3, "%s: tre istruzioni" % r)
		eq(ks.map(func(k: String) -> String: return Istr.nome(k)), [Istr.CON_PALLA, Istr.OFFENSIVA, Istr.DIFENSIVA],
			"%s: con la palla, fase offensiva, fase difensiva" % r)
		for k: String in Istr.del_ruolo(r):
			eq(Istr.scelte(k).size(), 3, "%s: tre scelte" % k)
			check(Istr.nome(k) != "" and Istr.base(k) != "", "%s: nome e scelta di mezzo" % k)
	eq(Istr.pulisci({"spinta": "equilibrato", "ampiezza": "linea", "x": "y", "ala": "boh"}), {"ampiezza": "linea"}, "pulisci tiene solo le scelte vere e diverse da quella di mezzo")
	eq(Istr.verso({"spinta": "sovrapposizione"}, "spinta"), 1, "terza scelta = +1")
	eq(Istr.verso({"spinta": "bloccato"}, "spinta"), -1, "prima scelta = -1")
	eq(Istr.verso({}, "spinta"), 0, "niente = 0")
	return done()


func test_carriera_salva_e_passa_al_motore() -> bool:
	var c := _carriera()
	var id: Variant = c.s.lineup[1]
	check(c.setIstruzione(id, "spinta", "sovrapposizione"), "istruzione data")
	check(not c.setIstruzione(id, "spinta", "a caso"), "scelta sconosciuta rifiutata")
	eq(c.istruzioni(id), {"spinta": "sovrapposizione"}, "letta")
	var c2 := Carriera.new()
	c2.percorso = SALVA
	c2.load()
	eq(c2.istruzioni(id), {"spinta": "sovrapposizione"}, "ricaricata dal salvataggio")
	var t := c2.squadraPartita()
	var trovato := false
	for q: Dictionary in t.players:
		if str(q.get("id")) == str(id):
			eq(q.get("istr"), {"spinta": "sovrapposizione"}, "nella copia per la partita")
			trovato = true
		elif q.has("istr"):
			check(false, "%s: niente istruzioni non date" % q.get("name"))
	check(trovato, "giocatore in squadra")
	check(c2.setIstruzione(id, "spinta", "equilibrato"), "tornato a come sempre")
	eq(c2.istruzioni(id), {}, "come sempre = niente salvato")
	check(not (c2.s.istrModuli as Dictionary).has(str(c2.s.formation)), "voce tolta dal salvataggio")
	_fine()
	return done()


# Luis 2026-11-28: "le istruzioni valgono sul modulo, non sul singolo giocatore": restano al posto quando cambia chi
# ci gioca, in panchina non si danno, ogni modulo ha le sue
func test_istruzioni_del_posto_non_del_giocatore() -> bool:
	var c := _carriera()
	var tit: Variant = c.s.lineup[9]
	var panchinaro: Variant = null
	for p: Dictionary in c.s.squad:
		if not c.s.lineup.has(p.id):
			panchinaro = p.id
			break
	check(c.setIstruzione(tit, "movimento", "profondita"), "al titolare sì")
	check(not c.setIstruzione(panchinaro, "movimento", "incontro"), "a chi è in panchina no")
	eq(c.istruzioni(panchinaro), {}, "in panchina niente istruzioni")
	c.s.lineup[9] = panchinaro # sostituito: chi entra prende le istruzioni del posto
	eq(c.istruzioni(panchinaro), {"movimento": "profondita"}, "chi entra nel posto le eredita")
	eq(c.istruzioni(tit), {}, "chi esce non se le porta dietro")
	var f0 := str(c.s.formation)
	c.s.formation = "4-3-3" if f0 != "4-3-3" else "4-4-2"
	eq(c.istruzioniPosto(9), {}, "un altro modulo ha le sue istruzioni")
	c.s.formation = f0
	eq(c.istruzioniPosto(9), {"movimento": "profondita"}, "tornando al modulo di prima ci sono ancora")
	_fine()
	return done()


func test_salvataggio_vecchio_istruzioni_per_giocatore() -> bool:
	var c := _carriera()
	c.s.erase("istrModuli")
	c.s.erase("istrCompito")
	c.s.erase("istrCompitoDif")
	c.s["istruzioni"] = {str(c.s.lineup[1]): {"compito": "tornante_off/offensivo", "spinta": "equilibrato", "marcatura": "stretta"}, "999999": {"marcatura": "copre"}}
	# le istruzioni vanno al posto e tutte e tre le rifà il compito (Luis 2026-12-12 e 2026-12-22)
	var ruolo1: String = String(c.ruoliPosti()[1])
	eq(c.istruzioniPosto(1), Istr.dal_compito({"compito": "tornante_off/offensivo"}, ruolo1), "le istruzioni del titolare vanno al suo posto, rifatte dal compito")
	var tutte := 0
	for i in 11:
		tutte += c.istruzioniPosto(i).size()
	eq(tutte, c.istruzioniPosto(1).size(), "chi non è titolare non porta niente")
	_fine()
	return done()


func test_cinque_formazioni_salvate() -> bool:
	var c := _carriera()
	eq(c.slotFormazioni().size(), 5, "cinque posti")
	check(c.slotFormazioni().all(func(x: Variant) -> bool: return x == null), "all'inizio vuoti")
	check(not c.caricaSlot(0), "uno slot vuoto non si carica")
	var f0 := str(c.s.formation)
	var lu0: Array = c.s.lineup.duplicate()
	c.setStili("possesso", "pressing")
	c.setIstruzione(c.s.lineup[9], "movimento", "incontro")
	check(c.salvaSlot(2), "salvata")
	check(c.testoSlot(2).begins_with(f0), "riga dello slot col modulo (%s)" % c.testoSlot(2))
	# cambio tutto
	c.s.formation = "4-3-3" if f0 != "4-3-3" else "4-4-2"
	c.autoLineup()
	c.setStili("lanci", "catenaccio")
	check(c.caricaSlot(2), "caricata")
	eq(str(c.s.formation), f0, "modulo di prima")
	eq([c.stileAtt(), c.stileDif()], ["possesso", "pressing"], "tattiche di prima")
	eq(c.istruzioniPosto(9), {"movimento": "incontro"}, "istruzioni di prima")
	eq(c.s.lineup, lu0, "titolari di prima")
	var c2 := Carriera.new()
	c2.percorso = SALVA
	c2.load()
	eq(c2.testoSlot(2), c.testoSlot(2), "resta nel salvataggio")
	# un titolare salvato che non c'è più: al suo posto il migliore per quel ruolo
	c2.s.squad = c2.s.squad.filter(func(p: Dictionary) -> bool: return p.id != lu0[9])
	check(c2.caricaSlot(2), "caricata senza un giocatore")
	check(not c2.s.lineup.has(lu0[9]) and not c2.s.lineup.has(null), "il posto vuoto riempito")
	_fine()
	return done()


func test_campione_non_si_infortuna() -> bool:
	const Forma := preload("res://scripts/carriera/forma.gd")
	var c := _carriera()
	var ch: Dictionary = c.addChampion({"name": "Campione", "ruolo": "ATT", "look": {}, "num": 10})
	var inf := {}
	for k in 300: # coi numeri più sfortunati gli altri si fanno male, il campione mai
		Forma.giornata(c.s.squad, c.s.lineup.duplicate(), inf, func() -> float: return 0.0)
	check(not inf.has(str(ch.id)), "il campione non salta partite")
	check(inf.size() > 0, "gli altri sì")
	c.s.infortuni[str(ch.id)] = 3 # salvataggio vecchio col campione infortunato
	c.save()
	var c2 := Carriera.new()
	c2.percorso = SALVA
	c2.load()
	eq(c2.infortunio(ch.id), 0, "caricato: il campione è sano")
	_fine()
	return done()


func test_squadre_della_cpu_secondo_lo_stile() -> bool:
	var ruoli := ["P", "TS", "DC", "DC", "TD", "ES", "CC", "CC", "ED", "ATT", "ATT"]
	var piu := 0
	var tot := 0
	for seme in 40:
		var a := Istr.per_squadra("fasce", "equilibrata", ruoli, seme)
		eq(a, Istr.per_squadra("fasce", "equilibrata", ruoli, seme), "stesse istruzioni con lo stesso seme")
		for i in [1, 4]:
			tot += 1
			if Istr.di(a[i], "spinta") == "sovrapposizione":
				piu += 1
	check(piu > tot / 2, "gioco sulle fasce: terzini quasi sempre offensivi (%d su %d)" % [piu, tot])
	var c := _carriera()
	var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
	var con := 0
	for q: Variant in avv.players:
		if q is Dictionary and q.has("istr"):
			con += 1
	check(con > 0, "la CPU dà istruzioni ai suoi giocatori (%d)" % con)
	_fine()
	return done()


func test_senza_istruzioni_motore_identico() -> bool:
	var c := _carriera()
	var mia := c.squadraPartita()
	var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
	for q: Variant in avv.players:
		if q is Dictionary:
			q.erase("istr")
	var m1 := _partita(mia.duplicate(true), avv.duplicate(true))
	var mia2: Dictionary = mia.duplicate(true)
	for q: Variant in mia2.players: # scelte di mezzo = come niente
		if q is Dictionary:
			q["istr"] = {"spinta": "equilibrato", "movimento": "equilibrato", "uscite": "equilibrato"}
	var m2 := _partita(mia.duplicate(true), avv.duplicate(true))
	var m3 := _partita(mia2, avv.duplicate(true))
	for i in 1800:
		m1.step(DT)
		m2.step(DT)
		m3.step(DT)
	var ok := true
	for k in 22:
		var a: R.Player = m1.players[k]
		for mm: SimMatchScript in [m2, m3]:
			var b: R.Player = mm.players[k]
			if a.x != b.x or a.y != b.y:
				ok = false
	check(ok, "stesse posizioni dopo 30 s (niente istruzioni e scelte di mezzo)")
	eq(m3.score, m1.score, "stesso risultato")
	for mm: SimMatchScript in [m1, m2, m3]:
		mm.dispose()
	_fine()
	return done()


func test_ogni_istruzione_sposta_nel_verso_giusto() -> bool:
	var c := _carriera()
	var m0 := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
	var ts := _posto(m0, "TS")
	var dc := _posto(m0, "DC")
	var att := _posto(m0, "ATT")
	var mid := _posto(m0, "CC")
	m0.dispose()
	check(ts >= 0 and dc >= 0 and att >= 0 and mid >= 0, "posti trovati")
	# attacco (squadra 0 verso +y), pallone a centrocampo sulla sinistra
	var y0 := _anchor(c, ts, {}, -15.0, 5.0, 0)[1]
	check(_anchor(c, ts, {"spinta": "sovrapposizione"}, -15.0, 5.0, 0)[1] > y0 + 5.0, "terzino offensivo più alto")
	check(_anchor(c, ts, {"spinta": "bloccato"}, -15.0, 5.0, 0)[1] < y0 - 5.0, "terzino difensivo più basso")
	var m_y := _anchor(c, mid, {}, 0.0, 5.0, 0)[1]
	check(_anchor(c, mid, {"mezzala": "box"}, 0.0, 5.0, 0)[1] > m_y + 3.0, "centrocampista avanzato più alto")
	check(_anchor(c, mid, {"mezzala": "copertura"}, 0.0, 5.0, 0)[1] < m_y - 3.0, "centrocampista difensivo più basso")
	# istruzione di un altro ruolo: non conta
	eq(_anchor(c, mid, {"spinta": "sovrapposizione"}, 0.0, 5.0, 0)[1], m_y, "istruzione di un altro ruolo ignorata")
	# difesa: attaccante che resta su
	var a_y := _anchor(c, att, {}, 0.0, -10.0, 1)[1]
	check(_anchor(c, att, {"pressione": "resta"}, 0.0, -10.0, 1)[1] > a_y + 5.0, "attaccante che resta su più alto in difesa")
	var d_y := _anchor(c, dc, {}, 0.0, -10.0, 1)[1]
	check(_anchor(c, dc, {"marcatura": "copre"}, 0.0, -10.0, 1)[1] < d_y - 1.5, "centrale che copre più basso")
	_fine()
	return done()


func test_in_partita_si_vede() -> bool:
	# terzini offensivi contro difensivi: in 3 minuti di partita i primi stanno in media più avanti
	var c := _carriera()
	var medie := []
	for scelta: String in ["bloccato", "sovrapposizione"]:
		var mia := c.squadraPartita()
		var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
		for q: Variant in avv.players:
			if q is Dictionary:
				q.erase("istr")
		var m := _partita(mia, avv)
		var ter: Array = []
		for p: R.Player in m.team(0):
			if p.ruolo == "TS" or p.ruolo == "TD":
				p.src["istr"] = {"spinta": scelta}
				ter.append(p)
		var somma := 0.0
		var n := 0
		for i in 10800:
			m.step(DT)
			if i % 30 == 0 and m.att == 0:
				for p: R.Player in ter:
					somma += p.y
					n += 1
		medie.append(somma / maxi(n, 1))
		m.dispose()
	note("terzini in attacco, y media: bloccati %.1f, che si sovrappongono %.1f" % medie)
	check(medie[1] > medie[0] + 6.0, "terzini offensivi più avanti dei difensivi")
	_fine()
	return done()


# istruzioni riordinate per momento (Luis 2026-11-28): ognuna sposta il giocatore come dice il suo nome
func test_istruzioni_nuove_nel_verso_giusto() -> bool:
	var c := _carriera()
	var m0 := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
	var ts := _posto(m0, "TS")
	var dc := _posto(m0, "DC")
	var att := _posto(m0, "ATT")
	var mid := _posto(m0, "CC")
	m0.dispose()
	# centrali: difesa alta / resta in linea quando attacchiamo
	var d0: float = _anchor(c, dc, {}, 0.0, 15.0, 0)[1]
	check(_anchor(c, dc, {"salita": "sale"}, 0.0, 15.0, 0)[1] > d0 + 3.0, "difesa alta: più su")
	check(_anchor(c, dc, {"salita": "sale"}, 0.0, 15.0, 0)[1] <= 0.5, "difesa alta: non oltre metà campo")
	check(_anchor(c, dc, {"salita": "linea"}, 0.0, 15.0, 0)[1] < d0 - 3.0, "resta in linea: più giù")
	# centrocampista: box to box più alto in attacco; mantiene la posizione più basso in difesa
	var ma: float = _anchor(c, mid, {}, 0.0, 5.0, 0)[1]
	var md: float = _anchor(c, mid, {}, 0.0, -10.0, 1)[1]
	check(_anchor(c, mid, {"mezzala": "box"}, 0.0, 5.0, 0)[1] > ma + 3.0, "box to box: più alto in attacco")
	check(_anchor(c, mid, {"pressing": "posizione"}, 0.0, -10.0, 1)[1] < md - 2.0, "mantiene la posizione: più basso in difesa")
	eq(_anchor(c, mid, {"pressing": "posizione"}, 0.0, 5.0, 0)[1], ma, "la fase difensiva non conta quando attacchiamo")
	# viene incontro: più basso in attacco
	var aa: float = _anchor(c, att, {}, 0.0, 5.0, 0)[1]
	check(_anchor(c, att, {"movimento": "incontro"}, 0.0, 5.0, 0)[1] < aa - 4.0, "viene incontro: più basso")
	# terzino: copertura della profondità più basso in difesa
	var t0: float = _anchor(c, ts, {}, 0.0, -10.0, 1)[1]
	check(_anchor(c, ts, {"marcatura": "copre"}, 0.0, -10.0, 1)[1] < t0 - 3.0, "terzino che copre: più basso")
	_fine()
	return done()


func test_con_la_palla_dove_va_e_portiere() -> bool:
	var c := _carriera()
	var m := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
	var ts: R.Player = m.team(0)[_posto(m, "TS")]
	var att: R.Player = m.team(0)[_posto(m, "ATT")]
	ts.x = ts.bx * 0.6
	ts.y = 0.0
	check(is_nan(m.istrCarryGx(ts)), "senza istruzioni la CPU porta palla come sempre")
	eq(m.istrAutoGx(ts, 3.0), 3.0, "senza istruzioni la guida automatica come sempre")
	ts.src["istr"] = {"palla_fascia": "fondo"}
	check(absf(m.istrCarryGx(ts)) > C.HW - 5.0, "cerca il fondo: verso la linea laterale")
	ts.y = C.HL - 10.0
	check(is_nan(m.istrCarryGx(ts)), "arrivato in fondo: come sempre (cross)")
	ts.y = 0.0
	ts.src["istr"] = {"palla_fascia": "accentra"}
	check(absf(m.istrCarryGx(ts)) < absf(ts.x) * 0.5, "conduzione interna: verso il centro")
	att.x = 8.0
	att.src["istr"] = {"palla_att": "punta"}
	check(absf(m.istrCarryGx(att)) < 2.0, "punta la porta: verso il centro")
	check(m.istrAutoSpd(att, 0.6, false) >= 1.0, "punta la porta: di corsa")
	att.src["istr"] = {"palla_att": "sponda"}
	check(m.istrAutoSpd(att, 0.85, false) < 0.6, "gioco di sponda: rallenta")
	m.dispose()
	_fine()
	return done()


func test_rinvio_del_portiere() -> bool:
	# rimessa dal fondo della CPU: lungo = alto e lontano, corto = rasoterra a un difensore vicino
	var c := _carriera()
	for scelta: String in ["lungo", "corto"]:
		var m := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
		var g: R.Player = m.gk(0)
		check(not m.istrRinvio(g), "senza istruzioni: come sempre")
		g.src["istr"] = {"rinvio": scelta}
		m.setRestart("gk", 0, 0.0, -C.HL + 5.0, g)
		var y0: float = g.y
		var tipo := ""
		var d := 0.0
		for i in 900: # la CPU batte da sola (aiRestart → istrRinvio), poi fin dove arriva il pallone prima che qualcuno lo prenda
			m.step(DT)
			if tipo == "":
				if m.phase == "play" and m.ball.kick != null and m.ball.kick.kicker == g:
					tipo = m.ball.kick.type
				continue
			if m.ball.owner != null:
				break
			d = maxf(d, m.ball.y - y0)
		note("%s: %s, pallone fino a %.1f m dal portiere" % [scelta, tipo, d])
		eq(tipo, "loft" if scelta == "lungo" else "ground", "%s: alto se lungo, rasoterra se corto" % scelta)
		if scelta == "lungo":
			check(d > 35.0, "rinvio lungo: lontano")
		else:
			check(d < 35.0, "costruzione dal basso: corto")
		m.dispose()
	_fine()
	return done()


func test_portiere_libero_quando_attacchiamo() -> bool:
	var c := _carriera()
	var y := {}
	for scelta: String in ["classico", "", "libero"]:
		var m := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
		var g: R.Player = m.gk(0)
		if scelta != "":
			g.src["istr"] = {"libero": scelta}
		var somma := 0.0
		var n := 0
		for i in 10800:
			m.step(DT)
			if i % 30 == 0 and m.att == 0 and m.phase == "play" and m.ball.y > 0.0:
				somma += g.y + C.HL
				n += 1
		y[scelta] = somma / maxi(n, 1)
		m.dispose()
	note("portiere col pallone nostro nella metà avversaria, metri dalla porta: classico %.1f, equilibrato %.1f, libero %.1f" % [y["classico"], y[""], y["libero"]])
	check(y["classico"] < y[""] and y["libero"] > y[""] + 4.0, "classico più vicino alla porta, libero fuori area")
	_fine()
	return done()


func test_mediano_si_abbassa_e_ala_sul_secondo_palo() -> bool:
	var c := Carriera.new()
	c.percorso = SALVA
	c.create("Prova", 1, 4321)
	c.s.formation = "4-2-3-1"
	var mia := c.squadraPartita()
	var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
	var m := _partita(mia, avv)
	var cdc := _posto(m, "CDC")
	m.dispose()
	if cdc < 0:
		check(false, "4-2-3-1 con un mediano")
		_fine()
		return done()
	var y0: float = _anchor(c, cdc, {}, 0.0, 10.0, 0)[1]
	var ab := _anchor(c, cdc, {"mediano": "abbassa"}, 0.0, 10.0, 0)
	check(ab[1] < y0 - 5.0 and ab[1] < -C.HL * 0.55, "si abbassa: tra i centrali (y %.1f, prima %.1f)" % [ab[1], y0])
	check(absf(ab[0]) < 3.0, "si abbassa: al centro")
	# ala: secondo palo (pallone sull'altra fascia vicino all'area), nel 4-3-3 con le ali
	c.s.formation = "4-3-3"
	var m2 := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
	var aw := -1
	for p: R.Player in m2.team(0):
		if p.ruolo == "AS" or p.ruolo == "AD":
			aw = p.i
	var sgn: float = signf(m2.team(0)[aw].bx) if aw >= 0 else 1.0
	m2.dispose()
	if aw >= 0:
		var pal := _anchor(c, aw, {"cross": "secondo_palo"}, -sgn * 20.0, 35.0, 0)
		check(pal[1] > C.HL - 10.0 and absf(pal[0]) < C.GW, "secondo palo: in area sul palo lontano (%.1f, %.1f)" % [pal[0], pal[1]])
		var fu := _anchor(c, aw, {"cross": "fuori"}, -sgn * 20.0, 35.0, 0)
		check(fu[1] < C.HL - C.BOX_D, "aspetta fuori area: al limite (%.1f)" % fu[1])
	else:
		check(false, "4-3-3 con le ali")
	_fine()
	return done()


func test_con_la_palla_cpu_e_guida() -> bool:
	var c := _carriera()
	var m := _partita(c.squadraPartita(), c.avversarioPartita(c.team(c.s.divs[2][1])))
	var mid: R.Player = m.team(0)[_posto(m, "CC")]
	var dc: R.Player = m.team(0)[_posto(m, "DC")]
	var pass_ := {"safe": 0.5, "gain": 3.0}
	eq(m.istrWant(mid, pass_, 0.2, 9.0), 0.2, "senza istruzioni niente cambia")
	eq(m.istrAutoSpd(mid, 0.85, false), 0.85, "senza istruzioni andatura uguale")
	mid.src["istr"] = {"con_palla": "semplice"}
	check(m.istrWant(mid, pass_, 0.2, 9.0) >= 0.7, "gioca semplice: passa")
	check(m.istrAutoSpd(mid, 0.85, false) < 0.6, "gioca semplice: rallenta")
	mid.src["istr"] = {"con_palla": "porta"}
	check(m.istrWant(mid, pass_, 0.8, 9.0) < 0.5, "porta palla: passa meno")
	eq(m.istrWant(mid, pass_, 0.8, 1.0), 0.8, "porta palla pressato: come sempre")
	check(m.istrAutoSpd(mid, 0.55, false) >= 1.0, "porta palla: non aspetta")
	dc.src["istr"] = {"imposta": "imposta"}
	dc.y = -20.0
	check(m.istrWant(dc, pass_, 0.8, 9.0) < 0.3, "imposta palla al piede nella sua metà")
	dc.y = 10.0
	eq(m.istrWant(dc, pass_, 0.8, 9.0), 0.8, "oltre la metà campo: come sempre")
	m.dispose()
	_fine()
	return done()


func test_marcatura_stretta_in_partita() -> bool:
	# diciotto partite da 1,5 minuti per scelta: con un avversario entro 16 m e il pallone nella nostra metà, i centrali con
	# marcatura stretta gli stanno più vicini di quelli che coprono lo spazio (misura completa: tools/misura_istruzioni.gd)
	var c := _carriera()
	var dist := []
	for scelta: String in ["copre", "stretta"]:
		var somma := 0.0
		var n := 0
		for seme: int in [9, 28, 5, 13, 41, 77, 2, 3, 4, 6, 7, 8, 10, 11, 12, 14, 15, 16]: # 18 partite (con 2, e dal 2026-12-14 con 6, dipendeva dal caso: copre 5,2 m, stretta 4,4 m)
			var mia := c.squadraPartita()
			var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
			for q: Variant in avv.players:
				if q is Dictionary:
					q.erase("istr")
			var m := SimMatchScript.new({"seed": seme, "halfLen": 150, "human": [false, false], "teams": [mia, avv],
				"kickoff": 0, "rifiniture": true, "riprese": true, "falli": true, "contatti": true, "testa": true, "attacco": true})
			var dif: Array = []
			for p: R.Player in m.team(0):
				if p.ruolo == "DC":
					p.src["istr"] = {"marcatura": scelta}
					dif.append(p)
			for i in 5400:
				m.step(DT)
				if i % 30 == 0 and m.att == 1 and m.ball.y < 0.0:
					for p: R.Player in dif:
						var best := 99.0
						for o: R.Player in m.team(1):
							if o.pos != "P":
								best = minf(best, C.hyp(o.x - p.x, o.y - p.y))
						if best < 16.0:
							somma += best
							n += 1
			m.dispose()
		dist.append(somma / maxi(n, 1))
	note("centrali con un avversario vicino, distanza media: copre %.1f m, stretta %.1f m" % dist)
	check(dist[1] < dist[0] - 0.3, "marcatura stretta: più vicino all'avversario")
	_fine()
	return done()
