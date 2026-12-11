# Posto vuoto nella Rosa (Luis 2026-12-11): "manda alle riserve" lascia il posto vuoto; dal posto vuoto si sceglie
# chi ci gioca, prima chi ha quel ruolo, poi la seconda scelta, poi i compatibili e infine gli altri, ognuno in
# ordine di valutazione in quel posto. Se il gioco si chiude col posto vuoto, al caricamento si riempie da solo.
extends "test_base.gd"

const Salv := preload("res://scripts/carriera/salvataggio.gd")
const Car := preload("res://scripts/carriera/carriera.gd")
const DIR := "user://prove_carriera/"


func _nuova(nome_file: String) -> Car:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := Car.new()
	c.percorso = DIR + nome_file
	Salv.cancella(c.percorso)
	c.create("Prova Vuoto", 3, 91)
	return c


func _un_titolare(c: Car) -> int:
	var ch: Variant = c.campione()
	for id: Variant in c.s.lineup:
		if ch == null or id != ch.id:
			if c.player(id).pos != "P":
				return int(id)
	return -1


func test_manda_alle_riserve_lascia_il_posto_vuoto() -> bool:
	var c := _nuova("vuoto1.json")
	var id := _un_titolare(c)
	var i: int = c.s.lineup.find(id)
	var forma_prima: int = c.forma_di(id)
	eq(c.mandaAlleRiserve(id), "", "mandato alle riserve")
	check(c.s.lineup[i] == null, "il suo posto resta vuoto")
	eq(c.postiVuoti(), [i], "un posto vuoto")
	check(c.inTribuna(id), "ora è tra le riserve")
	eq(c.forma_di(id), forma_prima, "l'energia non cambia")
	var ch: Variant = c.campione()
	if ch != null:
		check(c.mandaAlleRiserve(ch.id) != "", "il campione resta in campo")
		check(c.s.lineup.has(ch.id), "il campione è ancora titolare")
	return done()


func test_candidati_in_ordine_di_ruolo_e_valutazione() -> bool:
	var c := _nuova("vuoto2.json")
	var id := _un_titolare(c)
	var i: int = c.s.lineup.find(id)
	c.mandaAlleRiserve(id)
	var r: String = c.ruoliPosti()[i]
	var lista: Array = c.candidatiPosto(i)
	check(lista.size() > 0, "ci sono candidati")
	var visti := {}
	for g: Dictionary in lista:
		check(not c.s.lineup.has(g.p.id), "nessun titolare tra i candidati")
		check(c.infortunio(g.p.id) <= 0, "nessun infortunato")
		eq(g.livello, c.livelloPosto(g.p, r), "livello giusto per %s" % g.p.name)
		eq(g.voto, Car.overallAs(g.p, r), "voto nel posto per %s" % g.p.name)
		visti[g.p.id] = true
	check(visti.has(id), "chi è appena uscito è tra i candidati")
	for k in range(1, lista.size()):
		var a: Dictionary = lista[k - 1]
		var b: Dictionary = lista[k]
		check(a.livello < b.livello or (a.livello == b.livello and a.voto >= b.voto),
			"ordine: prima il ruolo, poi la valutazione (%s %d/%d, %s %d/%d)" % [a.p.name, a.livello, a.voto, b.p.name, b.livello, b.voto])
	# panchina e riserve: tutti i non titolari sani
	var sani := 0
	for p: Dictionary in c.s.squad:
		if not c.s.lineup.has(p.id) and c.infortunio(p.id) <= 0:
			sani += 1
	eq(lista.size(), sani, "tutti i non titolari sani")
	return done()


func test_livelli_del_posto() -> bool:
	var c := _nuova("vuoto3.json")
	var p := {"id": 9999, "pos": "D", "ruolo": "TS", "ruolo2": "ES"}
	eq(c.livelloPosto(p, "TS"), 0, "suo ruolo")
	eq(c.livelloPosto(p, "ES"), 1, "seconda scelta")
	eq(c.livelloPosto(p, "ATT"), 3, "attaccante: gli altri")
	var q := {"id": 9998, "pos": "D", "ruolo": "DC", "ruolo2": "TD"}
	eq(c.livelloPosto(q, "CDC"), 2, "DC in mediana: compatibile")
	return done()


func test_riempi_il_posto_vuoto() -> bool:
	var c := _nuova("vuoto4.json")
	var id := _un_titolare(c)
	var i: int = c.s.lineup.find(id)
	c.mandaAlleRiserve(id)
	var primo: Dictionary = c.candidatiPosto(i)[0]
	var era_in_panchina: bool = c.inPanchina(primo.p.id)
	eq(c.riempiPosto(i, primo.p.id), "", "posto riempito")
	eq(c.s.lineup[i], primo.p.id, "il primo della lista gioca lì")
	eq(c.postiVuoti(), [], "nessun posto vuoto")
	check(not c.inPanchina(primo.p.id), "non è più in panchina")
	if era_in_panchina:
		check(c.panchinaIds().size() < Car.PANCHINA_MAX + 1, "panchina coerente")
	check(c.riempiPosto(i, id) != "", "posto già occupato: niente")
	return done()


func test_chiuso_col_posto_vuoto_al_caricamento_si_riempie() -> bool:
	var c := _nuova("vuoto5.json")
	var id := _un_titolare(c)
	c.mandaAlleRiserve(id)
	eq(c.postiVuoti().size(), 1, "posto vuoto salvato")
	var d := Car.new()
	d.percorso = c.percorso
	check(d.load(), "caricato")
	eq(d.postiVuoti(), [], "al caricamento il posto si riempie")
	return done()
