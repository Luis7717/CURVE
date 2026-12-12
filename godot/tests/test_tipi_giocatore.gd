# Tipi di giocatore (Luis 2026-12-11, "statistiche più credibili: profili per tipo di giocatore", sim/ruoli.gd TIPI):
# - ogni ruolo di movimento ha almeno 3 tipi, ognuno con punti forti e deboli su statistiche vere;
# - modella() col tipo: valutazione uguale a quella senza tipo, punti forti davvero più alti e deboli più bassi;
# - rosa nuova: tutti tranne il portiere hanno un tipo, il campione no; più tipi diversi nella stessa rosa;
# - tipo_di(): "" per chi non ha tipo o ha cambiato ruolo.
extends "test_base.gd"

const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const Salv := preload("res://scripts/carriera/salvataggio.gd")
const Ruoli := preload("res://sim/ruoli.gd")
const Sotto := preload("res://sim/sottostat.gd")
const JS := preload("res://scripts/carriera/js.gd")
const Pacchetti := preload("res://scripts/carriera/pacchetti.gd")
const DIR := "user://test_tipi_giocatore/"
const N := 60


func _chiavi_valide() -> Dictionary:
	var ok := {"tes": true}
	for g: String in Sotto.GRUPPI:
		for k: String in Sotto.GRUPPI[g]:
			ok[k] = true
	return ok


func test_ogni_ruolo_ha_tipi_con_forti_e_deboli() -> bool:
	var ok := _chiavi_valide()
	for r: String in Ruoli.TUTTI:
		if r == "P":
			check(Ruoli.tipi(r).is_empty(), "il portiere non ha tipi")
			continue
		var tt := Ruoli.tipi(r)
		check(tt.size() >= 3, "%s: almeno 3 tipi (%d)" % [r, tt.size()])
		for nome: String in tt:
			var su := 0
			var giu := 0
			for k: String in tt[nome]:
				check(ok.has(k), "%s/%s: %s è una statistica vera" % [r, nome, k])
				if int(tt[nome][k]) > 0:
					su += 1
				else:
					giu += 1
			check(su >= 2 and giu >= 2, "%s/%s: punti forti e deboli" % [r, nome])
	return done()


func _nuovo(i: int, g: String) -> Dictionary:
	var p := CarrieraScript.genPlayer(JS.rng32(1000 + i), g, 70.0, i)
	Sotto.crea(p, JS.rng32(5000 + i))
	return p


func test_tipo_non_cambia_la_valutazione_e_si_vede_nelle_statistiche() -> bool:
	for r: String in ["TD", "DC", "CDC", "CC", "ES", "COC", "AS", "ATT"]:
		var g := Ruoli.gruppo(r)
		var tt := Ruoli.tipi(r)
		var diff := {} # tipo → somma di (statistica col tipo − senza) sui suoi punti forti e deboli
		var conta := {}
		for i in N:
			var senza := _nuovo(i, g)
			var con := senza.duplicate(true)
			Ruoli.modella(senza, r, JS.rng32(9000 + i))
			Ruoli.modella(con, r, JS.rng32(9000 + i), JS.rng32(7000 + i))
			eq(Ruoli.overall(con), Ruoli.overall(senza), "%s %d: valutazione uguale col tipo" % [r, i])
			eq(con.get("ruolo2"), senza.get("ruolo2"), "%s %d: seconda scelta uguale" % [r, i])
			check(not senza.has("tipo"), "%s %d: senza generatore niente tipo" % [r, i])
			var t := Ruoli.tipo_di(con)
			check(tt.has(t), "%s %d: tipo del ruolo (%s)" % [r, i, t])
			if t == "":
				continue
			conta[t] = int(conta.get(t, 0)) + 1
			var forti := 0.0
			var deboli := 0.0
			for k: String in tt[t]:
				var d := Ruoli._stat(con, k) - Ruoli._stat(senza, k)
				if int(tt[t][k]) > 0:
					forti += d
				else:
					deboli += d
			diff[t] = (diff.get(t, Vector2.ZERO) as Vector2) + Vector2(forti, deboli)
		for t: String in tt:
			check(int(conta.get(t, 0)) >= 5, "%s: il tipo %s esce (%d su %d)" % [r, t, int(conta.get(t, 0)), N])
			if conta.has(t):
				var m: Vector2 = diff[t] / float(conta[t])
				check(m.x > 4.0, "%s/%s: punti forti più alti (%.1f)" % [r, t, m.x])
				check(m.y < -4.0, "%s/%s: punti deboli più bassi (%.1f)" % [r, t, m.y])
	return done()


func test_rosa_nuova_coi_tipi_e_campione_senza() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + "rosa.json"
	Salv.cancella(c.percorso)
	c.create("Prova Tipi", 2, 77)
	var tipi := {}
	for p: Dictionary in c.s.squad:
		if p.ruolo == "P":
			eq(Ruoli.tipo_di(p), "", "%s: il portiere non ha tipo" % p.name)
		else:
			check(Ruoli.tipo_di(p) != "", "%s (%s): ha un tipo" % [p.name, p.ruolo])
			tipi[Ruoli.tipo_di(p)] = true
	check(tipi.size() >= 10, "tanti tipi diversi in rosa (%d)" % tipi.size())
	var ch: Dictionary = c.addChampion({"name": "Campione", "ruolo": "ATT", "look": {}, "num": 9})
	check(not ch.has("tipo"), "il campione senza scelta non ha tipo")
	var ch2: Dictionary = c.addChampion({"name": "Boa", "ruolo": "ATT", "look": {}, "num": 9, "tipo": "Prima punta"})
	eq(Ruoli.tipo_di(ch2), "Prima punta", "campione col tipo scelto nell'editor")
	# (la valutazione uguale col tipo la controlla test_tipo_non_cambia_la_valutazione...: ogni campione nasce diverso)
	var ch3: Dictionary = c.addChampion({"name": "X", "ruolo": "ATT", "look": {}, "num": 9, "tipo": "Regista"})
	check(not ch3.has("tipo"), "tipo di un altro ruolo: niente tipo")
	c.reset()
	return done()


func test_tipo_di_vuoto_senza_tipo_o_con_altro_ruolo() -> bool:
	var p := _nuovo(1, "A")
	Ruoli.modella(p, "ATT", JS.rng32(1), JS.rng32(2))
	check(Ruoli.tipo_di(p) != "", "ha un tipo da attaccante")
	var vecchio := p.duplicate(true)
	vecchio.erase("tipo")
	eq(Ruoli.tipo_di(vecchio), "", "salvataggio vecchio: nessun tipo")
	p["ruolo"] = "DC"
	eq(Ruoli.tipo_di(p), "", "cambiato ruolo: il tipo da attaccante non vale")
	var s := _nuovo(2, "D")
	Ruoli.modella(s, "TS", JS.rng32(3), JS.rng32(4))
	check(Ruoli.tipi("TD").has(Ruoli.tipo_di(s)), "terzino sinistro: tipi del destro")
	return done()


# ruolo e tipo del campione dal menu Aspetto (Luis 2026-12-11): stessa valutazione nel ruolo nuovo, statistiche
# spostate dove servono, seconda scelta rifatta, mai da o verso la porta
func test_campione_cambia_ruolo_e_tipo() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + "cambio.json"
	Salv.cancella(c.percorso)
	c.create("Prova Cambio", 2, 77)
	var ch: Dictionary = c.addChampion({"name": "Boa", "ruolo": "ATT", "look": {}, "num": 9, "tipo": "Prima punta"})
	var ovr := CarrieraScript.overall(ch)
	var tes := Ruoli._stat(ch, "tes")
	check(c.setRuoloCampione(ch.id, "ATT", "Punta veloce"), "solo il tipo")
	eq(CarrieraScript.overall(ch), ovr, "stessa valutazione col tipo nuovo")
	eq(Ruoli.tipo_di(ch), "Punta veloce", "tipo cambiato")
	check(Ruoli._stat(ch, "tes") < tes - 8, "meno forte di testa (%d → %d)" % [tes, Ruoli._stat(ch, "tes")])
	var ctr := Ruoli._stat(ch, "ctr")
	check(c.setRuoloCampione(ch.id, "DC", "Marcatore"), "da attaccante a difensore")
	eq([ch.ruolo, ch.pos], ["DC", "D"], "ruolo e linea nuovi")
	eq(CarrieraScript.overall(ch), ovr, "stessa valutazione da difensore")
	check(Ruoli._stat(ch, "ctr") > ctr + 15, "contrasto molto più alto (%d → %d)" % [ctr, Ruoli._stat(ch, "ctr")])
	check(Ruoli.valido(ch.get("ruolo2")) and ch.ruolo2 != "DC", "seconda scelta rifatta (%s)" % ch.get("ruolo2"))
	check(not c.setRuoloCampione(ch.id, "P", ""), "mai in porta")
	eq(ch.ruolo, "DC", "resta difensore")
	var altro: Dictionary = c.s.squad.filter(func(p: Dictionary) -> bool: return not p.get("champ", false) and p.ruolo != "P")[0]
	check(not c.setRuoloCampione(altro.id, "ATT", ""), "solo il campione")
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	check(c2.load(), "si ricarica")
	eq(Ruoli.tipo_di(c2.player(ch.id)), "Marcatore", "salvato")
	c.reset()
	return done()


# giocatori dei salvataggi di prima (Luis 2026-12-12): tipo più vicino alle statistiche, valutazione uguale, seconde
# scelte secondo la rarità, una volta sola; il campione resta com'è
func test_rosa_di_prima_prende_tipi_e_seconde() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + "prima.json"
	Salv.cancella(c.percorso)
	c.create("Prova Prima", 2, 91)
	c.addChampion({"name": "Campione", "ruolo": "TD", "look": {}, "num": 7})
	var ovr := {}
	var alza := 0
	for p: Dictionary in c.s.squad: # qualche argento, oro e fuoriclasse (la rosa nuova è tutta bronzo)
		if not p.get("champ", false) and p.ruolo != "P" and alza < 6:
			for k: String in p.sub:
				p.sub[k] = mini(99, int(p.sub[k]) + 8 + 6 * alza)
			Sotto.ricalcola(p)
			alza += 1
	for p: Dictionary in c.s.squad:
		if not p.get("champ", false):
			for k: String in ["tipo", "seconde", "nSeconde"]:
				p.erase(k)
			p["ruolo2"] = Ruoli.SECONDE.get(p.ruolo, [null])[0] if Ruoli.SECONDE.get(p.ruolo) is Array else p.get("ruolo2")
		ovr[p.id] = CarrieraScript.overall(p)
	c.s.erase("tipiRosa")
	c.novita()
	eq(c.s.get("tipiRosa"), true, "fatto una volta")
	var visti := {}
	for p: Dictionary in c.s.squad:
		eq(CarrieraScript.overall(p), ovr[p.id], "%s: stessa valutazione" % p.name)
		if p.get("champ", false):
			check(not p.has("tipo"), "il campione non prende un tipo")
			continue
		if p.ruolo == "P":
			continue
		check(Ruoli.tipo_di(p) != "", "%s (%s) ha un tipo" % [p.name, p.ruolo])
		var attese := int(Pacchetti.SECONDE_RARITA[Pacchetti.rarita(ovr[p.id])])
		eq(Ruoli.seconde_di(p).size(), attese, "%s %d: seconde secondo la rarità" % [p.name, ovr[p.id]])
		visti[Pacchetti.rarita(ovr[p.id])] = true
	check(visti.size() >= 2, "rarità diverse nella rosa (%s)" % [visti.keys()])
	var copia: Array = c.s.squad.duplicate(true)
	c.novita()
	eq(c.s.squad, copia, "la seconda volta non cambia niente")
	# tipo scelto dalle statistiche: un ATT fortissimo di testa e lento diventa Prima punta
	var att: Dictionary = c.s.squad.filter(func(p: Dictionary) -> bool: return p.ruolo == "ATT" and not p.get("champ", false))[0]
	att.erase("tipo")
	for k: String in ["ele", "frz"]:
		att.sub[k] = 95
	att["tes"] = 95
	for k: String in ["vmax", "acc", "agi", "drb"]:
		att.sub[k] = 40
	eq(Ruoli.tipo_adatto(att), "Prima punta", "testa e forza = Prima punta")
	c.reset()
	return done()
