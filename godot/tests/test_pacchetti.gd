# Pacchetti di giocatori (scripts/carriera/pacchetti.gd, Luis 2026-12-01): crediti = soldi, benvenuto gratis una
# volta, valutazioni dentro le fasce, rarità, scarto secondo il livello, Tieni / Scarta, rosa piena, pacchetto in
# attesa che resta nel salvataggio, stessi giocatori con lo stesso seme, mercato nascosto (niente offerte).
extends "test_base.gd"

const Salv := preload("res://scripts/carriera/salvataggio.gd")
const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const Pacchetti := preload("res://scripts/carriera/pacchetti.gd")
const DIR := "user://prove_carriera/"


func _nuova(nome_file: String, seme: int = 77) -> CarrieraScript:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + nome_file
	Salv.cancella(c.percorso)
	c.create("Prova Pacchetti", 2, seme)
	return c


static func _scegli_tutti(c: CarrieraScript, tieni: bool) -> void:
	var giri := 0
	while not Pacchetti.in_attesa(c.s).is_empty() and giri < 20:
		giri += 1
		if not tieni or Pacchetti.tieni(c, 0) != "":
			Pacchetti.scarta_nuovo(c, 0)


func test_benvenuto_gratis_una_volta() -> bool:
	var c := _nuova("benvenuto.json")
	check(Pacchetti.in_vendita(c.s).has("benvenuto"), "c'è il pacchetto di benvenuto")
	var soldi := int(c.s.money)
	var l := Pacchetti.apri(c, "benvenuto")
	eq(l.size(), 5, "5 giocatori")
	eq(int(c.s.money), soldi, "gratis")
	check(not Pacchetti.in_vendita(c.s).has("benvenuto"), "dopo non c'è più")
	_scegli_tutti(c, false)
	check(Pacchetti.motivo(c, "benvenuto") != "", "non si riapre")
	c.reset()
	return done()


func test_prezzo_crediti_e_motivi() -> bool:
	var c := _nuova("prezzo.json")
	c.s.money = 250
	eq(Pacchetti.motivo(c, "argento"), "Crediti insufficienti", "450 crediti servono per l'argento")
	eq(Pacchetti.apri(c, "argento").size(), 0, "non si apre")
	eq(int(c.s.money), 250, "crediti intatti")
	var l := Pacchetti.apri(c, "bronzo")
	eq(l.size(), 3, "3 giocatori nel bronzo")
	eq(int(c.s.money), 130, "120 crediti tolti")
	eq(Pacchetti.motivo(c, "bronzo"), "Finisci prima il pacchetto aperto", "uno alla volta")
	c.reset()
	return done()


func test_valutazioni_dentro_le_fasce_e_ordinate() -> bool:
	var c := _nuova("fasce.json")
	c.s.money = 999999
	var fuori := 0
	var visti := {"bronzo": 0, "argento": 0, "oro": 0, "fuoriclasse": 0}
	for tipo: String in Pacchetti.ORDINE:
		var lo := 999
		var hi := 0
		for fasce: Array in Pacchetti.TIPI[tipo].giocatori:
			for f: Array in fasce:
				lo = mini(lo, int(f[0]))
				hi = maxi(hi, int(f[1]))
		for k in 12:
			var l := Pacchetti.apri(c, tipo)
			var prima := 999
			for p: Dictionary in l:
				var o := int(c.overall(p))
				check(o <= prima, "%s: dal più forte al più debole" % tipo)
				prima = o
				visti[Pacchetti.rarita(o)] += 1
				if not p.get("assicurato", false) and (o < lo - 1 or o > hi + 1):
					fuori += 1
					note("%s: %s valutazione %d fuori da %d-%d" % [tipo, p.name, o, lo, hi])
				check(p.get("ruolo") is String and p.get("sub") is Dictionary, "ruolo e sotto-statistiche")
			_scegli_tutti(c, false)
	eq(fuori, 0, "valutazioni dentro le fasce del pacchetto (±1)")
	check(visti.bronzo > 0 and visti.argento > 0 and visti.oro > 0, "escono bronzi, argenti e ori: %s" % str(visti))
	note("rarità uscite: %s" % str(visti))
	c.reset()
	return done()


func test_rarita_e_scarto_secondo_il_livello() -> bool:
	eq(Pacchetti.rarita(64), "bronzo", "64 bronzo")
	eq(Pacchetti.rarita(65), "argento", "65 argento")
	eq(Pacchetti.rarita(75), "oro", "75 oro")
	eq(Pacchetti.rarita(85), "fuoriclasse", "85 fuoriclasse")
	eq(Pacchetti.scarto_ovr(50), 10, "50 → 10 crediti")
	eq(Pacchetti.scarto_ovr(70), 96, "70 → 96 crediti")
	check(Pacchetti.scarto_ovr(85) > Pacchetti.scarto_ovr(80), "più forte = più crediti")
	# in media lo scarto vale molto meno del pacchetto
	var c := _nuova("scarto.json")
	c.s.money = 999999
	for tipo: String in Pacchetti.ORDINE:
		var tot := 0
		for k in 10:
			for p: Dictionary in Pacchetti.apri(c, tipo):
				tot += Pacchetti.scarto(c, p)
			_scegli_tutti(c, false)
		check(tot / 10.0 < float(Pacchetti.TIPI[tipo].prezzo) * 0.8, "%s: scarto medio %.0f, prezzo %d" % [tipo, tot / 10.0, Pacchetti.TIPI[tipo].prezzo])
	c.reset()
	return done()


func test_tieni_e_scarta() -> bool:
	var c := _nuova("tieni.json")
	c.s.money = 1000
	var n: int = c.s.squad.size()
	var l := Pacchetti.apri(c, "argento")
	var nome: String = l[0].name
	var cr := Pacchetti.scarto(c, l[1])
	eq(Pacchetti.tieni(c, 0), "", "tenuto")
	eq(c.s.squad.size(), n + 1, "in rosa")
	var p: Dictionary = c.s.squad[c.s.squad.size() - 1]
	eq(p.name, nome, "è lui")
	check(int(p.id) > 0 and p.get("num") != null, "id vero e numero di maglia")
	var soldi := int(c.s.money)
	eq(Pacchetti.scarta_nuovo(c, 0), cr, "scartato per i suoi crediti")
	eq(int(c.s.money), soldi + cr, "crediti aggiunti")
	eq(Pacchetti.in_attesa(c.s).size(), 1, "ne resta uno")
	Pacchetti.scarta_nuovo(c, 0)
	check(Pacchetti.stato(c.s).attesa == null, "pacchetto finito")
	# scarto dalla rosa
	soldi = int(c.s.money)
	var cr2 := Pacchetti.scarto(c, p)
	eq(Pacchetti.scarta(c, int(p.id)), "", "scartato dalla rosa")
	eq(int(c.s.money), soldi + cr2, "crediti dello scarto")
	check(c.player(p.id) == null, "non è più in rosa")
	var ch := c.addChampion({"name": "Campione", "pos": "A", "look": {}, "num": 10})
	check(Pacchetti.scarta(c, int(ch.id)) != "", "il campione non si scarta")
	c.reset()
	return done()


# rosa piena solo come il web (rosaInfinita falso): nel gioco le carte sono infinite (test_rosa_infinita.gd)
func test_rosa_piena_come_il_web() -> bool:
	var c := _nuova("piena.json")
	c.rosaInfinita = false
	c.s.money = 99999
	var giri := 0
	while c.s.squad.size() < CarrieraScript.SQUAD_MAX and giri < 30:
		giri += 1
		Pacchetti.apri(c, "bronzo")
		_scegli_tutti(c, true)
	eq(c.s.squad.size(), CarrieraScript.SQUAD_MAX, "rosa riempita coi pacchetti")
	Pacchetti.apri(c, "bronzo")
	check(Pacchetti.tieni(c, 0).begins_with("Rosa piena"), "rosa piena: non si tiene")
	eq(c.s.squad.size(), CarrieraScript.SQUAD_MAX, "resta a %d" % CarrieraScript.SQUAD_MAX)
	check(Pacchetti.scarta_nuovo(c, 0) > 0, "si può sempre scartare")
	c.reset()
	return done()


func test_attesa_resta_nel_salvataggio() -> bool:
	var c := _nuova("attesa.json")
	c.s.money = 1000
	var l := Pacchetti.apri(c, "argento")
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	check(c2.load(), "si ricarica")
	eq(Pacchetti.in_attesa(c2.s).size(), l.size(), "i giocatori aspettano ancora la scelta")
	eq(Pacchetti.tipo_in_attesa(c2.s), "argento", "tipo del pacchetto")
	eq(int(Pacchetti.stato(c2.s).aperti), 1, "un pacchetto aperto")
	eq(Pacchetti.tieni(c2, 0), "", "dopo il caricamento si tiene")
	c.reset()
	return done()


func test_stesso_seme_stessi_giocatori() -> bool:
	var a := _nuova("seme_a.json", 5)
	var b := _nuova("seme_b.json", 5)
	a.s.money = 1000
	b.s.money = 1000
	var la := Pacchetti.apri(a, "argento")
	var lb := Pacchetti.apri(b, "argento")
	eq(la.map(func(p: Dictionary) -> String: return p.name), lb.map(func(p: Dictionary) -> String: return p.name), "stessi giocatori")
	_scegli_tutti(a, false)
	var la2 := Pacchetti.apri(a, "argento")
	check(la2[0].name != la[0].name or la2[1].name != la[1].name, "il pacchetto dopo è diverso")
	a.reset()
	b.reset()
	return done()


func test_salvataggio_vecchio_e_mercato_nascosto() -> bool:
	var c := _nuova("vecchio.json")
	c.s.erase("pacchetti")
	c.novita()
	check(c.s.pacchetti is Dictionary and c.s.pacchetti.aperti == 0 and c.s.pacchetti.benvenuto == false, "valori predefiniti")
	check(not Pacchetti.MERCATO_VISIBILE, "mercato nascosto")
	var res := c.dopoPartita(c.finishMatch(1, 0, []), {"gol_a": 1, "gol_b": 0, "me": 0})
	eq(res.get("offerte"), [], "niente offerte dopo la partita")
	eq(Pacchetti.nazione({"name": "L. Ferrante"}), "Italia", "nazione dal cognome")
	eq(Pacchetti.nazione({"name": "J. Kowalski"}), "Polonia", "non più la zona (Europa dell'Est)")
	c.reset()
	return done()


# Luis 2026-12-01: "dopo il 10mo pack di ogni tipologia si trova un giocatore assicurato forte"
func test_assicurato_ogni_dieci() -> bool:
	var c := _nuova("assicurato.json")
	c.s.money = 9999999
	var soglie := {"bronzo": 70, "argento": 75, "oro": 80, "campioni": 85}
	for tipo: String in soglie:
		for k in 20:
			eq(Pacchetti.mancano(c.s, tipo), 10 - (k % 10), "%s: mancano" % tipo)
			var l := Pacchetti.apri(c, tipo)
			var ass := l.filter(func(p: Dictionary) -> bool: return p.get("assicurato", false))
			if (k + 1) % 10 == 0:
				eq(ass.size(), 1, "%s: il %d° ha l'assicurato" % [tipo, k + 1])
				check(int(c.overall(ass[0])) >= int(soglie[tipo]), "%s: assicurato da %d+ (%d)" % [tipo, soglie[tipo], int(c.overall(ass[0]))])
			else:
				eq(ass.size(), 0, "%s: %d° senza assicurato" % [tipo, k + 1])
			_scegli_tutti(c, false)
	c.reset()
	return done()


func test_weekend_speciale() -> bool:
	var c := _nuova("weekend.json")
	c.s.money = 9999999
	check(Pacchetti.weekend(6) and Pacchetti.weekend(0) and not Pacchetti.weekend(3), "sabato e domenica")
	check(not Pacchetti.in_vendita(c.s, 3).has("speciale"), "mercoledì niente Weekend")
	check(Pacchetti.in_vendita(c.s, 6).has("speciale"), "sabato c'è")
	check(Pacchetti.motivo(c, "speciale", 3) != "", "mercoledì non si apre")
	for k in 10:
		var l := Pacchetti.apri(c, "speciale", 0)
		eq(l.size(), 4, "4 giocatori")
		for p: Dictionary in l:
			check(int(c.overall(p)) >= 67, "dal 68 in su")
		if k == 9:
			check(int(c.overall(l[0])) >= 90, "il 10° Weekend: assicurato da 90+ (%d)" % int(c.overall(l[0])))
		_scegli_tutti(c, false)
	c.reset()
	return done()


# Luis: "si potenzia se lo trovi doppio, con un doppio diventa +1, poi servono 2 doppi per andare a +3, poi 3 e
# arriva a +5. Poi non sale più e si scartano"
func test_doppioni_potenziano() -> bool:
	var c := _nuova("doppioni.json")
	c.s.money = 0
	var a := Pacchetti.giocatore(c, 70, 2)
	var b := Pacchetti.giocatore(c, 70, 2)
	eq(a.name, b.name, "stesso giocatore del catalogo")
	eq(a.cid, b.cid, "stesso cid")
	check(Pacchetti.giocatore(c, 70, 3).name != a.name or Pacchetti.giocatore(c, 70, 3).ruolo != a.ruolo, "un altro indice è un altro giocatore")
	eq(int(c.overall(a)), 70, "valutazione del catalogo")
	var pk := Pacchetti.stato(c.s)
	pk.attesa = {"tipo": "argento", "giocatori": [a]}
	eq(Pacchetti.tieni(c, 0), "", "il primo entra in rosa")
	var g: Dictionary = Pacchetti.gemello(c, b)
	check(g != null, "il secondo è un doppione")
	var attesi := [71, 71, 73, 73, 73, 75]
	for i in 6:
		pk.attesa = {"tipo": "argento", "giocatori": [Pacchetti.giocatore(c, 70, 2)]}
		eq(Pacchetti.stato_carta(c, pk.attesa.giocatori[0]), "potenzia", "doppione %d: potenzia" % (i + 1))
		check(Pacchetti.tieni(c, 0) != "", "non entra due volte")
		eq(Pacchetti.potenzia(c, 0), "", "potenziato")
		eq(int(c.overall(g)), attesi[i], "dopo %d doppioni: %d" % [i + 1, attesi[i]])
	pk.attesa = {"tipo": "argento", "giocatori": [Pacchetti.giocatore(c, 70, 2)]}
	eq(Pacchetti.stato_carta(c, pk.attesa.giocatori[0]), "massimo", "al massimo")
	check(Pacchetti.potenzia(c, 0) != "", "non sale più")
	check(Pacchetti.scarta_nuovo(c, 0) > 0, "si scarta per crediti")
	eq(c.s.squad.filter(func(q: Dictionary) -> bool: return q.get("cid") == a.cid).size(), 1, "uno solo in rosa")
	c.reset()
	return done()


func test_accesso_giornaliero() -> bool:
	var c := _nuova("accesso.json")
	var soldi := int(c.s.money)
	var r := Pacchetti.accesso(c, "2026-12-01")
	eq(int(r.crediti), Pacchetti.ACCESSO_BASE, "primo giorno")
	eq(int(c.s.money), soldi + Pacchetti.ACCESSO_BASE, "crediti dati")
	check(Pacchetti.accesso(c, "2026-12-01").is_empty(), "una volta al giorno")
	eq(int(Pacchetti.accesso(c, "2026-12-02").serie), 2, "giorno dopo: serie 2")
	var tot := 0
	for g in range(3, 12):
		tot = int(Pacchetti.accesso(c, "2026-12-%02d" % g).crediti)
	eq(tot, Pacchetti.ACCESSO_MAX, "al massimo %d" % Pacchetti.ACCESSO_MAX)
	eq(int(Pacchetti.accesso(c, "2026-12-20").serie), 1, "saltato un giorno: si riparte")
	c.reset()
	return done()


# Luis 2026-12-11: "i bronzo non hanno seconde scelte, gli argento una", "agli oro dai 3 ruoli (uno principale 2 seconda posizione)", "ai campioni [fuoriclasse] dai 4
# ruoli, in modo sensato... ci sta che un td faccia ed, ad, ts" (Ruoli.SECONDE_CARTE)
func test_seconde_scelte_secondo_la_rarita() -> bool:
	const Ruoli := preload("res://sim/ruoli.gd")
	var c := _nuova("seconde.json")
	var visti := {}
	for ovr: int in [60, 70, 78, 84, 86, 92]:
		for k in Pacchetti.quanti(ovr):
			var p := Pacchetti.giocatore(c, ovr, k)
			var r := Pacchetti.rarita(int(c.overall(p)))
			var sec := Ruoli.seconde_di(p)
			if p.ruolo == "P":
				eq(sec.size(), 0, "%d:%d portiere: niente seconde" % [ovr, k])
				continue
			var atteso: int = {"bronzo": 0, "argento": 1, "oro": 2, "fuoriclasse": 3}[r]
			eq(sec.size(), atteso, "%d:%d %s %s: %d seconde %s" % [ovr, k, r, p.ruolo, atteso, sec])
			if atteso >= 1:
				var lista: Array = Ruoli.SECONDE_CARTE[p.ruolo]
				for i in sec.size():
					var v: Variant = lista[i]
					check((v is Array and (v as Array).has(sec[i])) or (v is String and sec[i] == v), "%s: %s dalla tabella" % [p.ruolo, sec[i]])
					eq(Ruoli.meno(p, sec[i]), Ruoli.MALUS_SECONDA, "%s in %s: malus della seconda scelta" % [p.ruolo, sec[i]])
					check(not Ruoli.vietato(p, sec[i]), "%s in %s: non vietato" % [p.ruolo, sec[i]])
					eq(c.livelloPosto(p, sec[i]), 1, "%s in %s: seconda scelta nel posto vuoto" % [p.ruolo, sec[i]])
			visti[atteso] = true
			if atteso == 0:
				Ruoli.sistema_seconda(p)
				eq(Ruoli.seconde_di(p).size(), 0, "bronzo: sistema_seconda non ne rimette una")
	check(visti.has(0) and visti.has(1) and visti.has(2) and visti.has(3), "visti bronzo, argento, oro e fuoriclasse")
	var td := {"id": 1, "name": "X", "pos": "D", "ruolo": "TD", "ruolo2": "ED", "seconde": ["TS", "AD"]}
	eq(Ruoli.fattore(td, "AD"), Ruoli.F_SECONDA, "TD fuoriclasse in AD: seconda scelta, non vietato")
	eq(MenuDatiScript.ruolo2_testo(td), "ED/TS/AD", "a schermo tutte le seconde")
	c.reset()
	return done()


const MenuDatiScript := preload("res://scripts/menu/menu_dati.gd")
