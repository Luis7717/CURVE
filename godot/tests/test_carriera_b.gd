# Carriera, fase B (solo Godot): campione che cresce giocando (crescita.gd + conta_giocatori.gd), obiettivi della
# dirigenza e rivale/derby (dirigenza.gd), forma e infortuni tra le partite (forma.gd), salvataggi vecchi.
extends "test_base.gd"

const JS := preload("res://scripts/carriera/js.gd")
const Salv := preload("res://scripts/carriera/salvataggio.gd")
const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const Crescita := preload("res://scripts/carriera/crescita.gd")
const CrescitaOb := preload("res://scripts/carriera/crescita_obiettivi.gd")
const Forma := preload("res://scripts/carriera/forma.gd")
const Dirigenza := preload("res://scripts/carriera/dirigenza.gd")
const Conta := preload("res://scripts/partita/conta_giocatori.gd")
const Sotto := preload("res://sim/sottostat.gd")
const DIR := "user://prove_carriera/"


func _nuova(nome_file: String, seme: int = 91) -> CarrieraScript:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + nome_file
	Salv.cancella(c.percorso)
	c.create("Prova Fase B", 3, seme)
	return c


static func _campione(c: CarrieraScript) -> Dictionary:
	return c.addChampion({"name": "Campione", "pos": "A", "look": {}, "num": 10})


# ---------------------------------------------------------------- 6. crescita del campione
func test_crescita_lenta_con_tetto_e_eta() -> bool:
	var g := Crescita.progresso({"gol": 10, "tiri": 30, "dribbling": 2}, 20)
	near(g.fin, Crescita.PER_PARTITA_MAX, 1e-9, "finalizzazione: al massimo 1 a partita anche con tanti gol")
	near(g.drb, 0.3, 1e-9, "dribbling: 2 riusciti = +0,3")
	check(not g.has("ctr"), "niente contrasti = niente contrasto")
	var vecchio := Crescita.progresso({"dribbling": 2}, 32)
	check(vecchio.drb < g.drb * 0.5, "a 32 anni si cresce molto meno (%.3f)" % vecchio.drb)
	return done()


func test_crescita_si_accumula_e_sale_di_un_punto() -> bool:
	var p := {"id": 7, "age": 20, "pos": "A", "vel": 50, "fis": 50, "dri": 98, "tir": 60, "dif": 30, "pas": 50, "por": 12, "tes": 50}
	Sotto.crea(p, JS.rng32(3))
	p.sub.fin = 60
	p.sub.drb = 98
	Sotto.ricalcola(p)
	var pr := {}
	var su := 0
	for i in 3: # 3 partite con 1 gol, 2 in porta e 2 tiri: finalizzazione 3 × (0,5 + 0,2) = 2,1 → +2
		var righe := Crescita.applica(p, {"gol": 1, "in_porta": 2, "tiri": 2}, pr)
		for r: Dictionary in righe:
			su += int(r.su)
	eq(int(p.sub.fin), 62, "finalizzazione salita di 2")
	eq(su, 2, "+2 in tutto")
	near(float(pr["7"].fin), 0.1, 1e-6, "il resto resta da parte")
	for i in 30:
		Crescita.applica(p, {"dribbling": 9}, pr)
	eq(int(p.sub.drb), 99, "mai oltre 99")
	eq(int(p.dri), int(roundf((int(p.sub.agi) + int(p.sub.ctl) + int(p.sub.drb) + int(p.sub.equ)) / 4.0)), "la grande è la media delle sue")
	eq(Crescita.testo({"nome": "Tiro", "su": 1, "parte": 0.4}), "Tiro +1", "testo col punto")
	eq(Crescita.testo({"nome": "Tiro", "su": 0, "parte": 0.3}), "Tiro +0,3", "testo col progresso")
	return done()


func test_conteggi_dagli_eventi_del_motore() -> bool:
	var a := _gioc(0, 1)
	var b := _gioc(0, 2)
	var o := _gioc(1, 99)
	var gk := _gioc(1, 98)
	var k := Conta.new(0)
	var m := {"players": [a, b, o, gk], "events": [
		{"type": "kick", "p": a, "kind": "ground"}, {"type": "control", "p": b},           # passaggio riuscito di a
		{"type": "kick", "p": b, "kind": "ground"}, {"type": "control", "p": o},           # passaggio di b intercettato
		{"type": "kick", "p": o, "kind": "loft"}, {"type": "control", "p": a},             # a intercetta
		{"type": "dribble", "p": a, "o": o, "ok": true}, {"type": "dribble", "p": a, "o": o, "ok": false},
		{"type": "burst", "p": a, "o": o}, {"type": "tackle", "p": b, "on": o}, {"type": "aerial", "p": b, "o": o},
		{"type": "kick", "p": a, "kind": "shot"}, {"type": "save", "p": gk, "catch": true},  # tiro in porta parato
		{"type": "kick", "p": a, "kind": "header", "clear": true},                         # respinta: niente tiro
		{"type": "kick", "p": a, "kind": "volley"},
		{"type": "goal", "team": 0, "scorer": a, "assist": b, "og": false, "minute": 30}]}
	k.leggi(m)
	a.x += 2.0
	m.events = []
	k.leggi(m)
	var c := k.per_giocatore()
	eq(c["1"].get("passaggi", 0), 1, "passaggi riusciti di a")
	eq(c["1"].get("intercetti", 0), 1, "intercetti di a")
	eq(c["1"].get("dribbling", 0), 1, "solo i dribbling riusciti")
	eq(c["1"].get("scatti", 0), 1, "scatti")
	eq(c["1"].get("tiri", 0), 2, "tiri (la respinta di testa non conta)")
	eq(c["1"].get("in_porta", 0), 2, "in porta: parata + gol")
	eq(c["1"].get("gol", 0), 1, "gol")
	near(float(c["1"].get("km", 0)), 0.002, 1e-9, "2 m corsi")
	eq(c["2"].get("passaggi", 0), 0, "il passaggio intercettato non conta")
	eq(c["2"].get("assist", 0), 1, "assist")
	eq(c["2"].get("contrasti", 0), 1, "contrasti")
	eq(c["2"].get("testa", 0), 1, "contrasti aerei vinti")
	check(not c.has("99") and not c.has("98"), "gli avversari non si contano")
	return done()


static func _gioc(team: int, id: int) -> R.Player:
	var p := R.Player.new()
	p.team = team
	p.src = {"id": id, "name": "G%d" % id}
	return p


func test_dopo_partita_il_campione_cresce_con_gli_obiettivi_del_ruolo() -> bool:
	var c := _nuova("crescita.json")
	var ch := _campione(c)
	var ruolo := str(ch.get("ruolo", "ATT"))
	var scala: Array = CrescitaOb.scale_di(ruolo)[0] # la prima scala del suo ruolo
	var k: String = scala[0]
	var st: String = scala[1][0]
	var prima := int(Sotto.valore(ch, st)) if st != "tes" else int(ch.tes)
	var altre := {}
	for q: String in Sotto.NOMI:
		if not (scala[1] as Array).has(q):
			altre[q] = int(Sotto.valore(ch, q))
	# una partita sotto la prima soglia: niente cresce (Luis 2026-12-22: "non più dopo ogni partita")
	var res := c.finishMatch(0, 1, [])
	res = c.dopoPartita(res, {"gol_a": 0, "gol_b": 1, "me": 0, "conteggi": {str(ch.id): {k: CrescitaOb.soglia(k, 1) - 1, "tiri": 9, "dribbling": 1, "scatti": 1, "km": 1}}})
	eq(res.crescita.fatti, [], "nessun obiettivo raggiunto")
	eq(res.crescita.righe, [], "niente cresce")
	# arrivato alla prima soglia: livello 1, +1 alle sue statistiche e a nessun'altra
	res = c.finishMatch(0, 1, [])
	res = c.dopoPartita(res, {"gol_a": 0, "gol_b": 1, "me": 0, "conteggi": {str(ch.id): {k: 1}}})
	eq(res.crescita.fatti, [CrescitaOb.testo(k, CrescitaOb.soglia(k, 1))], "obiettivo raggiunto (%s)" % str(res.crescita.fatti))
	var ora := int(Sotto.valore(ch, st)) if st != "tes" else int(ch.tes)
	eq(ora, mini(prima + 1, 99), "%s +1" % st)
	for q: String in altre:
		if q != "tes":
			eq(int(Sotto.valore(ch, q)), altre[q], "%s non cambia" % q)
	eq(int(c.s.crescitaCampione.livelli[k]), 1, "livello salvato nello stato")
	c.reset()
	return done()


func test_obiettivi_del_campione_incrementali_e_del_ruolo() -> bool:
	eq([CrescitaOb.soglia("gol", 1), CrescitaOb.soglia("gol", 2), CrescitaOb.soglia("gol", 3), CrescitaOb.soglia("gol", 4)], [1, 3, 6, 10], "soglie sempre più alte")
	eq(CrescitaOb.soglia("passaggi", 2), 45, "col passo dei passaggi")
	var chiavi := func(r: String) -> Array: return CrescitaOb.scale_di(r).map(func(x: Array) -> String: return x[0])
	check((chiavi.call("ATT") as Array).has("gol"), "la punta cresce coi gol")
	check(not (chiavi.call("DC") as Array).has("gol"), "il centrale no")
	check((chiavi.call("DC") as Array).has("contrasti"), "il centrale coi contrasti")
	check((chiavi.call("P") as Array).has("parate"), "il portiere con le parate")
	eq(chiavi.call("TS"), chiavi.call("TD"), "terzino sinistro come il destro")
	for r: String in CrescitaOb.SCALE:
		for sc: Array in CrescitaOb.SCALE[r]:
			check(CrescitaOb.CONTI.has(sc[0]), "%s: conteggio %s noto" % [r, sc[0]])
			for q: String in sc[1]:
				check(Sotto.NOMI.has(q), "%s: statistica %s nota" % [r, q])
	# tanti in una partita: più livelli insieme
	var s := {}
	var p := {"id": 1, "ruolo": "ATT", "tes": 50, "vel": 60, "fis": 60, "dri": 60, "tir": 60, "dif": 40, "pas": 60, "por": 20}
	var r1 := CrescitaOb.dopo_partita(s, p, {"gol": 6})
	eq(r1.fatti.size(), 3, "6 gol = livelli 1, 2 e 3")
	eq(int(s.crescitaCampione.livelli.gol), 3, "livello 3")
	var el := CrescitaOb.elenco(s, p)
	eq(el[0].soglia, 10, "prossima soglia 10 gol")
	return done()


# ---------------------------------------------------------------- 7. obiettivi della dirigenza
func test_obiettivo_dalla_forza_della_squadra() -> bool:
	eq(Dirigenza.tipo_per(2, 1), "promozione", "la più forte in Terza: promozione")
	eq(Dirigenza.tipo_per(1, 4), "meta", "quarta in Seconda: metà classifica")
	eq(Dirigenza.tipo_per(1, 9), "salvezza", "tra le ultime: salvezza")
	eq(Dirigenza.tipo_per(0, 1), "titolo", "la più forte in Prima: titolo")
	eq(Dirigenza.posto_forza(60, [70, 60, 50]), 3, "a pari forza conto prima le altre")
	var ok := Dirigenza.valuta({"tipo": "meta", "posto": 5}, 3, 140, 100)
	check(ok.riuscito and ok.soldi == 420, "metà classifica raggiunta: +3 × 140 (%d)" % ok.soldi)
	var ko := Dirigenza.valuta({"tipo": "promozione", "posto": 2}, 6, 140, 100)
	check(not ko.riuscito and ko.soldi == -100, "mancata: penalità, ma la cassa non va sotto zero (%d)" % ko.soldi)
	var c := _nuova("obiettivo.json")
	var ob := c.obiettivo()
	eq(int(ob.stagione), 1, "obiettivo della prima stagione già alla creazione")
	check(Dirigenza.TIPI.has(ob.tipo), "tipo valido: " + str(ob.get("tipo")))
	c.reset()
	return done()


func test_fine_stagione_premio_o_penalita_e_obiettivo_nuovo() -> bool:
	var c := _nuova("stagione.json")
	var tot_derby := 0
	var res := {}
	for i in c.giornate():
		var nm: Dictionary = c.nextMatch()
		var derby := c.isDerby(nm.opp)
		var soldi_prima: int = c.s.money
		res = c.finishMatch(3, 0, [])
		var dopo_fm: int = c.s.money
		res = c.dopoPartita(res, {"gol_a": 3, "gol_b": 0, "me": 0, "derby": derby})
		if derby:
			tot_derby += 1
			eq(c.s.money - dopo_fm, Dirigenza.premio_derby(CarrieraScript.DIV_INCOME[2], 3, 0) + (int(res.obiettivo.soldi) if res.has("obiettivo") else 0), "premio del derby vinto")
		check(soldi_prima != c.s.money, "soldi cambiati")
	eq(tot_derby, 2, "due derby in stagione (andata e ritorno)")
	check(res.has("season") and res.has("obiettivo"), "a fine stagione c'è il giudizio della dirigenza")
	check(res.season.has("obiettivo"), "anche nel risultato della stagione (schermata di fine stagione)")
	check(res.obiettivo.riuscito and int(res.obiettivo.soldi) > 0, "tutte vinte: obiettivo raggiunto, premio %d" % int(res.obiettivo.soldi))
	eq(int(c.obiettivo().stagione), 2, "obiettivo nuovo per la stagione 2")
	eq(c.div(), 1, "promossi in Seconda")
	check(c.s.divs[1].has(c.s.rivale), "rivale nuova nella nuova divisione: " + str(c.s.rivale))
	c.reset()
	return done()


# ---------------------------------------------------------------- 8. rivalità e derby
func test_rivale_stabile_della_stessa_divisione() -> bool:
	var c := _nuova("rivale.json")
	var riv: String = c.s.rivale
	check(riv != "" and c.s.divs[c.div()].has(riv), "rivale nella mia divisione")
	var teams := {"a": {"rating": 50}, "b": {"rating": 58}, "c": {"rating": 62}}
	eq(Dirigenza.scegli_rivale("", ["a", "b", "c"], teams, 60), "c", "forza più vicina (a pari distanza la più forte)")
	eq(Dirigenza.scegli_rivale("a", ["a", "b", "c"], teams, 60), "a", "quella di prima resta")
	c.novita()
	eq(c.s.rivale, riv, "stabile tra un controllo e l'altro")
	check(c.isDerby(c.team(riv)) and not c.isDerby({"id": "amico"}), "isDerby")
	c.reset()
	return done()


func test_derby_pubblico_e_audio_piu_rumorosi() -> bool:
	var AudioPartita: GDScript = load("res://scripts/partita/audio_partita.gd")
	var a: Node = AudioPartita.new()
	a.folla(0.2)
	var normale: float = a._folla_meta
	a.derby = true
	a.folla(0.2)
	check(a._folla_meta > normale * 1.2, "derby: pubblico più forte (%.3f contro %.3f)" % [a._folla_meta, normale])
	check(a.CORO_OGNI_DERBY.y < a.CORO_OGNI.x, "derby: cori più frequenti")
	a.free()
	var Pubblico: GDScript = load("res://scripts/stadio/pubblico.gd")
	var pb: Node3D = Pubblico.new()
	pb.derby = true
	pb.aggiorna(5.0) # passa il primo coro
	check(pb.stato(0).x > Pubblico.BASE.x, "derby: tifosi più in piedi")
	pb.free()
	return done()


# ---------------------------------------------------------------- 9. forma e infortuni
func test_infortuni_con_seme_e_durata_in_giornate() -> bool:
	var squad := [{"id": 1, "name": "A", "fis": 60}]
	var inf := {}
	var nuovi := Forma.giornata(squad, [1], inf, func() -> float: return 0.0)
	eq(nuovi.size(), 1, "con un numero piccolo si fa male")
	var g := int(inf["1"])
	check(g >= 1 and g <= 2, "durata 1..2 giornate col primo numero (%d)" % g)
	Forma.giornata(squad, [], inf, func() -> float: return 0.99)
	eq(int(inf.get("1", 0)), g - 1, "una giornata saltata")
	# due carriere uguali = stessi infortuni
	var a := _stagione_infortuni(31)
	var b := _stagione_infortuni(31)
	eq(str(a), str(b), "stessi infortuni con lo stesso seme")
	note("infortuni in una stagione senza turni di riposo: %d" % a.size())
	return done()


func _stagione_infortuni(seme: int) -> Array:
	var c := _nuova("inf_%d.json" % seme, seme)
	var tutti: Array = []
	for i in c.giornate() - 1:
		var res := c.dopoPartita(c.finishMatch(1, 1, []), {"gol_a": 1, "gol_b": 1, "me": 0})
		for x: Dictionary in res.infortuni:
			tutti.append([i, x.id, x.giornate])
	c.reset()
	return tutti


func test_infortunati_fuori_dalla_formazione() -> bool:
	var c := _nuova("rosa.json")
	var titolare: int = c.s.lineup[9]
	c.s.infortuni[str(titolare)] = 2
	var cambi := c.schieraSani()
	check(not c.s.lineup.has(titolare), "l'infortunato esce dalla formazione")
	eq(cambi.size(), 1, "un cambio della CPU")
	var lineup_prima: Array = c.s.lineup.duplicate()
	c.swap(c.s.lineup[9], titolare)
	eq(c.s.lineup, lineup_prima, "un infortunato non può entrare con uno scambio")
	check(c.entraInfortunato(c.s.lineup[0], titolare), "entraInfortunato")
	var t := c.squadraPartita()
	eq(t.players.size(), 11, "11 titolari")
	check(t.players.all(func(p: Dictionary) -> bool: return c.infortunio(p.id) == 0), "nessun infortunato in campo")
	check(not t.bench.any(func(p: Dictionary) -> bool: return p.id == titolare), "né in panchina")
	c.autoLineup()
	check(not c.s.lineup.has(titolare), "neanche i Migliori 11 lo schierano")
	c.reset()
	return done()


# ---------------------------------------------------------------- salvataggio
func test_salvataggio_vecchio_senza_campi_nuovi_si_carica() -> bool:
	var c := _nuova("vecchio.json")
	var st: Dictionary = c.s.duplicate(true)
	for k: String in CarrieraScript.CHIAVI_GODOT:
		st.erase(k)
	Salv.scrivi(c.percorso, st) # file versione 1 come prima della fase B
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	check(c2.load(), "il salvataggio vecchio si carica")
	for k: String in CarrieraScript.CHIAVI_GODOT:
		check(c2.s.has(k), "campo nuovo %s con valore predefinito" % k)
	eq(c2.infortunio(c2.s.squad[0].id), 0, "nessun infortunio")
	check(c2.s.divs[c2.div()].has(c2.s.rivale), "rivale scelta")
	var res := c2.dopoPartita(c2.finishMatch(1, 0, []), {"gol_a": 1, "gol_b": 0, "me": 0})
	check(res.has("infortuni"), "e si gioca come prima")
	c.reset()
	return done()


# Luis 2026-12-02: "mettimelo fisso a 1 minuto". Carriera nuova a 1:00; salvataggio vecchio a 2:30 passa a 1:00 una
# volta sola; dopo, la durata scelta nelle Impostazioni resta
func test_tempo_fisso_a_un_minuto() -> bool:
	var c := _nuova("tempo.json")
	eq(c.s.settings.half, 60, "carriera nuova: 1:00")
	var st: Dictionary = c.s.duplicate(true)
	st.erase("tempo1min")
	st.settings.half = 150
	Salv.scrivi(c.percorso, st)
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	check(c2.load(), "salvataggio vecchio caricato")
	eq(c2.s.settings.half, 60, "salvataggio vecchio a 2:30: passa a 1:00")
	c2.s.settings.half = 240 # poi la persona sceglie 4:00
	c2.save()
	var c3 := CarrieraScript.new()
	c3.percorso = c.percorso
	check(c3.load(), "ricaricato")
	eq(c3.s.settings.half, 240, "la scelta dopo resta")
	c.reset()
	return done()


func test_salva_e_ricarica_coi_campi_nuovi() -> bool:
	var c := _nuova("andata_b.json")
	var ch := _campione(c)
	for i in 5:
		c.dopoPartita(c.finishMatch(2, 1, []), {"gol_a": 2, "gol_b": 1, "me": 0, "conteggi": {str(ch.id): {"dribbling": 2, "km": 6.4}}})
	c.s.infortuni[str(c.s.squad[2].id)] = 3
	c.schieraSani()
	c.save()
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	c2.load()
	eq(JS.diff(c2.s, c.s), "", "stato uguale dopo il caricamento")
	c.reset()
	return done()


# Luis 2026-12-17: "falli giocare sempre a energia piena, tutti". Salvataggio vecchio con giocatori stanchi: tutti pieni
func test_tutti_sempre_a_energia_piena() -> bool:
	var c := _nuova("energia_piena.json")
	for p: Dictionary in c.s.squad:
		c.s.forma[str(p.id)] = 20
	var t := c.squadraPartita()
	for p: Variant in t.players + t.bench:
		check(not p is Dictionary or not p.has("energy0"), "in partita parte con l'energia piena")
	for i in 4:
		c.dopoPartita(c.finishMatch(1, 0, []), {"gol_a": 1, "gol_b": 0, "me": 0})
	c.save()
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	c2.load()
	check(c2.s.forma.is_empty(), "la stanchezza dei salvataggi vecchi sparisce")
	Salv.cancella(c.percorso)
	return done()


# Luis 2026-11-25: "l'unico che migliora le proprie statistiche a fine partita deve essere il campione"
func test_a_fine_partita_migliora_solo_il_campione() -> bool:
	var c := _nuova("solo_campione.json")
	var ch := _campione(c)
	var prima := {}
	for p: Dictionary in c.s.squad:
		if not p.get("champ", false):
			prima[p.id] = [p.vel, p.fis, p.dri, p.tir, p.dif, p.pas, p.por, p.tes]
	for i in 10:
		var res := c.finishMatch(1, 0, [])
		for nome: Variant in res.get("grown", []):
			eq(nome, ch.name, "nell'elenco dei cresciuti solo il campione")
	for p: Dictionary in c.s.squad:
		if prima.has(p.id):
			eq([p.vel, p.fis, p.dri, p.tir, p.dif, p.pas, p.por, p.tes], prima[p.id], "%s non migliora" % p.name)
	Salv.cancella(c.percorso)
	return done()


# Luis 2026-12-05: "togli il costo di stipendio dei giocatori, ribilancia i crediti delle partite": niente stipendi,
# incasso × INCASSO_SENZA_STIPENDI della divisione; con stipendi (confronti col JS) incasso e stipendi del web
func test_niente_stipendi_e_incasso_ribilanciato() -> bool:
	var c := _nuova("stipendi.json")
	var c2 := _nuova("stipendi_web.json")
	c2.stipendi = true
	var d: int = c.div()
	var soldi: int = c.s.money
	var res := c.finishMatch(2, 0)
	var res2 := c2.finishMatch(2, 0)
	eq(int(res.wages), 0, "niente stipendi")
	check(int(res2.wages) > 0, "col web gli stipendi ci sono")
	eq(int(res.income), JS.jround(float(res2.income) * CarrieraScript.INCASSO_SENZA_STIPENDI[d]), "incasso ribilanciato")
	eq(int(c.s.money), soldi + int(res.income), "in cassa solo l'incasso")
	for k in 3:
		check(CarrieraScript.INCASSO_SENZA_STIPENDI[k] < 1.0, "incasso più basso in divisione %d" % k)
	return done()
