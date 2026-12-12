# Compiti dei giocatori (sim/compiti.gd, Luis 2026-12-06, i ruoli di FC): dati di ogni ruolo, carriera (chiave
# "compito" nelle istruzioni del posto), zone (forma del compito) e motore.
extends "res://tests/test_base.gd"

const Istr := preload("res://sim/istruzioni.gd")
const Compiti := preload("res://sim/compiti.gd")
const ZoneS := preload("res://sim/zone.gd")
const SALVA := "user://test_compiti.json"
const RUOLI := ["P", "TD", "TS", "DC", "CDC", "CC", "ED", "ES", "COC", "ATT", "AD", "AS"]


func _carriera() -> Carriera:
	var c := Carriera.new()
	c.percorso = SALVA
	c.create("Prova", 1, 4321)
	return c


func _fine() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVA))


func test_dati_di_ogni_ruolo() -> bool:
	for r: String in RUOLI:
		var cs := Compiti.del_ruolo(r)
		check(cs.size() >= 3, "%s: almeno tre compiti (%d)" % [r, cs.size()])
		var ids := {}
		for cp: Array in cs:
			check(not ids.has(cp[0]), "%s: compito %s una volta sola" % [r, cp[0]])
			ids[cp[0]] = true
			check(String(cp[1]) != "" and String(cp[2]) != "", "%s/%s: nome e spiegazione" % [r, cp[0]])
			check((cp[3] as Array).size() >= 1, "%s/%s: almeno un modo" % [r, cp[0]])
			for md: Array in cp[3]:
				var v := "%s/%s" % [cp[0], md[0]]
				check(Compiti.MODI.has(md[0]), "%s %s: modo con nome" % [r, v])
				check(Compiti.valido(v) and Istr.valida(Compiti.CHIAVE, v), "%s %s: valido" % [r, v])
				check(String(md[1]) != "", "%s %s: spiegazione" % [r, v])
				# le istruzioni che mette sono del ruolo e hanno scelte vere
				for k: String in (md[4] as Dictionary):
					check(Istr.del_ruolo(r).has(k), "%s %s: istruzione %s del ruolo" % [r, v, k])
					check(Istr.valida(k, md[4][k]), "%s %s: scelta %s=%s" % [r, v, k, md[4][k]])
				# caselle senza e con la palla, da ogni posto (sinistra, mezzo spazio, centro, destra)
				for bx: float in [-0.8, -0.3, 0.0, 0.3, 0.8]:
					for att: bool in [false, true]:
						var cel := ZoneS.caselle_ruolo(r, bx, {Compiti.CHIAVE: v}, att)
						if r == "P":
							check(cel.is_empty(), "portiere senza caselle")
						else:
							check(not cel.is_empty(), "%s %s bx %.1f %s: caselle" % [r, v, bx, "con" if att else "senza"])
	check(not Compiti.valido("terzino/boh") and not Compiti.valido("boh") and not Compiti.valido(3), "valori sbagliati rifiutati")
	check(Compiti.modo("DC", "tornante/supporto").is_empty(), "compito di un altro ruolo: niente")
	eq(Compiti.gruppo("QS"), "E", "il quinto usa i compiti dell'esterno")
	eq(Istr.pulisci({"compito": "rapace/offensivo", "x": 1}), {"compito": "rapace/offensivo"}, "pulisci tiene il compito")
	eq(Istr.pulisci({"compito": "rapace/boh"}), {}, "e toglie quello sbagliato")
	check(Istr.testo({"compito": "rapace/offensivo"}, "ATT").contains("Rapace"), "il riassunto dice il compito")
	return done()


# il menu prende il ruolo del posto da C.schema_ruoli, la carriera da ruoliPosti: devono essere uguali
func test_ruoli_dei_posti_uguali_menu_e_carriera() -> bool:
	var c := _carriera()
	for f: String in C.FORMATIONS:
		var rp: Array = c.ruoliPosti(f)
		var sr := C.schema_ruoli(f)
		for i in 11:
			eq(String(rp[i]), String(sr[i][0]), "%s posto %d" % [f, i])
	_fine()
	return done()


func test_carriera_compito_mette_le_istruzioni_e_si_salva() -> bool:
	var c := _carriera()
	var i_t := -1 # un terzino titolare
	for i in 11:
		if String(c.ruoliPosti()[i]) in ["TS", "TD"]:
			i_t = i
			break
	check(i_t >= 0, "c'è un terzino")
	var id: Variant = c.s.lineup[i_t]
	check(c.setIstruzione(id, "marcatura", "stretta"), "istruzione prima del compito")
	check(c.setCompito(id, "tornante_off/offensivo"), "compito dato")
	eq(c.istruzioni(id), {"compito": "tornante_off/offensivo", "spinta": "sovrapposizione", "palla_fascia": "fondo", "marcatura": "stretta"},
		"il compito mette con la palla e fase offensiva; la fase difensiva scelta resta (Luis 2026-12-12)")
	check(not c.setCompito(id, "rapace/offensivo"), "compito di un altro ruolo rifiutato")
	check(not c.setCompito(id, "tornante/boh"), "modo sconosciuto rifiutato")
	check(c.setIstruzione(id, "marcatura", "equilibrato"), "poi le istruzioni si cambiano una per una")
	var c2 := Carriera.new()
	c2.percorso = SALVA
	c2.load()
	eq(c2.istruzioni(id), {"compito": "tornante_off/offensivo", "spinta": "sovrapposizione", "palla_fascia": "fondo"}, "ricaricato dal salvataggio")
	var t := c2.squadraPartita()
	for q: Dictionary in t.players:
		if str(q.get("id")) == str(id):
			eq((q.get("istr") as Dictionary).get("compito"), "tornante_off/offensivo", "nella copia per la partita")
	check(c2.setCompito(id, ""), "Standard")
	eq(c2.istruzioni(id), {}, "Standard: con la palla e fase offensiva equilibrate")
	check(c2.setCompito(id, "tornante_off/offensivo"), "di nuovo il compito")
	eq(c2.istruzioni(id).get("marcatura"), "copre", "fase difensiva di mezzo: prende quella del compito")
	# in panchina niente compito
	var panchinaro: Variant = null
	for p: Dictionary in c2.s.squad:
		if not c2.s.lineup.has(p.id):
			panchinaro = p.id
			break
	check(panchinaro != null and not c2.setCompito(panchinaro, "terzino/versatile"), "panchinaro rifiutato")
	_fine()
	return done()


func test_il_compito_cambia_la_forma_delle_zone() -> bool:
	# terzino sinistro: il tornante offensivo copre tutta la fascia, il falso difensore con la palla va in mezzo
	var base_a := ZoneS.caselle_ruolo("TS", -0.8, {}, true)
	var off := ZoneS.caselle_ruolo("TS", -0.8, {"compito": "tornante_off/offensivo"}, false)
	check(off.has(Vector2i(0, 5)) and not off.has(Vector2i(0, 0)), "tornante offensivo: senza palla in alto sulla fascia")
	var falso := ZoneS.caselle_ruolo("TS", -0.8, {"compito": "falso/difensivo"}, true)
	check(falso.has(Vector2i(2, 1)) and not falso.has(Vector2i(0, 4)), "falso difensore: con la palla al centro")
	check(base_a != falso, "diverso dalla forma di sempre")
	# a destra è lo specchio
	for v: Vector2i in ZoneS.caselle_ruolo("TD", 0.8, {"compito": "falso/difensivo"}, true):
		check(falso.has(Vector2i(4 - v.x, v.y)), "speculare %s" % v)
	# punta: il rapace resta in alto, il falso 9 arretra
	var rapace := ZoneS.caselle_ruolo("ATT", 0.0, {"compito": "rapace/offensivo"}, false)
	eq(rapace, [Vector2i(2, 5)], "rapace offensivo: solo l'area avversaria")
	check(ZoneS.caselle_ruolo("ATT", 0.0, {"compito": "falso9/costruzione"}, true).has(Vector2i(2, 3)), "falso 9 a trequarti")
	# le istruzioni di zona spostano ancora le caselle del compito
	var con := ZoneS.caselle_ruolo("ATT", 0.0, {"compito": "falso9/costruzione", "movimento": "incontro"}, true)
	check(con.has(Vector2i(2, 2)), "viene incontro: una fascia più giù")
	# il compito di un altro ruolo non conta: forma di sempre
	eq(ZoneS.caselle_ruolo("DC", -0.3, {"compito": "rapace/offensivo"}, false), ZoneS.caselle_ruolo("DC", -0.3, {}, false), "compito sbagliato ignorato")
	return done()


func test_in_partita_le_zone_seguono_il_compito() -> bool:
	var c := _carriera()
	var i_a := -1
	for i in 11:
		if String(c.ruoliPosti()[i]) == "ATT":
			i_a = i
			break
	check(i_a >= 0, "c'è una punta")
	check(c.setCompitoPosto(i_a, "rapace/offensivo"), "compito al posto")
	var mia := c.squadraPartita()
	var avv := c.avversarioPartita(c.team(c.s.divs[2][1]))
	var m := SimMatchScript.new({"seed": 9, "halfLen": 150, "human": [false, false], "teams": [mia, avv], "kickoff": 0,
		"rifiniture": true, "attacco": true, "cervello": true, "zone": true})
	var p: R.Player = m.team(0)[i_a]
	eq(m.caselle(p, false), [Vector2i(m.colonna(p.bx * C.HW), 5)], "in partita la punta senza palla resta nell'area avversaria")
	eq(Istr.di(p.src.get("istr"), "movimento"), "profondita", "e attacca la profondità")
	m.dispose()
	_fine()
	return done()
