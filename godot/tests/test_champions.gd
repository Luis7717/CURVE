# Campionati (20 squadre dal 2026-12-01, di nuovo 10 dal 2026-12-11) e Champions (Luis 2026-12-01: "ogni categoria deve avere 20 squadre non 10"; "alla categoria
# numero uno, se la stagione prima si è arrivati tra le prime 3, si gioca la champions: le prime 3 del campionato e il
# resto squadre inedite con giocatori molto forti"). carriera.gd (nSquadre, giornate, promossi, _allarga_divisioni) e
# scripts/carriera/champions.gd.
extends "test_base.gd"

const Salv := preload("res://scripts/carriera/salvataggio.gd")
const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const Champions := preload("res://scripts/carriera/champions.gd")
const DIR := "user://prove_carriera/"


func _nuova(nome_file: String, seme: int = 31) -> CarrieraScript:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + nome_file
	Salv.cancella(c.percorso)
	c.create("Prova Champions", 3, seme)
	return c


func test_dieci_squadre_e_diciotto_giornate() -> bool:
	# Luis 2026-12-11: "riduci il numero di squadre a campionato a 10"
	var c := _nuova("dieci_nuova.json")
	for d in 3:
		eq((c.s.divs[d] as Array).size(), 10, "divisione %d: 10 squadre" % d)
	eq(c.giornate(), 18, "18 giornate")
	eq((c.s.fix[2] as Array).size(), 18, "calendario di 18 giornate")
	eq((c.s.fix[2][0] as Array).size(), 5, "5 partite a giornata")
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	check(c2.load(), "il salvataggio a 10 si ricarica")
	eq((c2.s.divs[0] as Array).size(), 10, "ricaricato a 10")
	for g in c.giornate(): # una stagione intera: promozione con 2 posti
		var res := c.finishMatch(3, 0)
		if g == c.giornate() - 1:
			check(res.get("season") is Dictionary, "fine stagione dopo 18 partite")
			eq(str(res.season.outcome), "up", "vincendo sempre si sale")
	eq(c.div(), 1, "in Seconda")
	for d in 3:
		eq((c.s.divs[d] as Array).size(), 10, "dopo la stagione ancora 10 (divisione %d)" % d)
	eq(CarrieraScript.promossi(20), 3, "3 promossi con 20 squadre")
	eq(CarrieraScript.promossi(10), 2, "2 con 10")
	c.reset()
	return done()


func test_salvataggio_a_venti_si_stringe_a_fine_stagione() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + "venti.json"
	Salv.cancella(c.percorso)
	c.nSquadre = 20 # carriera iniziata quando erano 20
	c.create("Prova Venti", 3, 8)
	eq((c.s.divs[2] as Array).size(), 20, "salvataggio a 20")
	var c2 := CarrieraScript.new() # il gioco di adesso (10) apre il salvataggio
	c2.percorso = c.percorso
	check(c2.load(), "il salvataggio a 20 si apre ancora")
	eq(c2.giornate(), 38, "la stagione in corso resta a 38 giornate")
	var fine: Dictionary = {}
	for g in 38:
		var res := c2.finishMatch(2, 0)
		if res.has("season"):
			fine = res.season
	eq(str(fine.get("outcome", "")), "up", "vincendo si sale (3 posti nella stagione a 20)")
	var tutte := {}
	for d in 3:
		eq((c2.s.divs[d] as Array).size(), 10, "stagione nuova: divisione %d a 10" % d)
		for id: String in c2.s.divs[d]:
			check(not tutte.has(id), "%s in una divisione sola" % id)
			tutte[id] = true
			check(c2.s.teams.has(id), "%s esiste" % id)
	check(c2.s.divs[1].has("me"), "io in Seconda")
	eq(c2.giornate(), 18, "stagione nuova a 18 giornate")
	eq((c2.s.fix[1] as Array).size(), 18, "calendario a 18")
	check(c2.nextMatch() != null, "si gioca la giornata 1")
	c2.finishMatch(1, 0)
	c.reset()
	return done()


func test_salvataggio_vecchio_a_dieci_si_allarga_a_fine_stagione() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + "dieci.json"
	Salv.cancella(c.percorso)
	c.nSquadre = 10
	c.create("Prova Dieci", 3, 8)
	eq((c.s.divs[2] as Array).size(), 10, "salvataggio a 10")
	eq(c.giornate(), 18, "18 giornate")
	c.nSquadre = 20 # una versione a 20 apre il salvataggio vecchio
	var c2 := CarrieraScript.new()
	c2.nSquadre = 20
	c2.percorso = c.percorso
	check(c2.load(), "il salvataggio a 10 si apre ancora")
	eq(c2.giornate(), 18, "la stagione in corso resta a 18 giornate")
	for g in 18:
		c2.finishMatch(1, 0)
	for d in 3:
		eq((c2.s.divs[d] as Array).size(), 20, "stagione nuova: divisione %d a 20" % d)
	eq(c2.giornate(), 38, "stagione nuova a 38 giornate")
	check(c2.s.teams.size() == 60, "60 squadre (%d)" % c2.s.teams.size())
	c.reset()
	return done()


func _in_prima(c: CarrieraScript) -> void:
	# porta la mia squadra in Prima Divisione (scambio con una squadra della Prima)
	var altra: String = c.s.divs[0][0]
	c.s.divs[2].erase("me")
	c.s.divs[2].append(altra)
	c.s.divs[0].erase(altra)
	c.s.divs[0].append("me")
	c.newSeason(false)


func test_champions_dopo_i_primi_tre_in_prima() -> bool:
	var c := _nuova("champions.json")
	_in_prima(c)
	check(Champions.stato(c.s) == null, "prima stagione in Prima: niente Champions")
	var fine: Dictionary = {}
	for g in c.giornate():
		var nm: Dictionary = c.nextMatch()
		check(not nm.get("coppa", false), "senza qualificazione solo campionato")
		var res := c.finishMatch(4, 0)
		if res.has("season"):
			fine = res.season
	eq(int(fine.get("pos", 0)), 1, "primo in Prima")
	var ch: Variant = Champions.stato(c.s)
	check(ch != null, "qualificato: Champions nella stagione nuova")
	eq((ch.squadre as Array).size(), 8, "8 squadre")
	var ospiti := 0
	for id: String in ch.squadre:
		var t: Dictionary = c.team(id)
		if t.get("ospite", false):
			ospiti += 1
			check(int(t.rating) >= Champions.OSPITI_LVL[0], "inedita molto forte (%d)" % int(t.rating))
			check(not c.s.teams.has(id), "l'inedita non è nel campionato")
	eq(ospiti, 5, "5 squadre inedite + le prime 3")
	# stagione con la coppa: 7 turni + finale tra le giornate di campionato
	var soldi_prima := int(c.s.money)
	var coppa := 0
	var lega := 0
	var finale_vinta := false
	var giri := 0
	while giri < 60:
		giri += 1
		var nm: Variant = c.nextMatch()
		if nm == null:
			break
		var res := c.finishMatch(5, 0)
		if nm.get("coppa", false):
			coppa += 1
			check(res.get("coppa") is Dictionary, "esito di Champions")
			if res.coppa.get("vinta", false):
				finale_vinta = true
		else:
			lega += 1
			if res.has("season"):
				break
	eq(coppa, 8, "7 turni + la finale")
	eq(lega, c.giornate(), "tutte le giornate di campionato (%d)" % c.giornate())
	check(finale_vinta, "vincendo tutto si vince la Champions")
	check(int(c.s.money) > soldi_prima, "premi incassati")
	check(c.s.get("coppe") is Array and (c.s.coppe as Array).size() == 1 and c.s.coppe[0].vinta, "nella storia")
	check(Champions.stato(c.s) != null, "di nuovo primo: Champions anche nella stagione dopo")
	c.reset()
	return done()


func test_champions_turni_sparsi_nella_stagione() -> bool:
	var d := Champions.dopo(38, 8)
	eq(d.size(), 8, "8 date")
	check(int(d[0]) >= 3 and int(d[7]) <= 35, "dalla 4ª giornata alla 34ª: %s" % str(d))
	for i in range(1, d.size()):
		check(int(d[i]) > int(d[i - 1]), "una dopo l'altra")
	return done()


# Luis 2026-12-01: "mettimi anche nelle opzioni la possibilità di restartare da capo senza dover rifare personaggio e
# squadra" (Carriera.ricomincia)
func test_ricomincia_da_capo() -> bool:
	var c := _nuova("ricomincia.json")
	var ch := c.addChampion({"name": "Zeta", "pos": "A", "ruolo": "AS", "look": {"hair": 3}, "num": 77})
	c.setEsultanza(ch.id, "saluto")
	c.setKitStyle({"pattern": 2})
	c.s.settings.half = 60
	for g in 5:
		c.finishMatch(2, 1)
	c.s.money = 99999
	c.setCrest({"shape": 3, "icon": 5})
	var stemma: String = JSON.stringify(c.s.crest)
	var cresciuto: Dictionary = c.campione()
	cresciuto.tir = 99 # statistiche del campione cresciute giocando
	c.s.obiettivi.totali["gol"] = 40
	c.ricomincia()
	eq(JSON.stringify(c.s.crest), stemma, "stesso stemma")
	check(int(c.campione().tir) < 99, "statistiche del campione da capo (%d)" % int(c.campione().tir))
	eq(int(c.s.obiettivi.totali.get("gol", 0)), 0, "obiettivi da zero")
	eq((c.s.history as Array).size(), 0, "niente storia")
	check(bool(c.s.get("tutDone", false)), "tutorial saltato")
	eq(str(c.s.club), "Prova Champions", "stessa squadra")
	eq(int(c.s.day), 0, "giornata 0")
	eq(int(c.s.season), 1, "stagione 1")
	eq(c.div(), 2, "Terza Divisione")
	eq(int(c.s.money), 250, "crediti da capo")
	eq(int(c.s.settings.half), 60, "impostazioni tenute")
	var n: Variant = c.campione()
	check(n != null, "il campione c'è")
	eq(str(n.name), "Zeta", "stesso nome")
	eq(str(n.get("ruolo")), "AS", "stesso ruolo")
	eq(int(n.num), 77, "stesso numero")
	eq(str(n.get("esultanza")), "saluto", "stessa esultanza")
	eq(int(n.look.hair), 3, "stesso aspetto")
	eq(int(Pacchetti_stato(c).aperti), 0, "pacchetti da zero")
	c.reset()
	return done()


static func Pacchetti_stato(c: CarrieraScript) -> Dictionary:
	return c.s.pacchetti
