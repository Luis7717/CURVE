# Zone di movimento (sim/zone.gd, Luis 2026-12-04): caselle per ruolo con e senza palla, spostate dalle istruzioni,
# meta dentro le caselle, chi muove la persona libero, pressing scelto tra chi ha il portatore nella zona, spente =
# motore identico.
extends "res://tests/test_base.gd"


# la squadra 1 ha il pallone in (cx, cy); difende la squadra 0 (4-3-3: 8 = ala sinistra, 10 = ala destra)
func _difesa(cx: float, cy: float, zone: bool = true, form: String = "4-3-3", human0: bool = false) -> SimMatchScript:
	var m := H.newMatch(5, 9999.0, [human0, false], H.mkTeam("A", 60, 36, form), H.mkTeam("B", 60, 70), "",
		{"rifiniture": true, "attacco": true, "cervello": true, "zone": zone, "portaAuto": true})
	m.phase = "play"
	m.restart = null
	var c: R.Player = m.players[20]
	H.wake(c, cx, cy)
	H.give(m, c)
	m.att = 1
	m.dtT = DT
	m.computeLines()
	m.computeChasers()
	return m


# metri dalla propria linea di fondo della meta di p
func _prof(m: SimMatchScript, p: R.Player) -> float:
	return p.ty * (-1.0 if p.team else 1.0) + C.HL


func test_caselle_per_ruolo() -> bool:
	var m := _difesa(0.0, -20.0)
	var ala: R.Player = m.players[10]
	eq(m.ruoloZona(ala), "AD", "ala destra")
	eq(m.ruoloZona(m.players[8]), "AS", "ala sinistra")
	eq(m.ruoloZona(m.players[1]), "TS", "terzino sinistro")
	eq(m.ruoloZona(m.players[2]), "DC", "centrale")
	var dif := m.caselle(ala, false)
	var att := m.caselle(ala, true)
	var min_dif := 9
	for v: Vector2i in dif:
		min_dif = mini(min_dif, v.y)
		check(v.x >= 3, "l'ala destra senza palla resta sulla destra (%s)" % v)
	eq(min_dif, 2, "senza palla l'ala non scende sotto la terza fascia (33 m)")
	check(att.has(Vector2i(4, 5)), "con la palla arriva fino all'area avversaria")
	# sinistra = specchio della destra
	for v: Vector2i in m.caselle(m.players[8], false):
		check(dif.has(Vector2i(4 - v.x, v.y)), "caselle speculari %s" % v)
	# 3-5-2: gli esterni sono quinti e senza palla arrivano fino alla propria area
	var m3 := _difesa(0.0, -20.0, true, "3-5-2")
	var q: R.Player = m3.players[4]
	check(m3.ruoloZona(q) == "QS" or m3.ruoloZona(q) == "QD", "quinto: %s" % m3.ruoloZona(q))
	check(m3.caselle(q, false).has(Vector2i(m3.colonna(q.bx * C.HW), 0)), "il quinto rientra fino alla sua area")
	return done()


func test_le_istruzioni_spostano_le_caselle() -> bool:
	var m := _difesa(0.0, -20.0)
	var ala: R.Player = m.players[10]
	ala.ruolo = "AD"
	var prima := m.caselle(ala, false)
	ala.src["istr"] = {"pressione": "resta"}
	var resta := m.caselle(ala, false)
	for v: Vector2i in resta:
		check(v.y >= 3, "resta alto in transizione: niente sotto la quarta fascia (%s)" % v)
	check(resta.size() < prima.size(), "una fascia in meno")
	ala.src["istr"] = {"cross": "secondo_palo"}
	var palo := m.caselle(ala, true)
	var piu_dentro := 9
	for v: Vector2i in palo:
		piu_dentro = mini(piu_dentro, v.x)
	check(piu_dentro <= 2, "attacca il secondo palo: con la palla arriva al centro (colonna %d)" % piu_dentro)
	ala.src["istr"] = {"pressione": "equilibrato"}
	eq(m.caselle(ala, false), prima, "equilibrato = caselle di sempre")
	var t: R.Player = m.players[4]
	t.ruolo = "TD"
	var su := 0
	for v: Vector2i in m.caselle(t, true):
		su = maxi(su, v.y)
	t.src["istr"] = {"spinta": "bloccato"}
	var su_b := 0
	for v: Vector2i in m.caselle(t, true):
		su_b = maxi(su_b, v.y)
	check(su_b <= su - 2, "terzino bloccato: con la palla resta più basso (%d contro %d)" % [su_b, su])
	return done()


func test_la_meta_resta_nelle_caselle() -> bool:
	# pallone avversario vicino alla nostra area: senza zone l'ala scende, con le zone resta dalla terza fascia in su
	var senza := _difesa(-20.0, -38.0, false)
	var con := _difesa(-20.0, -38.0, true)
	for mm: SimMatchScript in [senza, con]:
		for p: R.Player in mm.players:
			if not p.off:
				mm.assign(p)
	var ps: R.Player = senza.players[10]
	var pc: R.Player = con.players[10]
	var ds := _prof(senza, ps)
	var dc := _prof(con, pc)
	check(not con.zonaLibera(pc), "l'ala non pressa né copre")
	check(dc >= C.L / 3.0, "con le zone l'ala resta oltre 33 m (%.1f m; senza %.1f m)" % [dc, ds])
	# ogni giocatore di movimento non libero ha la meta dentro le sue caselle
	for p: R.Player in con.players:
		if p.off or p.pos == "P" or con.zonaLibera(p):
			continue
		var cas := con.caselle(p, p.team == 1)
		var q := con.piu_vicino(cas, p.tx, _prof(con, p))
		check(q.z < 0.01, "%d %d: meta dentro le caselle (fuori di %.2f m)" % [p.team, p.i, q.z])
	return done()


func test_chi_muove_la_persona_e_libero_poi_torna() -> bool:
	# linea disegnata: la segue finché non la finisce o passano RUN_TTL_RIF (Luis 2026-12-17)
	var m := _difesa(22.0, -28.0, true, "4-3-3", true)
	var ala: R.Player = m.players[10]
	H.wake(ala, 20.0, -14.0)
	# linea disegnata dalla persona verso la propria area (al massimo 7 m): la segue anche fuori dalle sue caselle
	m.userRun(0, ala, [{"x": 20.0, "y": -14.0}, {"x": 19.0, "y": -21.0}])
	check(m.runOf(ala) != null, "linea presa")
	check(m.zonaLibera(ala), "con la linea è libero")
	m.assign(ala)
	check(_prof(m, ala) < C.L / 3.0, "segue la linea sotto la sua zona (%.1f m)" % _prof(m, ala))
	# finita la linea torna nelle sue caselle
	m.runs[0] = []
	m.computeChasers()
	check(not m.zonaLibera(ala), "finita la linea non è più libero")
	m.assign(ala)
	check(_prof(m, ala) >= C.L / 3.0, "finita la linea torna nella zona (%.1f m)" % _prof(m, ala))
	return done()


# squadra 0 in difesa, portatore in (-25, -30): ala sinistra (8) più vicina della mezzala (5) ma fuori zona
func _pressing(zone: bool) -> SimMatchScript:
	var m := _difesa(-25.0, -30.0, zone)
	H.wake(m.players[8], -25.0, -24.0)
	H.wake(m.players[5], -18.0, -22.0)
	for p: R.Player in m.team(0):
		if p.i != 8 and p.i != 5 and p.pos != "P":
			H.wake(p, p.x * 0.3 + 10.0, 25.0)
	m.computeChasers()
	return m


func test_pressa_chi_ha_il_portatore_nella_zona() -> bool:
	var m := _pressing(true)
	check(m.zonaPen(m.players[8], -25.0, -30.0) > 0.0, "il portatore è fuori dalla zona dell'ala")
	eq(m.zonaPen(m.players[5], -25.0, -30.0), 0.0, "ma dentro quella della mezzala")
	check(m.presser[0] == m.players[5], "pressa la mezzala, non l'ala più vicina")
	var senza := _pressing(false)
	check(senza.presser[0] == senza.players[8], "senza zone pressa il più vicino come prima")
	eq(senza.zonaPen(senza.players[8], -25.0, -30.0), 0.0, "senza zone nessuna penalità")
	return done()


func test_senza_zone_partita_identica() -> bool:
	var o := {"rifiniture": true, "attacco": true, "portaAuto": true}
	var a := H.newMatch(3, 30.0, [false, false], H.mkTeam("A", 60, 1, "4-3-3"), H.mkTeam("B", 60, 2), "", o)
	var o2 := o.duplicate()
	o2["zone"] = false
	var b := H.newMatch(3, 30.0, [false, false], H.mkTeam("A", 60, 1, "4-3-3"), H.mkTeam("B", 60, 2), "", o2)
	var o3 := o.duplicate()
	o3["zone"] = true
	var c := H.newMatch(3, 30.0, [false, false], H.mkTeam("A", 60, 1, "4-3-3"), H.mkTeam("B", 60, 2), "", o3)
	for k in 60 * 40:
		a.step(DT)
		b.step(DT)
		c.step(DT)
	near(a.ball.x, b.ball.x, 1e-9, "stesso pallone x")
	near(a.ball.y, b.ball.y, 1e-9, "stesso pallone y")
	check(absf(c.ball.x - a.ball.x) + absf(c.ball.y - a.ball.y) > 1e-6, "con le zone la partita cambia")
	return done()


func test_chi_e_in_fuorigioco_col_pallone_nostro_torna_di_corsa() -> bool:
	# la squadra 0 attacca: portatore a 30 m dalla porta avversaria, la punta 3 m oltre la linea dei difensori
	var m := H.newMatch(5, 9999.0, [false, false], H.mkTeam("A", 60, 36, "4-3-3"), H.mkTeam("B", 60, 70), "",
		{"rifiniture": true, "attacco": true, "cervello": true, "zone": true, "portaAuto": true})
	m.phase = "play"
	m.restart = null
	var c: R.Player = m.players[6]
	H.wake(c, 0.0, 20.0)
	H.give(m, c)
	m.att = 0
	m.dtT = DT
	for q: R.Player in m.team(1):
		if q.pos != "P":
			H.wake(q, q.x * 0.6, 34.0 if q.pos == "D" else 26.0)
	m.computeLines()
	m.computeChasers()
	var line: float = m.offLine[0]
	var punta: R.Player = m.players[9]
	H.wake(punta, 2.0, line + 3.0)
	m.gambleT.erase(9)
	m.assign(punta)
	check(punta.ty < line - 1.0, "meta dietro la linea (%.1f contro %.1f)" % [punta.ty, line])
	check(punta.sprint, "torna di corsa")
	# senza zone come prima (niente rientro di corsa forzato)
	var m0 := H.newMatch(5, 9999.0, [false, false], H.mkTeam("A", 60, 36, "4-3-3"), H.mkTeam("B", 60, 70), "",
		{"rifiniture": true, "attacco": true, "cervello": true, "portaAuto": true})
	eq(m0.zoneOn, false, "spente di serie")
	return done()


func test_le_istruzioni_cambiano_forma_e_numero() -> bool:
	const ZoneS := preload("res://sim/zone.gd")
	# terzino destro (corsia 4) con la palla: "Conduzione interna" toglie la fascia alta e accende il mezzo spazio
	var base := ZoneS.caselle_ruolo("TD", 0.8, {}, true)
	var dentro := ZoneS.caselle_ruolo("TD", 0.8, {"palla_fascia": "accentra"}, true)
	check(not dentro.has(Vector2i(4, 4)) and base.has(Vector2i(4, 4)), "niente più fascia alta")
	check(dentro.has(Vector2i(3, 4)) and not base.has(Vector2i(3, 4)), "mezzo spazio alto acceso")
	# numero: "Box to box" aggiunge l'area avversaria alla mezzala, "Mezzala di copertura" toglie la fascia alta
	var cc := ZoneS.caselle_ruolo("CC", 0.0, {}, true)
	check(ZoneS.caselle_ruolo("CC", 0.0, {"mezzala": "box"}, true).size() > cc.size(), "box to box: più caselle")
	check(ZoneS.caselle_ruolo("CC", 0.0, {"mezzala": "copertura"}, true).size() < cc.size(), "copertura: meno caselle")
	# trequartista centrale senza palla: tre corsie in una fascia, simmetrico
	var coc := ZoneS.caselle_ruolo("COC", 0.0, {}, false)
	check(coc.has(Vector2i(1, 3)) and coc.has(Vector2i(3, 3)) and coc.has(Vector2i(2, 2)), "trequartista: %s" % [coc])
	# un'istruzione non lascia mai senza caselle
	check(not ZoneS.caselle_ruolo("DC", -0.3, {"marcatura": "copre"}, false).is_empty(), "mai vuote")
	return done()


func test_marca_solo_chi_e_nella_sua_zona() -> bool:
	var m := _difesa(-20.0, -38.0)
	var ala: R.Player = m.players[10]
	# avversario vicino alla nostra area sulla destra: fuori dalla zona senza palla dell'ala destra (dalla 3ª fascia)
	eq(m.zonaMarca(ala, 22.0, -40.0) > 1e6, true, "non lo marca")
	eq(m.zonaMarca(ala, 22.0, 5.0), 0.0, "a centrocampo sulla sua fascia sì")
	var senza := _difesa(-20.0, -38.0, false)
	eq(senza.zonaMarca(senza.players[10], 22.0, -40.0), 0.0, "senza zone come prima")
	return done()


# conduzione palla (Luis 2026-12-06, terzo campo nelle istruzioni): dove porta il pallone, spostato dalle istruzioni
# "Con la palla"
func test_caselle_della_conduzione_palla() -> bool:
	var ZoneS := preload("res://sim/zone.gd")
	for r: String in ["TS", "TD", "DC", "CDC", "CC", "ES", "ED", "COC", "AS", "AD", "ATT", "QS"]:
		for bx: float in [-0.8, -0.3, 0.0, 0.3, 0.8]:
			check(not ZoneS.caselle_conduzione(r, bx, {}).is_empty(), "%s %.1f: caselle" % [r, bx])
	check(ZoneS.caselle_conduzione("P", 0.0, {}).is_empty(), "portiere: niente")
	var fondo := ZoneS.caselle_conduzione("TS", -0.8, {"palla_fascia": "fondo"})
	check(fondo.has(Vector2i(0, 5)), "terzino che cerca il fondo: fino in fondo")
	var dentro := ZoneS.caselle_conduzione("TS", -0.8, {"palla_fascia": "accentra"})
	check(dentro.has(Vector2i(1, 3)) and not dentro.has(Vector2i(0, 5)), "conduzione interna: stringe")
	var cc := ZoneS.caselle_conduzione("CC", 0.0, {})
	check(ZoneS.caselle_conduzione("CC", 0.0, {"con_palla": "porta"}).size() > cc.size(), "conduzione palla: più strada")
	check(ZoneS.caselle_conduzione("CC", 0.0, {"con_palla": "semplice"}).size() < cc.size(), "due tocchi: meno strada")
	return done()


# Luis 2026-12-15, report: "4 giocatori appiccicati a centrocampo, nessuno che partecipi all'azione": i due centrocampisti
# di contenimento (stessa casella centrale con la palla) finivano sullo stesso punto (zone.gd _zonaSpazio)
func test_con_la_palla_due_compagni_non_finiscono_sullo_stesso_punto() -> bool:
	var m := H.newMatch(5, 9999.0, [true, false], H.mkTeam("A", 60, 36, "4-3-3"), H.mkTeam("B", 60, 70), "",
		{"rifiniture": true, "attacco": true, "cervello": true, "zone": true, "portaAuto": true})
	m.phase = "play"
	m.restart = null
	var cc1: R.Player = m.players[5]
	var cc2: R.Player = m.players[6]
	for p: R.Player in [cc1, cc2]:
		p.src["istr"] = {"compito": "contenimento/riconquista", "pressing": "posizione"}
	var ala: R.Player = m.players[10]
	H.wake(ala, 28.0, 24.0)
	H.give(m, ala) # pallone sulla fascia destra, come nel report
	H.wake(cc1, -2.0, 8.0)
	H.wake(cc2, 6.0, 8.0)
	var cas: Array = m.caselle(cc2, true)
	check(not cas.is_empty(), "il compito ha le sue caselle")
	# il cervello li manda tutti e due avanti verso lo stesso punto: la casella li ferma uno sull'altro
	for p: R.Player in [cc1, cc2]:
		p.tx = 4.9
		p.ty = 35.0
		var q: Vector3 = m.piu_vicino(m.caselle(p, true), p.tx, p.ty + C.HL, m.ZONA_MARGINE)
		p.tx = q.x
		p.ty = q.y - C.HL
	near(cc1.tx, cc2.tx, 1e-6, "prima: stessa x")
	near(cc1.ty, cc2.ty, 1e-6, "prima: stessa y")
	m._zonaSpazio(cc2, cas, 1.0)
	var d: float = Vector2(cc1.tx - cc2.tx, cc1.ty - cc2.ty).length()
	check(d >= m.ZONA_SPAZIO - 0.01, "dopo: %.1f m tra le due mete" % d)
	var dentro: Vector3 = m.piu_vicino(cas, cc2.tx, cc2.ty + C.HL, 0.0)
	check(dentro.z < 0.01, "resta nelle sue caselle")
	# senza rifiniture (o senza palla) la meta non si sposta
	var m0 := H.newMatch(5, 9999.0, [true, false], H.mkTeam("A", 60, 36, "4-3-3"), H.mkTeam("B", 60, 70), "",
		{"attacco": true, "zone": true})
	eq(m0.rifiniture, false, "senza rifiniture")
	return done()


# in partita: con la palla nostra quante coppie di compagni hanno la meta a meno di 4 m (portatore e portiere esclusi)
func test_in_partita_poche_mete_appiccicate() -> bool:
	var coppie := 0
	var campioni := 0
	for seme in [2, 7]:
		var m := H.newMatch(seme, 9999.0, [false, false], H.mkTeam("A", 60, 36, "4-3-3"), H.mkTeam("B", 60, 70), "",
			{"rifiniture": true, "attacco": true, "cervello": true, "zone": true, "portaAuto": true, "contatti": true})
		for k in 60 * 90:
			m.step(DT)
			if k % 30 != 0 or m.phase != "play" or m.ball.owner == null:
				continue
			var tm: int = m.ball.owner.team
			var tutti: Array = m.team(tm).filter(func(p: R.Player) -> bool: return p.pos != "P" and p != m.ball.owner and not p.off and p.state == "play")
			campioni += 1
			for i in tutti.size():
				for j in range(i + 1, tutti.size()):
					var a: R.Player = tutti[i]
					var b: R.Player = tutti[j]
					if Vector2(a.tx - b.tx, a.ty - b.ty).length() < 4.0:
						coppie += 1
	var media: float = float(coppie) / maxf(1.0, campioni)
	note("coppie di mete a meno di 4 m col pallone: %.2f a campione (%d campioni)" % [media, campioni])
	check(media < 0.06, "poche mete appiccicate (motore della 0.1.30: 0,13): %.2f" % media)
	return done()
