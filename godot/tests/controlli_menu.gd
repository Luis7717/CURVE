# Schermate dei menu senza finestra, con la carriera vera (tests/fixtures/carriera_menu.json, salvata su un file di
# prova): ogni schermata si costruisce, e i gesti principali cambiano la carriera come nel web (scambio in Rosa,
# acquisto in due tocchi, impostazioni salvate, nuova squadra dall'editor, ritorno da dopo_partita).
# Navigazione e partite passano da MenuSchermata.deviazione, così nessuna scena cambia davvero.
# Servono le schermate dentro l'albero (_ready), che il runner dei test (run_tests.gd, tutto in _init) non ha:
# si lanciano con  $G --headless --path godot res://tests/prova_menu.tscn -- --controlli  (uscita 0 = tutto verde).
extends "res://tests/test_base.gd"

const ZoneS := preload("res://sim/zone.gd")
const Istr := preload("res://sim/istruzioni.gd")
const Nazioni := preload("res://scripts/carriera/nazioni.gd")
const Ruoli := preload("res://sim/ruoli.gd")

const JS := preload("res://scripts/carriera/js.gd")
const FIXTURE := "res://tests/fixtures/carriera_menu.json"
const SALVA := "user://test_menu_schermate.json"
const SCHERMATE := ["principale", "nuova_carriera", "hub", "rosa", "mercato", "classifica", "calendario", "amichevole",
	"uno_contro_uno", "impostazioni", "come_si_gioca", "editor", "dopo_partita", "fine_stagione", "statistiche", "pacchetti", "obiettivi", "report_salvati"]
const ProvaMenu := preload("res://tests/prova_menu.gd")
const Ob := preload("res://scripts/carriera/obiettivi.gd")
const Stili := preload("res://sim/stili.gd")
const MercatoSquadre := preload("res://scripts/carriera/mercato_squadre.gd")
const Sotto := preload("res://sim/sottostat.gd")
const Pacchetti := preload("res://scripts/carriera/pacchetti.gd")

var _andate: Array = []
var _app_carriera: Variant = null


func _carriera() -> Carriera:
	var dati: Dictionary = JS.int_numbers(JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)))
	var c := Carriera.new()
	c.percorso = SALVA
	c.s = c.completa(dati.s)
	return c


# prepara carriera e deviazione; se c'è l'autoload App la sua carriera si mette da parte (mai il salvataggio vero)
func _inizia(c: Object) -> void:
	_andate = []
	MenuSchermata.carriera_prova = c
	MenuSchermata.deviazione = func(nome: String, a: Variant) -> void: _andate.append([nome, a])
	var app := _root().get_node_or_null("App")
	if app != null and "carriera" in app:
		_app_carriera = app.carriera
		app.carriera = c


func _finisci(n: Node) -> void:
	if n != null and is_instance_valid(n):
		n.get_parent().remove_child(n)
		n.free()
	MenuSchermata.deviazione = Callable()
	MenuSchermata.carriera_prova = null
	var app := _root().get_node_or_null("App")
	if app != null and _app_carriera != null:
		app.carriera = _app_carriera
	_app_carriera = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVA))


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _apri(nome: String, a: Variant = null) -> MenuSchermata:
	var n := (load("res://scenes/menu/%s.tscn" % nome) as PackedScene).instantiate() as MenuSchermata
	n.apri(a)
	_root().add_child(n)   # _ready subito: prepara + costruisci
	return n


func test_ogni_schermata_si_costruisce() -> bool:
	_inizia(_carriera())
	for nome: String in SCHERMATE:
		var a: Variant = null
		if nome == "dopo_partita":
			a = {"esito": {"gol_a": 2, "gol_b": 1, "marcatori": [{"team": 0, "name": "L. Mancini", "minute": 23}], "me": 0,
				"statistiche": {"shots": [5, 3], "onT": [3, 1], "poss": [60.0, 40.0], "corners": [2, 1], "fouls": [1, 2]},
				"abbandonata": false, "tipo": "amichevole"}, "res": null, "titolo": "Amichevole", "tipo": "amichevole"}
		elif nome == "statistiche":
			a = ProvaMenu.statistiche_prova(MenuSchermata.carriera_prova.s)
		elif nome == "fine_stagione":
			a = {"pos": 1, "prize": 300, "bonus": 100, "outcome": "up", "div": 2, "newDiv": 1}
		var n := _apri(nome, a)
		check(n.corpo.get_child_count() > 0 or n.fisso_sopra.get_child_count() > 0, "%s: schermata vuota" % nome)
		_finisci(n)
		_inizia(MenuSchermata.carriera_prova if MenuSchermata.carriera_prova != null else _carriera())
	_finisci(null)
	return done()


func test_rosa_due_tocchi_scambiano_titolare_e_panchina() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	var posto := 9 if not c.player(c.s.lineup[9]).get("champ", false) else 10   # il campione non va in panchina
	var titolare: Variant = c.s.lineup[posto]
	var riserva: Variant = MenuRosa.bench_order(c.bench())[0].id
	n._tocca(titolare)
	eq(n.sel, titolare, "primo tocco: scelto")
	n._tocca(riserva)
	eq(n.tgt, riserva, "secondo tocco: confronto")
	n._tocca(riserva)   # terzo tocco sullo stesso = scambia (come il web)
	eq(c.s.lineup[posto], riserva, "la riserva entra al posto del titolare")
	check(not c.s.lineup.has(titolare), "il titolare va in panchina")
	_finisci(n)
	return done()


# Luis 2026-12-02: "al posto di sostituire i giocatori toccando uno e poi l'altro vorrei si facesse trascinandoli".
# Il tocco sceglie e toglie (niente più confronto); trascinando una carta su un'altra i due si scambiano
func test_rosa_trascinando_si_scambia() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	var a := 9 if not c.player(c.s.lineup[9]).get("champ", false) else 8
	var b := 10 if not c.player(c.s.lineup[10]).get("champ", false) else 7
	var ta: Variant = c.s.lineup[a]
	var tb: Variant = c.s.lineup[b]
	n._tocca_carta(ta)
	eq(n.sel, ta, "un tocco sceglie")
	n._tocca_carta(tb)
	eq(n.sel, tb, "un tocco su un altro sceglie l'altro (niente confronto)")
	eq(n.tgt, null, "niente confronto")
	n._tocca_carta(tb)
	eq(n.sel, null, "toccato di nuovo si toglie")
	eq(c.s.lineup[a], ta, "i tocchi non scambiano")
	# carte del campo messe al loro posto (nel runner dei test non c'è un fotogramma che le disponga)
	n._campo.size = Vector2(358, 420)
	n._disponi_carte()
	var ca: Control = n._carta_di(ta)
	var cb: Control = n._carta_di(tb)
	check(ca != null and cb != null and ca.trascinabile and cb.trascinabile, "carte trascinabili")
	var dove: Vector2 = cb.get_global_rect().get_center()
	n._prendi(ta, ca.get_global_rect().get_center())
	check(n._fantasma != null, "presa: la copia segue il dito")
	n._trascina(ta, dove)
	eq(n._sotto, cb, "la carta sotto il dito è quella di arrivo")
	n._lascia(ta, dove)
	eq(c.s.lineup[a], tb, "lasciata sull'altra: scambiati (1)")
	eq(c.s.lineup[b], ta, "lasciata sull'altra: scambiati (2)")
	check(n._fantasma == null, "copia tolta")
	# lasciata nel vuoto: niente
	n._campo.size = Vector2(358, 420)
	n._disponi_carte()
	n._prendi(tb, n._carta_di(tb).get_global_rect().get_center())
	n._lascia(tb, Vector2(-500, -500))
	eq(c.s.lineup[a], tb, "lasciata fuori: resta tutto com'era")
	# panchina → titolare con le stesse regole di sempre
	var riserva: Variant = MenuRosa.bench_order(c.bench())[0].id
	check(n._scambia_con(riserva, ta), "panchina su titolare: cambio")
	eq(c.s.lineup[b], riserva, "la riserva entra")
	var r2: Variant = MenuRosa.bench_order(c.bench())[1].id
	check(not n._scambia_con(r2, MenuRosa.bench_order(c.bench())[2].id), "panchina su panchina: niente")
	_finisci(n)
	return done()


# Carte infinite (Luis 2026-12-04): tasto in basso a sinistra del campo che passa tra Rosa e Riserve (Luis 2026-12-09:
# dalle Riserve "Aggiungi alla rosa", Rosa illuminata, confronto e Sostituisci); in partita solo Titolari e Panchina.
# Bandierina della nazione nel pannello del giocatore e nelle Statistiche.
func test_rosa_tasto_vista_panchina_e_tribuna() -> bool:
	var c := _carriera()
	for i in Carriera.PANCHINA_MAX + 6: # tanti giocatori: panchina piena e qualcuno in tribuna
		var q: Dictionary = c.s.squad[3].duplicate(true)
		q.id = int(c.s.nextId)
		c.s.nextId = int(c.s.nextId) + 1
		q.name = "Z. Riserva%d" % i
		q.erase("num")
		q.erase("champ")
		c.s.squad.append(q)
		c.nuovoInRosa(q.id)
	c.ensureNums()
	_inizia(c)
	var n := _apri("rosa")
	eq(n.vista, "titolari", "si apre sul campo")
	var tasti := n.find_children("TastoVista", "", true, false)
	eq(tasti.size(), 1, "tasto della vista")
	n._campo.size = Vector2(358, 420)
	n._disponi_carte()
	var tv: Button = tasti[0]
	check(tv.get_parent() == n._campo, "il tasto sta sul campo")
	check(tv.position.x < 60.0 and tv.position.y + tv.size.y > 420.0 - 20.0, "in basso a sinistra (%s)" % str(tv.position))
	eq(n._carte_panchina.size(), Carriera.PANCHINA_MAX, "sotto il campo la panchina: %d convocati" % Carriera.PANCHINA_MAX)
	tv.pressed.emit()
	eq(n.vista, "tribuna", "un tocco: Riserve")
	eq(n._carte_griglia.size(), c.tribuna().size(), "tutte le riserve nella griglia")
	check(n._griglia != null and n._carte_griglia[0].in_griglia, "le riserve scorrono in su e in giù: si prendono tirando di lato")
	eq(n._carte_panchina.size(), c.panchinaIds().size(), "sotto, la panchina")
	# riserva su uno della panchina trascinando: scambiati
	var t0: Variant = n._carte_griglia[0].id
	var p0: Variant = n._carte_panchina[0].id
	check(n._scambia_con(t0, p0), "riserva ⇄ panchina")
	check(c.inPanchina(t0) and c.inTribuna(p0), "convocato e mandato tra le riserve")
	# Luis 2026-12-09: Riserve → tocco → Aggiungi alla rosa → Rosa illuminata → tocco → confronto → Sostituisci
	var r: Variant = c.tribuna()[0].id
	n._tocca_carta(r)
	var ag: Array = n.find_children("TastoAggiungi", "", true, false)
	eq(ag.size(), 1, "pannello della riserva: Aggiungi")
	# Luis 2026-12-11: "Aggiungi al deve essere in giallo ben leggibile" (era scuro su scuro: riquadro grigio copiato
	# prima che il tasto fosse nell'albero, testo scuro del tasto giallo)
	var sb_ag := (ag[0] as Button).get_theme_stylebox("normal") as StyleBoxFlat
	var sb_vai := n.get_theme_stylebox("normal", "BtnVai") as StyleBoxFlat
	check(sb_ag != null and sb_vai != null and sb_ag.bg_color.is_equal_approx(sb_vai.bg_color),
		"Aggiungi alla rosa giallo come gli altri tasti gialli (%s)" % (str(sb_ag.bg_color) if sb_ag != null else "?"))
	check(not (ag[0] as Button).has_theme_font_size_override("font_size"), "Aggiungi col carattere pieno, come Sostituisci")
	(ag[0] as Button).pressed.emit()
	eq(n.vista, "titolari", "torna la Rosa")
	eq(n.da_riserve, r, "si sceglie chi sostituire")
	eq(n.find_children("SceltaSostituto", "", true, false).size(), 1, "in alto la riserva e la spiegazione")
	var tit: Variant = c.s.lineup[9] if not c.player(c.s.lineup[9]).get("champ", false) else c.s.lineup[10]
	check(n._illuminato(c.player(tit)), "i titolari sono illuminati")
	check(n._illuminato(c.player(c.panchinaIds()[0])), "anche la panchina")
	check(not n._illuminato(c.campione()), "il campione no: resta in campo")
	n._tocca_carta(tit)
	var so: Array = n.find_children("TastoSostituisci", "", true, false)
	eq(so.size(), 1, "confronto delle statistiche col tasto Sostituisci")
	var slot: int = c.s.lineup.find(tit)
	(so[0] as Button).pressed.emit()
	eq(c.s.lineup[slot], r, "la riserva prende il suo posto in campo")
	check(c.inTribuna(tit), "chi esce va tra le riserve")
	eq(n.da_riserve, null, "scelta finita")
	# una riserva al posto di uno della panchina
	var r2: Variant = c.tribuna()[0].id
	var b2: Variant = c.panchinaIds()[2]
	n._aggiungi_alla_rosa(r2)
	n._tocca_carta(b2)
	(n.find_children("TastoSostituisci", "", true, false)[0] as Button).pressed.emit()
	check(c.inPanchina(r2) and c.inTribuna(b2), "riserva ⇄ panchina col confronto")
	# Annulla
	n._aggiungi_alla_rosa(c.tribuna()[0].id)
	n._chiudi()
	eq(n.da_riserve, null, "Annulla: niente scelta")
	# tasto del pannello di uno della panchina: Nelle riserve
	var pid: Variant = c.panchinaIds()[1]
	n.sel = pid
	n._aggiorna()
	var tr: Array = n.find_children("TastoRiserve", "", true, false)
	eq(tr.size(), 1, "pannello della panchina: tasto per le riserve")
	(tr[0] as Button).pressed.emit()
	check(c.inTribuna(pid), "mandato tra le riserve")
	n.sel = c.s.lineup[1]
	n._aggiorna()
	eq(n.find_children("TastoRiserve", "", true, false).size() + n.find_children("TastoAggiungi", "", true, false).size(), 0, "un titolare non ha i tasti")
	var naz: Array = n.find_children("TestoNazione", "", true, false)
	check(naz.size() >= 1 and (naz[0] as Label).text == Lingua.t(load("res://scripts/carriera/nazioni.gd").di(c.player(c.s.lineup[1]))), "pannello: nazionalità")
	check(n.find_children("Bandiera", "", true, false).size() >= 1, "pannello: bandierina")
	# trascinando una riserva su un titolare non si entra in campo (si passa da Aggiungi alla rosa)
	var trib: Variant = c.tribuna()[0].id
	var tit2: Variant = c.s.lineup[8] if not c.player(c.s.lineup[8]).get("champ", false) else c.s.lineup[7]
	check(not n._scambia_con(trib, tit2), "riserva ⇄ titolare trascinando: niente")
	check(c.s.lineup.has(tit2), "il titolare resta")
	_finisci(n)
	# in partita: solo Titolari e Panchina (sotto, i titolari)
	_inizia(c)
	var cambi = load("res://scripts/partita/cambi_partita.gd").new()
	var np := _apri("rosa", {"in_partita": true, "cambi": cambi, "carriera": c})
	eq(np._viste(), ["titolari", "panchina"], "in partita niente tribuna")
	np.find_children("TastoVista", "", true, false)[0].pressed.emit()
	eq(np.vista, "panchina", "vista Panchina in partita")
	eq(np._carte_panchina.size(), 11, "sotto, i titolari")
	np.find_children("TastoVista", "", true, false)[0].pressed.emit()
	eq(np.vista, "titolari", "e si torna al campo")
	_finisci(np)
	# Statistiche: nazionalità con la bandierina
	_inizia(c)
	var ns := _apri("rosa", {"sel": c.s.lineup[2], "statistiche": true})
	check(ns._stat_velo != null and ns._stat_velo.find_children("RigaNazione", "", true, false).size() == 1, "statistiche: riga della nazionalità")
	_finisci(ns)
	return done()


# Luis 2026-11-24: si modifica solo il campione creato all'inizio. Nella Rosa il tasto Aspetto c'è solo per lui;
# l'editor non apre l'aspetto degli altri giocatori
func test_aspetto_solo_del_campione() -> bool:
	var c := _carriera()
	_inizia(c)
	var ch: Variant = c.campione()
	check(ch != null, "la carriera di prova ha il campione")
	var altro: Variant = null
	for p: Dictionary in c.s.squad:
		if not p.get("champ", false):
			altro = p
			break
	for caso: Array in [[ch, true, "campione"], [altro, false, "altro giocatore"]]:
		var n := _apri("rosa", {"sel": caso[0].id})
		eq(_bottoni_con(n, "Aspetto"), 1 if caso[1] else 0, "%s: tasto Aspetto" % caso[2])
		_finisci(n)
		_inizia(c)
		var e := _apri("editor", {"flow": "look", "id": caso[0].id})
		eq(e.mode == "look", caso[1], "%s: editor dell'aspetto" % caso[2])
		_finisci(e)
		_inizia(c)
	_finisci(null)
	return done()


# Rosa e tattica dalla pausa (modo partita): niente Aspetto né Vendi (neanche sul campione), "Torna alla partita",
# cambi rimasti in alto, chi è uscito non rientra
func test_rosa_in_partita_senza_aspetto_e_vendi() -> bool:
	var c := _carriera()
	_inizia(c)
	var cambi = load("res://scripts/partita/cambi_partita.gd").new()
	var ch: Variant = c.campione()
	var tornata := [false]
	for chi: Variant in [ch.id, c.s.lineup[9]]:
		var n := _apri("rosa", {"in_partita": true, "cambi": cambi, "carriera": c, "sel": chi})
		eq(_bottoni_con(n, "Aspetto"), 0, "in partita niente Aspetto")
		var vendi := 0
		for b: Node in n.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("Vendi"):
				vendi += 1
		eq(vendi, 0, "in partita niente Vendi")
		eq(_bottoni_con(n, "Torna alla partita"), 1, "c'è Torna alla partita")
		eq(n.pillola, "Cambi 5/5", "cambi rimasti in alto")
		_finisci(n)
		_inizia(c)
	var n := _apri("rosa", {"in_partita": true, "cambi": cambi, "carriera": c})
	n.chiusa.connect(func() -> void: tornata[0] = true)
	var tit: Variant = c.s.lineup[9]
	var riserva: Variant = MenuRosa.bench_order(c.bench())[0].id
	n._tocca(tit)
	n._tocca(riserva)
	n._tocca(riserva)
	eq(c.s.lineup[9], riserva, "sostituzione fatta")
	eq(n.pillola, "Cambi 4/5", "un cambio in meno")
	# cambio in attesa (Luis 2026-11-27: si aspetta la palla fuori): chi deve uscire si sceglie ancora, si può disfare
	n._tocca(tit)
	eq(n.sel, tit, "in attesa: chi deve uscire si sceglie ancora")
	n.sel = null
	n.tgt = null
	cambi.usciti.append(tit) # come dopo applica: uscito davvero dal campo
	n._tocca(tit)
	eq(n.sel, null, "chi è uscito non si sceglie")
	check(not c.s.lineup.has(tit), "e non rientra")
	if ch != null and c.s.lineup.has(ch.id):
		var r2: Variant = MenuRosa.bench_order(c.bench())[1].id
		n._tocca(ch.id)
		n._tocca(r2)
		n._tocca(r2)
		check(not c.s.lineup.has(ch.id), "in partita il campione si può sostituire")
	for b: Node in n.find_children("*", "Button", true, false):
		if (b as Button).text == "Torna alla partita":
			(b as Button).pressed.emit()
	check(tornata[0], "Torna alla partita chiude")
	_finisci(n)
	return done()


# Luis 2026-11-24: nella Rosa del menu il campione non va in panchina (scambi tra titolari sì)
func test_rosa_menu_campione_resta_in_campo() -> bool:
	var c := _carriera()
	_inizia(c)
	var ch: Variant = c.campione()
	check(ch != null and c.s.lineup.has(ch.id), "il campione è titolare")
	var n := _apri("rosa")
	var riserva: Variant = MenuRosa.bench_order(c.bench())[0].id
	n._tocca(ch.id)
	n._tocca(riserva)
	n._tocca(riserva)
	check(c.s.lineup.has(ch.id) and not c.s.lineup.has(riserva), "non va in panchina")
	var altro: Variant = c.s.lineup[0] if c.s.lineup[0] != ch.id else c.s.lineup[1]
	var i_ch: int = c.s.lineup.find(ch.id)
	n._tocca(ch.id)
	n._tocca(altro)
	n._tocca(altro)
	check(c.s.lineup.find(ch.id) != i_ch and c.s.lineup.has(ch.id), "tra titolari cambia posto")
	_finisci(n)
	return done()


func _bottoni_con(n: Node, testo: String) -> int:
	var k := 0
	for b: Node in n.find_children("*", "Button", true, false):
		if (b as Button).text == testo:
			k += 1
	return k


# Calci piazzati (Luis 2026-11-26): 5 scelte, ognuna apre la lista dei titolari; la scelta si salva e si torna alle 5
func test_rosa_calci_piazzati() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	check(_bottoni_con(n, "Calci piazzati  ▾") == 1, "tasto Calci piazzati nella Rosa")
	n._apri_menu("piazzati")
	var voci := _bottoni(n._velo)
	eq(voci.size(), 1 + 5, "× più le 5 scelte")
	voci[1].pressed.emit()   # Rigorista
	eq(n._menu, "piazzati:rig", "si apre la scelta del rigorista")
	var scelte := _bottoni(n._velo)
	eq(scelte.size(), 1 + 1 + 10, "×, Automatico e i 10 titolari di movimento")
	scelte[2].pressed.emit()   # il primo titolare dopo il portiere
	eq(c.piazzati().rig, c.s.lineup[1], "rigorista scelto e salvato")
	eq(n._menu, "piazzati", "si torna alle 5 scelte")
	n._apri_menu("piazzati:rig")
	_bottoni(n._velo)[1].pressed.emit()   # Automatico
	eq(c.piazzati().rig, null, "di nuovo automatico")
	var dati: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SALVA))
	check(dati.carriera.piazzati is Dictionary and dati.carriera.piazzati.size() == 5, "salvato su file nel campo nuovo `piazzati`")
	_finisci(n)
	return done()


# menu principale (Luis 2026-12-28): logo e frase in alto, targhette subito sopra i pulsanti, in mezzo il campione
func test_principale_testi_in_alto_e_targhette_sopra_i_pulsanti() -> bool:
	_inizia(_carriera())
	var n := _apri("principale")
	# (le schermate dei controlli non passano un fotogramma: si guarda l'ordine, non le misure)
	var figli: Array = n.corpo.get_children()
	var i_testi := figli.find(n._testi.get_parent())
	var i_targhette := figli.find(n._targhette)
	var i_primo := figli.find(_bottoni(n)[0])
	eq([i_testi, i_targhette, i_primo], [0, 1, 2], "testi, targhette, pulsanti")
	eq(n._testi.anchor_bottom, 0.0, "testi attaccati in alto")
	check(n._testi.get_parent().size_flags_vertical & Control.SIZE_EXPAND, "lo spazio in mezzo resta al campione")
	eq(n._targhette.get_child(1).get_child(0).text, "PACCHETTI", "il mercato è nascosto: si parla dei pacchetti")
	_finisci(n)
	return done()


# capitano: C gialla fissa accanto al nome, che resta intero (Luis 2026-12-28)
func test_rosa_segno_del_capitano_solo_sul_campione() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	var campione: Variant = null
	var altro: Variant = null
	for id: Variant in c.s.lineup:
		if c.player(id).get("champ", false):
			campione = id
		else:
			altro = id
	for id: Variant in [campione, altro]:
		n.sel = id
		n.ridisegna()
		var segni := 0
		for q in n.find_children("SegnoCapitano", "", true, false):
			if not q.is_queued_for_deletion():
				segni += 1
		eq(segni, 1 if id == campione else 0, "segno del capitano su %s" % c.player(id).name)
	_finisci(n)
	return done()


# istruzioni solo ai titolari (sono del posto, Luis 2026-11-28) e 5 formazioni salvate
func test_rosa_istruzioni_titolari_e_formazioni_salvate() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	n._tocca(c.s.lineup[1])
	check(n.find_children("TastoIstruzioni", "", true, false).size() == 1, "titolare: tasto Istruzioni")
	n.sel = null
	n._tocca(MenuRosa.bench_order(c.bench())[0].id)
	check(n.find_children("TastoIstruzioni", "", true, false).is_empty(), "in panchina: niente Istruzioni")
	n.sel = null
	n._aggiorna()
	check(n.find_children("TastoSlot", "", true, false).size() == 1, "tasto Formazioni salvate")
	n._apri_menu("slot")
	eq(_bottoni(n._velo).size(), 1 + 5, "× più le 5 formazioni")
	_bottoni(n._velo)[3].pressed.emit()   # Formazione 3
	eq(n._menu, "slot:2", "si apre la formazione 3")
	var sc := _bottoni(n._velo)
	eq(sc.size(), 1 + 1, "vuota: solo Salva qui")
	sc[1].pressed.emit()
	check(c.testoSlot(2).begins_with(str(c.s.formation)), "salvata (%s)" % c.testoSlot(2))
	n._apri_menu("slot:2")
	eq(_bottoni(n._velo).size(), 1 + 2, "piena: Usa e Salva qui")
	var dati: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SALVA))
	check(dati.carriera.slotFormazioni is Array and dati.carriera.slotFormazioni.size() == 5, "salvato su file nel campo nuovo `slotFormazioni`")
	_finisci(n)
	return done()


# zone di movimento nelle istruzioni (Luis 2026-12-04, come su FC): in testa le caselle senza e con la palla, e ogni
# scelta di un'istruzione che le cambia ha il suo campo con le caselle
func test_rosa_istruzioni_mostrano_le_zone() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	var id: Variant = null
	var R := C.schema_ruoli(str(c.s.formation))
	for i in R.size():
		if str(R[i][0]) != "P" and Istr.del_ruolo(str(R[i][0])).any(func(k: String) -> bool: return ZoneS.istr_di_zona(k)):
			id = c.s.lineup[i]
			break
	check(id != null, "un titolare con istruzioni di zona")
	n._apri_menu("istr:%s" % str(id))
	eq(n._velo.find_children("ZoneGiocatore", "", true, false).size(), 1, "in testa le zone del giocatore")
	eq(n._velo.find_children("CampoZone", "", true, false).size(), 3, "senza palla, con la palla e conduzione palla")
	var ruolo: String = n._ruolo_istr(c.player(id))
	var k: String = ""
	for kk: String in Istr.del_ruolo(ruolo):
		if ZoneS.istr_di_zona(kk):
			k = kk
	n._apri_menu("istr:%s:%s" % [str(id), k])
	eq(n._velo.find_children("CampoZone", "", true, false).size(), 3, "le tre scelte di %s col loro campo" % k)
	_finisci(n)
	return done()


# compiti (Luis 2026-12-06, i ruoli di FC): in cima alle istruzioni "Compito: Standard", poi i compiti del ruolo, poi
# i modi con le zone senza e con la palla; scelto il modo si torna alle istruzioni col compito salvato
func test_rosa_compito_scelto_dal_menu() -> bool:
	const Compiti := preload("res://sim/compiti.gd")
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	var R := C.schema_ruoli(str(c.s.formation))
	var id: Variant = null
	for i in R.size():
		if str(R[i][0]) == "ATT":
			id = c.s.lineup[i]
			break
	check(id != null, "c'è una punta")
	n._apri_menu("istr:%s" % str(id))
	var testi: Array = n._velo.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(testi.has("Compito: Standard"), "in cima il compito (Standard)")
	# Luis 2026-12-12 e 2026-12-22: tutte e tre le istruzioni vengono dal compito, un solo tasto
	check(not testi.any(func(t: String) -> bool: return t.begins_with("Con la palla:") or t.begins_with("Fase offensiva:") or t.begins_with("Fase difensiva:")), "niente tasti delle tre istruzioni")
	eq(_bottoni(n._velo).size(), 2, "solo × e il compito")
	check(testi.any(func(t: String) -> bool: return t.contains("\nCon la palla: ") and t.contains("\nFase offensiva: ") and t.contains("\nFase difensiva: ")), "il compito dice cosa fa con la palla, in fase offensiva e in difesa")
	n._scelto(Compiti.CHIAVE, "istr:%s" % str(id))
	eq(n._menu, "istr:%s:compito" % str(id), "si apre la lista dei compiti")
	eq(_bottoni(n._velo).size(), 1 + 1 + Compiti.del_ruolo("ATT").size(), "× + Standard + un compito per riga")
	n._scelto("rapace", n._menu)
	eq(n._velo.find_children("CampoZone*", "", true, false).size(), 2 * Compiti.compito("ATT", "rapace")[3].size(), "ogni modo con due campi")
	n._scelto("offensivo", n._menu)
	eq(c.istruzioni(id).get("compito"), "rapace/offensivo", "compito salvato")
	eq(n._menu, "istr:%s" % str(id), "di nuovo le istruzioni del posto")
	testi = n._velo.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(testi.has("Compito: Rapace · Offensivo"), "in cima il compito scelto")
	n._scelto(Compiti.CHIAVE, n._menu)
	n._scelto("standard", n._menu)
	check(not c.istruzioni(id).has("compito"), "Standard toglie il compito")
	_finisci(n)
	return done()


# i tre tasti in alto (Formazione, Attacco, Difesa) aprono il loro menu; una scelta si salva e chiude il menu
func test_rosa_menu_formazione_e_stili() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	check(n._velo == null, "all'inizio nessun menu aperto")
	n._apri_menu("formazione")
	check(n._velo != null and is_instance_valid(n._velo), "Formazione apre il menu")
	var voci := _bottoni(n._velo)
	eq(voci.size(), 1 + C.FORMATIONS.size(), "× più una voce per formazione")
	voci[1 + C.FORMATIONS.keys().find("3-4-2-1")].pressed.emit()
	eq(c.s.formation, "3-4-2-1", "formazione scelta")
	eq(c.s.lineup.size(), 11, "11 titolari")
	eq(n._menu, "", "menu chiuso dopo la scelta")
	n._apri_menu("attacco")
	_bottoni(n._velo)[1 + Stili.ATTACCO.find("contropiede")].pressed.emit()
	eq(c.stileAtt(), "contropiede", "stile offensivo scelto")
	n._apri_menu("difesa")
	_bottoni(n._velo)[1 + Stili.DIFESA.find("catenaccio")].pressed.emit()
	eq(c.stileDif(), "catenaccio", "stile difensivo scelto")
	eq(c.stileAtt(), "contropiede", "l'attacco resta")
	n._apri_menu("difesa")
	_bottoni(n._velo)[0].pressed.emit()   # ×
	eq(n._menu, "", "la × chiude")
	var dati: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SALVA))
	eq([dati.carriera.formation, dati.carriera.stileAtt, dati.carriera.stileDif], ["3-4-2-1", "contropiede", "catenaccio"], "salvato su file con le chiavi di sempre")
	_finisci(n)
	return done()


# Statistiche dettagliate (Luis 2026-11-25, "come su FIFA"): dalla Rosa il tasto Statistiche c'è per tutti (campione
# compreso), apre la vista coi gruppi (portiere: PORTIERE per primo), nomi e valori delle sotto-statistiche; la ×
# chiude. Anche dal Mercato, sulla scheda di un giocatore delle altre squadre.
func test_statistiche_dalla_rosa_e_dal_mercato() -> bool:
	var c := _carriera()
	_inizia(c)
	var ch: Variant = c.campione()
	var altro: Variant = null
	var portiere: Variant = null
	for p: Dictionary in c.s.squad:
		if not p.get("champ", false) and p.pos != "P" and altro == null:
			altro = p
		if p.pos == "P" and portiere == null:
			portiere = p
	for caso: Array in [[ch, "campione"], [altro, "altro giocatore"], [portiere, "portiere"]]:
		var p: Dictionary = caso[0]
		var n := _apri("rosa", {"sel": p.id})
		var tasti := _bottoni(n).filter(func(b: Button) -> bool: return b.text == "Statistiche")
		eq(tasti.size(), 1, "%s: tasto Statistiche" % caso[1])
		if p.get("champ", false):
			eq(_bottoni_con(n, "Aspetto"), 1, "campione: Aspetto resta")
		else:
			# col mercato nascosto (pacchetti, Luis 2026-12-01) al posto di Cerca acquirenti c'è Scarta
			check(_bottoni(n).any(func(b: Button) -> bool: return b.text == "Cerca acquirenti" or b.text.begins_with("Scarta +")), "%s: Scarta (o Cerca acquirenti) resta" % caso[1])
		if tasti.is_empty():
			_finisci(n)
			_inizia(c)
			continue
		(tasti[0] as Button).pressed.emit()
		var v: Control = n._stat_velo
		check(v != null and is_instance_valid(v), "%s: la vista si apre" % caso[1])
		if v == null:
			_finisci(n)
			_inizia(c)
			continue
		var testi: Array = v.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
		for g: String in ["VELOCITÀ", "TIRO", "PASSAGGI", "DRIBBLING", "DIFESA", "FISICO"]:
			check(testi.has(g), "%s: gruppo %s" % [caso[1], g])
		var gk: bool = p.pos == "P"
		eq(testi.has("PORTIERE"), gk, "%s: gruppo PORTIERE solo per il portiere" % caso[1])
		var gruppi: Array = v.find_children("Gruppo_*", "", true, false)
		eq(gruppi.size(), 7 if gk else 6, "%s: numero di gruppi" % caso[1])
		if not gruppi.is_empty():
			eq(str(gruppi[0].name), "Gruppo_por" if gk else "Gruppo_vel", "%s: primo gruppo" % caso[1])
		for k: String in ["acc", "fin", "pco", "drb", "ctr", "frz", "tes"]:
			check(testi.has(Sotto.NOMI[k]), "%s: nome %s" % [caso[1], Sotto.NOMI[k]])
		if gk:
			check(testi.has(Sotto.NOMI["rif"]), "portiere: Riflessi")
		# valori: il numero grande della Velocità e quello della Finalizzazione
		var vel: Array = v.find_children("Gruppo_vel", "", true, false)
		if not vel.is_empty():
			var grande: Node = (vel[0] as Node).find_child("Valore", true, false)
			eq((grande as Label).text if grande is Label else "", str(int(p.vel)), "%s: valore della Velocità" % caso[1])
		var fin_v := str(int(roundf(Sotto.valore(p, "fin"))))
		var riga_fin: Variant = null
		for l: Node in v.find_children("*", "Label", true, false):
			if (l as Label).text == Sotto.NOMI["fin"]:
				riga_fin = l
		check(riga_fin != null and (riga_fin.get_parent().get_child(1) as Label).text == fin_v, "%s: valore della Finalizzazione %s" % [caso[1], fin_v])
		_bottoni(v)[0].pressed.emit()   # ×
		check(n._stat_velo == null, "%s: la × chiude" % caso[1])
		_finisci(n)
		_inizia(c)
	# Mercato: la scheda aperta ha Statistiche, che apre la stessa vista
	var m := _apri("mercato", {"aperto": 0, "filtro": "T"})
	var tm := _bottoni(m).filter(func(b: Button) -> bool: return b.text == "Statistiche")
	eq(tm.size(), 1, "mercato: tasto Statistiche nella scheda")
	if not tm.is_empty():
		(tm[0] as Button).pressed.emit()
		check(m._stat_velo != null and is_instance_valid(m._stat_velo), "mercato: la vista si apre")
		if m._stat_velo != null:
			check(m._stat_velo.find_children("Gruppo_*", "", true, false).size() >= 6, "mercato: gruppi mostrati")
	_finisci(m)
	return done()


static func _bottoni(n: Node) -> Array:
	var out: Array = []
	for k in n.get_children():
		if k is Button:
			out.append(k)
		out.append_array(_bottoni(k))
	return out


## ricerca per ruolo nel mercato (Luis 2026-12-01): CEN apre i ruoli CDC, CC, ES, ED, COC; toccando ES la lista è
## prima gli ES, poi chi ha ES come seconda scelta, poi i compatibili (TS, AS); nessun altro
func test_mercato_ricerca_per_ruolo() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("mercato", {"filtro": "C"})
	var chip := n.find_child("Ruolo_ES", true, false) as Button
	check(chip != null, "CEN: tasto del ruolo ES")
	check(n.find_child("Ruolo_COC", true, false) != null, "CEN: tasto del ruolo COC")
	check(n.find_child("Ruolo_TS", true, false) == null, "CEN: niente ruoli dei difensori")
	if chip != null:
		chip.pressed.emit()
		eq(n.filtro, "ES", "filtro sul ruolo ES")
		var l: Array = n._lista()
		check(not l.is_empty(), "ci sono giocatori per ES")
		var liv := -1
		var ok := true
		var ordine := true
		for g: Dictionary in l:
			var lv := MercatoSquadre.livello_ruolo(g.p, "ES")
			ok = ok and lv >= 0 and lv == int(g.livello)
			ordine = ordine and lv >= liv
			liv = lv
		check(ok, "solo ES, seconde scelte ES e compatibili")
		check(ordine, "prima il ruolo, poi seconda scelta, poi compatibili")
		eq(MercatoSquadre.livello_ruolo(l[0].p, "ES"), 0, "in cima un ES vero")
		var chip2 := n.find_child("Ruolo_ES", true, false) as Button
		check(chip2 != null and chip2.theme_type_variation == "ChipOn", "tasto ES acceso")
	_finisci(n)
	# il portiere resta un tasto solo, senza sotto-ruoli
	var np := _apri("mercato", {"filtro": "P"})
	check(np.find_child("RuoliGruppo", true, false) == null, "POR: niente sotto-ruoli")
	_finisci(np)
	return done()


func test_mercato_offerta_alla_squadra() -> bool:
	var c := _carriera()
	_inizia(c)
	c.s.money = 100000
	var n := _apri("mercato", {"aperto": 0, "filtro": "T"})
	var k: Variant = n.aperto
	check(k is String, "scheda aperta sul primo giocatore")
	var parti: PackedStringArray = str(k).split(":")
	var g: Variant = MercatoSquadre.trova(c, parti[0], int(parti[1]))
	check(g != null, "giocatore di una squadra della CPU")
	var soldi: int = c.s.money
	var n0: int = c.s.squad.size()
	n._passo(-0.05)
	n._passo(-0.05)
	near(n.parte, 0.9, 1e-6, "due passi in giù = 90%")
	n._offri(parti[0], int(parti[1]), MercatoSquadre.importo(g.prezzo, n.parte), str(g.p.name))
	eq(c.s.money, soldi, "al 90% controfferta: niente spesa")
	eq(MercatoSquadre.trattativa(c.s, parti[0], int(parti[1])).esito, "contro", "controfferta registrata")
	eq(MercatoSquadre.accetta_contro(c, parti[0], int(parti[1])), "", "controfferta accettata")
	eq(c.s.squad.size(), n0 + 1, "il giocatore è in rosa")
	eq(c.s.money, soldi - int(g.prezzo), "pagato il prezzo chiesto")
	_finisci(n)
	# scheda delle offerte: Accetta vende
	var p: Dictionary = c.s.squad[4]
	c.s.offerte = [{"id": p.id, "squadra": parti[0], "soldi": 321, "scade": MercatoSquadre.giorno(c.s) + 2}]
	_inizia(c) # _finisci ha tolto la carriera di prova
	var n2 := _apri("mercato", {"scheda": "offerte"})
	eq(n2.vista, "offerte", "si apre sulle offerte")
	var soldi2: int = c.s.money
	n2._accetta(0, str(p.name))
	eq(c.s.money, soldi2 + 321, "offerta accettata: incassato")
	check(c.player(p.id) == null, "venduto")
	_finisci(n2)
	# dopo la partita: riga dell'offerta e tasto per andare a vederle
	_inizia(c)
	var q: Dictionary = c.s.squad[5]
	var dp := _apri("dopo_partita", {"esito": {"gol_a": 1, "gol_b": 0, "me": 0}, "res": null, "titolo": "Prova"})
	var carta: Variant = dp._offerte_mercato({"offerte": [{"id": q.id, "squadra": parti[0], "soldi": 222, "scade": 99}]})
	check(carta is Control, "c'è la carta delle offerte")
	if carta is Control:
		var testi := (carta as Control).find_children("*", "RichTextLabel", true, false).map(func(l: Node) -> String: return (l as RichTextLabel).get_parsed_text())
		check(str(testi).contains("offre") and str(testi).contains(str(q.name)), "riga dell'offerta: %s" % str(testi))
		check(_bottoni(carta).any(func(x: Button) -> bool: return x.text == "Vedi le offerte"), "tasto Vedi le offerte")
		(carta as Control).free()
	check(dp._offerte_mercato({}) == null, "senza offerte niente carta")
	_finisci(dp)
	return done()


# Pacchetti (Luis 2026-12-01): il mercato non c'è nell'hub, c'è Pacchetti; Apri = animazione (velo sopra la
# schermata) che si chiude coi tocchi; poi Tieni mette in rosa e Scarta (due tocchi) dà i crediti
func test_pacchetti_apri_tieni_scarta() -> bool:
	var c := _carriera()
	_inizia(c)
	var hub := _apri("hub")
	eq(_bottoni_con_testo(hub, "Mercato"), 0, "niente Mercato nell'hub")
	check(_bottoni(hub).any(func(b: Button) -> bool: return b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Pacchetti")), "c'è la casella Pacchetti")
	_finisci(hub)
	_inizia(c)
	c.s.money = 1000
	var n := _apri("pacchetti")
	var soldi := int(c.s.money)
	n._apri("argento")
	eq(int(c.s.money), soldi - 450, "450 crediti tolti")
	check(n.apertura != null and is_instance_valid(n.apertura), "parte l'animazione")
	var giri := 0
	while n.apertura != null and giri < 400:
		n.apertura.tocco()
		n.apertura._process(0.5)
		giri += 1
		if n.apertura != null and n.apertura._fase == "fine":
			var ap: Control = n.apertura
			ap.finita.emit()
			ap.queue_free()
	check(giri < 400, "l'animazione finisce coi tocchi (%d)" % giri)
	var squadra: int = c.s.squad.size()
	eq(_bottoni_con(n, "Tieni"), 3, "3 carte da scegliere")
	n._tieni(0)
	eq(c.s.squad.size(), squadra + 1, "Tieni: in rosa")
	soldi = int(c.s.money)
	n._scarta(0)
	eq(int(c.s.money), soldi, "il primo tocco chiede conferma")
	n._scarta(0)
	check(int(c.s.money) > soldi, "Scarta: crediti")
	n._scarta_tutti()
	n._scarta_tutti()
	check(Pacchetti.in_attesa(c.s).is_empty(), "pacchetto finito")
	_finisci(n)
	# nella Rosa il tasto è Scarta, non Cerca acquirenti
	_inizia(c)
	var panchinaro: Variant = null
	for q: Dictionary in c.s.squad:
		if not c.s.lineup.has(q.id) and not q.get("champ", false):
			panchinaro = q.id
			break
	var r := _apri("rosa", {"sel": panchinaro})
	eq(_bottoni_con(r, "Cerca acquirenti"), 0, "niente Cerca acquirenti")
	check(_bottoni(r).any(func(b: Button) -> bool: return b.text.begins_with("Scarta +")), "tasto Scarta +N")
	_finisci(r)
	return done()


# Luis 2026-12-02: obiettivi giornalieri e traguardi (obiettivi.gd): casella nell'hub, schermata con i 3 di oggi e
# le scale, carta "Obiettivi completati" nel dopo partita
func test_obiettivi_hub_schermata_e_dopo_partita() -> bool:
	var c := _carriera()
	_inizia(c)
	var hub := _apri("hub")
	check(_bottoni_con_testo(hub, "Obiettivi") == 1, "c'è la casella Obiettivi")
	_finisci(hub)
	_inizia(c)
	var o := _apri("obiettivi")
	check(_etichette_che_contengono(o, "Oggi") >= 1 and _etichette_che_contengono(o, "Traguardi") >= 1, "sezioni Oggi e Traguardi")
	check(_etichette_che_contengono(o, "/") >= 3 + Ob.TRAGUARDI.size(), "una barra con N/M per riga")
	_finisci(o)
	_inizia(c)
	var dp := _apri("dopo_partita", {"esito": {"gol_a": 1, "gol_b": 0, "me": 0}, "res": null, "titolo": "Prova",
		"obiettivi": [{"testo": "Vinci una partita", "crediti": 100, "tipo": "giornaliero"}]})
	var ricchi := dp.find_children("*", "RichTextLabel", true, false)
	check(ricchi.any(func(r: RichTextLabel) -> bool: return r.get_parsed_text().contains("Obiettivi completati")), "carta degli obiettivi")
	check(ricchi.any(func(r: RichTextLabel) -> bool: return r.get_parsed_text().contains("Vinci una partita")), "l'obiettivo fatto")
	_finisci(dp)
	return done()


func _etichette_che_contengono(n: Node, t: String) -> int:
	var k := 0
	for l: Node in n.find_children("*", "", true, false):
		if (l is Label and (l as Label).text.findn(t) >= 0) or (l is RichTextLabel and (l as RichTextLabel).get_parsed_text().findn(t) >= 0):
			k += 1
	return k


func _bottoni_con_testo(n: Node, t: String) -> int:
	var k := 0
	for l: Node in n.find_children("*", "Label", true, false):
		if (l as Label).text == t:
			k += 1
	return k


func test_impostazioni_salvate_subito() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("impostazioni")
	n._imposta("vibra", false)
	n._imposta("half", 240)
	eq(c.s.settings.vibra, false, "vibrazione spenta")
	eq(c.s.settings.half, 240, "tempo da 4:00")
	var chip_1 := n.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text == "1:00")
	check(chip_1.size() == 1, "c'è la scelta 1:00 (Luis 2026-12-01)")
	n._imposta("half", 60)
	eq(c.s.settings.half, 60, "tempo da 1:00")
	eq(c.s.settings.get("nomi"), "tutti", "nomi sopra i giocatori: predefinito Rallenty e portatore")
	n._imposta("nomi", "pallone")
	eq(c.s.settings.nomi, "pallone", "nomi: solo pallone e controllato")
	check(FileAccess.file_exists(SALVA), "salvato su file")
	var lg := n.find_child("TastoScaricaLog", true, false) as Button
	check(lg != null and not lg.disabled, "in fondo c'è Scarica il log (Luis 2026-12-17)")
	_finisci(n)
	return done()


func test_editor_nuova_squadra_crea_la_carriera_e_va_all_allenamento() -> bool:
	var c := Carriera.new()
	c.percorso = SALVA
	_inizia(c)
	var n := _apri("editor", {"flow": "new", "club": "Prova Menu", "kit": 2})
	eq(n.mode, "crest", "prima lo stemma")
	n._imposta("crest.icon", 5)
	n._conferma()
	eq(n.mode, "champ", "poi il campione")
	n._imposta("ruolo", "COC")
	n._numero(1)
	n._conferma()
	check(c.s is Dictionary, "carriera creata")
	if c.s is Dictionary:
		eq(c.s.club, "Prova Menu", "nome della squadra")
		eq(int(c.s.crest.icon), 5, "stemma scelto")
		var champ: Array = c.s.squad.filter(func(p: Dictionary) -> bool: return p.get("champ", false))
		eq(champ.size(), 1, "un campione in rosa")
		if champ.size() == 1:
			eq([champ[0].pos, champ[0].get("ruolo")], ["C", "COC"], "ruolo del campione (specifico, col suo gruppo)")
			eq(int(champ[0].num), 10, "numero 9 + 1")
	eq(_andate.back()[0] if not _andate.is_empty() else "", "gioca:allenamento", "parte l'allenamento guidato")
	_finisci(n)
	return done()


## Nuova carriera → stemma → campione: ogni scheda (Viso, Capelli, Divisa, Nome, Esultanza) si apre col tasto vero,
## senza uscire di lato dallo schermo; nella scheda Nome il nome si scrive in un campo con la tastiera del telefono
## (Luis 2026-12-14), solo lì un LineEdit
func test_editor_nuova_carriera_scheda_nome() -> bool:
	var c := Carriera.new()
	c.percorso = SALVA
	_inizia(c)
	var n := _apri("editor", {"flow": "new", "club": "Prova Nome", "kit": 3})
	n._conferma()
	eq(n.mode, "champ", "dopo lo stemma il campione")
	var largo := n.get_viewport_rect().size.x
	for sk: Array in n.schede_del_modo():
		var tasto := _tasto_con_testo(n.fisso_sopra, str(sk[1]))
		check(tasto != null, "tasto della scheda %s" % sk[1])
		if tasto == null:
			continue
		tasto.pressed.emit()
		tasto.button_up.emit()   # come il dito vero: dopo pressed arriva button_up (tasto già tolto)
		eq(n.tab, str(sk[0]), "scheda %s aperta" % sk[1])
		check(n.corpo.get_child_count() > 0, "scheda %s non vuota" % sk[1])
		eq(n.find_children("*", "LineEdit", true, false).size(), 1 if sk[0] == "me" else 0, "LineEdit solo nella scheda Nome (%s)" % sk[1])
		var w := n.corpo.get_combined_minimum_size().x
		check(w <= largo, "scheda %s larga %.0f su %.0f" % [sk[1], w, largo])
		if sk[0] == "me":
			_scrivi_nome(n)
	# crash su iPhone (2026-11-27): ogni cambio di scheda lasciava un aggancio di testata.resized verso una linea già
	# liberata; al primo ridimensionamento della barra la build release crashava (queue_redraw su oggetto liberato)
	eq(n.testata.resized.get_connections().size(), 1, "un solo aggancio della linea della testata dopo i cambi di scheda")
	n.testata.size += Vector2(0, 3)   # barra che cambia misura: niente linee vecchie da ridisegnare
	_finisci(n)
	return done()


# nazionalità del campione (Luis 2026-12-04): parte da quella del telefono, nella scheda Nome si cambia dall'elenco
# con le bandiere e va nel campo `naz` del campione
func test_editor_nazionalita_del_campione() -> bool:
	var c := Carriera.new()
	c.percorso = SALVA
	_inizia(c)
	var n := _apri("editor", {"flow": "new", "club": "Prova Naz", "kit": 2})
	eq(n.d.naz, Nazioni.dal_telefono(), "parte dalla nazione del telefono")
	n._conferma()
	n.tab = "me"
	n.ridisegna()
	var tn := n.find_children("TastoNazione", "", true, false)
	eq(tn.size(), 1, "tasto della nazionalità nella scheda Nome")
	(tn[0] as Button).pressed.emit()
	var menu := n.find_children("MenuNazioni", "", true, false)
	eq(menu.size(), 1, "si apre l'elenco")
	var voci := _bottoni(menu[0])
	eq(voci.size(), 1 + Nazioni.NAZIONI.size(), "× più una voce per nazione")
	voci[1 + Nazioni.NAZIONI.find("Giappone")].pressed.emit()
	eq(n.d.naz, "Giappone", "scelta")
	n._conferma()
	var ch: Variant = null
	for p: Dictionary in c.s.squad:
		if p.get("champ", false):
			ch = p
	check(ch != null and ch.get("naz") == "Giappone", "salvata nel campione")
	eq(Nazioni.di(ch), "Giappone", "vale prima del nome")
	_finisci(n)
	return done()


# tipo del campione (Luis 2026-12-11: "aggiungi quelle tipologie alla scelta del personaggio", es. per l'ATT boa,
# joker, finalizzatore): nella scheda Nome un tasto per tipo del ruolo; cambiato ruolo torna il primo; va nel campione
func test_editor_tipo_del_campione() -> bool:
	var c := Carriera.new()
	c.percorso = SALVA
	_inizia(c)
	var n := _apri("editor", {"flow": "new", "club": "Prova Tipo", "kit": 2})
	n._conferma()
	n.tab = "me"
	n.ridisegna()
	var lista := n.find_children("TipiCampione", "", true, false)
	eq(lista.size(), 1, "elenco dei tipi nella scheda Nome")
	if lista.is_empty():
		_finisci(n)
		return done()
	eq(_bottoni(lista[0]).size(), Ruoli.tipi("ATT").size(), "un tasto per tipo dell'attaccante")
	eq(n.tipo_scelto(), str(Ruoli.tipi("ATT").keys()[0]), "parte dal primo tipo")
	var largo := n.get_viewport_rect().size.x
	check(n.corpo.get_combined_minimum_size().x <= largo, "la scheda resta dentro lo schermo")
	(n.find_children("Tipo_Prima_punta", "", true, false)[0] as Button).pressed.emit()
	eq(n.tipo_scelto(), "Prima punta", "scelto Prima punta")
	n._imposta("ruolo", "DC")
	eq(n.tipo_scelto(), str(Ruoli.tipi("DC").keys()[0]), "altro ruolo: primo tipo del ruolo")
	n._imposta("ruolo", "P")
	eq(n.find_children("TipiCampione", "", true, false).size(), 0, "il portiere non ha tipi")
	n._imposta("ruolo", "ATT")
	(n.find_children("Tipo_Prima_punta", "", true, false)[0] as Button).pressed.emit()
	n._conferma()
	var ch: Variant = null
	for p: Dictionary in c.s.squad:
		if p.get("champ", false):
			ch = p
	check(ch != null and Ruoli.tipo_di(ch) == "Prima punta", "il campione è una prima punta")
	_finisci(n)
	return done()


# ruolo e tipo del campione dal menu Aspetto (Luis 2026-12-11): scheda Ruolo senza il portiere, salvati al Salva
func test_aspetto_ruolo_e_tipo_del_campione() -> bool:
	var c := _carriera()
	_inizia(c)
	var ch: Variant = null
	for p: Dictionary in c.s.squad:
		if p.get("champ", false):
			ch = p
	check(ch != null and ch.ruolo != "P", "campione di movimento")
	if ch == null:
		return done()
	var ovr := Carriera.overall(ch)
	var sub_prima: Dictionary = (ch.sub as Dictionary).duplicate()
	var n0 := _apri("editor", {"flow": "look", "id": ch.id})
	eq(n0.tipo_scelto(), "", "campione senza tipo: nessun tipo acceso")
	n0._conferma() # Salva senza toccare il ruolo
	var dopo0: Dictionary = n0.carriera().player(ch.id)
	eq(dopo0.sub, sub_prima, "salvando l'aspetto le statistiche non cambiano")
	check(not dopo0.has("tipo"), "nessun tipo messo di nascosto")
	_finisci(n0)
	var n := _apri("editor", {"flow": "look", "id": ch.id})
	var schede: Array = n.schede_del_modo().map(func(x: Array) -> String: return str(x[0]))
	check(schede.has("role"), "c'è la scheda Ruolo (%s)" % [schede])
	n.tab = "role"
	n.ridisegna()
	var por := n.corpo.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "POR")
	eq(por.size(), 0, "niente portiere tra i ruoli")
	n._imposta("ruolo", "CC")
	(n.find_children("Tipo_Regista", "", true, false)[0] as Button).pressed.emit()
	n._conferma()
	var dopo: Dictionary = n.carriera().player(ch.id)
	eq([dopo.ruolo, Ruoli.tipo_di(dopo)], ["CC", "Regista"], "ruolo e tipo salvati")
	eq(Carriera.overall(dopo), ovr, "stessa valutazione")
	_finisci(n)
	return done()


# scheda Nome: campo del nome (tastiera del telefono); vuoto = resta il nome di prima
func _scrivi_nome(n: MenuSchermata) -> void:
	var campo := n.corpo.find_child("CampoNome", true, false) as LineEdit
	check(campo != null, "campo del nome")
	if campo == null:
		return
	eq(campo.text, str(n.d.name), "il campo mostra il nome")
	campo.text = "De Rossi"
	campo.text_changed.emit("De Rossi")
	eq(str(n.d.name), "De Rossi", "il nome scritto va al campione")
	campo.text_changed.emit("   ")
	eq(str(n.d.name), "De Rossi", "vuoto: resta quello di prima")
	n._casuale()   # Casuale nella scheda Nome: nome nuovo
	check(str(n.d.name) != "" and str(n.d.name) != "De Rossi", "nome a caso")


func _tasto_con_testo(radice: Node, t: String) -> Button:
	for b: Node in radice.find_children("*", "Button", true, false):
		if (b as Button).text == t:
			return b
	return null


func test_dopo_partita_continua_porta_alla_fine_stagione() -> bool:
	_inizia(_carriera())
	var stagione := {"pos": 2, "prize": 140, "bonus": 70, "outcome": "up", "div": 2, "newDiv": 1}
	var n := _apri("dopo_partita", {"esito": {"gol_a": 1, "gol_b": 0, "marcatori": [], "statistiche": {}, "me": 0},
		"res": {"income": 70, "wages": 20, "grown": [], "others": [], "season": stagione}, "titolo": "Giornata 18", "tipo": "campionato"})
	var ultimo: Button = null
	for b in n.corpo.find_children("*", "Button", true, false):
		ultimo = b
	check(ultimo != null and ultimo.text == "CONTINUA", "c'è Continua")
	if ultimo != null:
		ultimo.pressed.emit()
	# 2° posto: prima la festa della coppa (Luis 2026-12-15), poi il riepilogo
	eq(_andate.back()[0] if not _andate.is_empty() else "", "festa_coppa", "tra le prime 3 prima la festa della coppa")
	var festa: Variant = _andate.back()[1] if not _andate.is_empty() else null
	_finisci(n)
	check(festa is Dictionary and festa.get("dopo", "") == "fine_stagione" and festa.get("dopo_arg") == stagione,
		"la festa sa dove andare dopo")
	if festa is Dictionary:
		_inizia(_carriera())   # _finisci ha tolto la deviazione: senza, avanti() andrebbe alla schermata vera
		var f := _apri("festa_coppa", festa)
		var testi := ""
		for l in f.corpo.find_children("*", "Label", true, false):
			testi += (l as Label).text + "|"
		check(testi.contains("PROMOSSI!"), "scritta della promozione: " + testi)
		f.avanti()
		f.avanti()   # una volta sola
		eq(_andate.size(), 1, "un solo cambio di schermata")
		eq(_andate.back()[0] if not _andate.is_empty() else "", "fine_stagione", "dopo la festa il riepilogo")
		_finisci(f)
	# fuori dalle prime 3: dritti al riepilogo
	_inizia(_carriera())
	var st5 := {"pos": 5, "prize": 40, "bonus": 0, "outcome": "stay", "div": 1, "newDiv": 1}
	var n5 := _apri("dopo_partita", {"esito": {"gol_a": 0, "gol_b": 0, "marcatori": [], "statistiche": {}, "me": 0},
		"res": {"income": 70, "wages": 20, "grown": [], "others": [], "season": st5}, "titolo": "Giornata 18", "tipo": "campionato"})
	var b5: Button = null
	for b in n5.corpo.find_children("*", "Button", true, false):
		b5 = b
	if b5 != null:
		b5.pressed.emit()
	eq(_andate.back()[0] if not _andate.is_empty() else "", "fine_stagione", "5° posto: niente festa")
	_finisci(n5)
	return done()


# Luis 2026-11-25: riepilogo a metà stagione (statistiche che cambiano solo lì, anche per gli avversari)
func test_meta_stagione_riepilogo() -> bool:
	_inizia(_carriera())
	var meta := {"rosa": [{"id": 5, "nome": "M. Rossi", "pos": "C", "eta": 24, "media": 6.8, "punti": 2, "prima": 64, "dopo": 66,
		"cambi": {"pco": 2, "agi": 1, "res": -1}}, {"id": 6, "nome": "L. Bianchi", "pos": "D", "eta": 33, "media": null,
		"punti": -2, "prima": 70, "dopo": 69, "cambi": {"acc": -2}}],
		"cpu": [{"id": "x", "name": "Atletico Prova", "short": "ATL", "media": 6.6, "div": 2}]}
	var n := _apri("dopo_partita", {"esito": {"gol_a": 1, "gol_b": 0, "marcatori": [], "statistiche": {}, "me": 0},
		"res": {"income": 70, "wages": 20, "grown": [], "others": [], "meta_stagione": meta}, "titolo": "Giornata 9", "tipo": "campionato"})
	var ultimo: Button = null
	for bt in n.corpo.find_children("*", "Button", true, false):
		ultimo = bt
	if ultimo != null:
		ultimo.pressed.emit()
	eq(_andate.back()[0] if not _andate.is_empty() else "", "meta_stagione", "a metà stagione Continua apre il riepilogo")
	_finisci(n)
	var r := _apri("meta_stagione", meta)
	var testi := ""
	for l in r.corpo.find_children("*", "RichTextLabel", true, false):
		testi += (l as RichTextLabel).text
	check(testi.contains("M. Rossi") and testi.contains("64 → "), "riga del giocatore con prima → dopo")
	check(testi.contains("Passaggio corto"), "sotto-statistiche cambiate")
	check(testi.contains("non ha giocato"), "chi non ha giocato")
	var bottoni: Array = r.corpo.find_children("*", "Button", true, false)
	eq((bottoni.back() as Button).text if not bottoni.is_empty() else "", "AVANTI", "tasto Avanti")
	_finisci(r)
	return done()


func test_dopo_partita_apre_le_statistiche_e_torna_indietro() -> bool:
	_inizia(_carriera())
	var tab: Dictionary = ProvaMenu.statistiche_prova(MenuSchermata.carriera_prova.s).tabellino
	var a := {"esito": {"gol_a": 2, "gol_b": 1, "marcatori": [], "statistiche": {"shots": [6, 3]}, "me": 0, "tabellino": tab},
		"res": null, "titolo": "Amichevole", "tipo": "amichevole"}
	var n := _apri("dopo_partita", a)
	var bottoni: Array = n.corpo.find_children("*", "Button", true, false)
	var stats: Button = null
	for b: Button in bottoni:
		if b.text == "STATISTICHE E PAGELLE":
			stats = b
	check(stats != null, "c'è il tasto delle statistiche")
	eq((bottoni.back() as Button).text if not bottoni.is_empty() else "", "CONTINUA", "Continua resta l'ultimo")
	if stats != null:
		stats.pressed.emit()
	var andata: Array = _andate.back() if not _andate.is_empty() else ["", null]
	eq(andata[0], "statistiche", "si apre la schermata delle statistiche")
	_finisci(n)
	if andata[0] != "statistiche":
		return done()
	_inizia(_carriera())
	var s := _apri("statistiche", andata[1])
	var pagella := s.corpo.find_children("*", "RichTextLabel", true, false).filter(func(l: RichTextLabel) -> bool:
		return l.text.contains("MIGLIORE IN CAMPO"))
	eq(pagella.size(), 1, "un solo migliore in campo")
	s.torna_indietro()
	eq(_andate.back()[0], "dopo_partita", "‹ torna al dopo partita")
	check(_andate.back()[1] == a, "con lo stesso esito")
	_finisci(s)
	var senza := a.duplicate(true)
	senza.esito.erase("tabellino")
	_inizia(_carriera())
	var n2 := _apri("dopo_partita", senza)
	check(n2.corpo.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return b.text != "STATISTICHE E PAGELLE"),
		"senza tabellino (vecchio esito) niente tasto")
	_finisci(n2)
	return done()


# guida dei menu (scripts/menu/guida.gd, Luis 2026-12-04): ogni passo della casa e delle schermate trova il suo
# bersaglio (meta "guida") nella schermata vera; i passi che possono mancare per davvero sono in GUIDA_FACOLTATIVI
const Guida := preload("res://scripts/menu/guida.gd")
const VeloGuida := preload("res://scripts/menu/velo_guida.gd")
const GUIDA_FACOLTATIVI := {}

func test_guida_ogni_passo_trova_il_suo_bersaglio() -> bool:
	var c := _carriera()
	_inizia(c)
	var hub := _apri("hub")
	for v: Array in Guida.HUB:
		check(hub.trova_guida(str(v[0])) != null, "casa: c'è %s" % v[0])
	_finisci(hub)
	for nome: String in Guida.PASSI:
		_inizia(c)
		var n := _apri(nome)
		for p: Array in Guida.passi(c.s, nome):
			if GUIDA_FACOLTATIVI.has(str(p[0])):
				continue
			var b := n.trova_guida(str(p[0]))
			check(b != null, "%s: c'è %s" % [nome, p[0]])
		eq(n.nome_guida(), nome, "%s: nome della guida" % nome)
		_finisci(n)
	_inizia(c)
	var cambi = load("res://scripts/partita/cambi_partita.gd").new()
	var r := _apri("rosa", {"in_partita": true, "cambi": cambi, "carriera": c})
	eq(r.nome_guida(), "", "Rosa della pausa: niente guida")
	_finisci(r)
	return done()


func test_guida_velo_cerchia_il_bersaglio_e_prende_il_tocco() -> bool:
	# Arrange: un tasto in alto (scritta in basso) e uno in basso (scritta in alto)
	var radice := Control.new()
	radice.size = Vector2(390, 844)
	_root().add_child(radice)
	var premuto := [0]
	var alto := Button.new()
	alto.position = Vector2(20, 60)
	alto.size = Vector2(150, 50)
	alto.pressed.connect(func() -> void: premuto[0] += 1)
	radice.add_child(alto)
	var esiti: Array = []
	# Act: passo da toccare sul tasto in alto
	var v := VeloGuida.new()
	v.trova = func() -> Control: return alto
	v.testo = "Premi qui"
	v.tocca = true
	v.finito.connect(func(come: String) -> void: esiti.append(come))
	radice.add_child(v)
	# Assert
	check(v.buco.encloses(alto.get_global_rect()), "il rettangolo giallo contiene il tasto")
	check(v.in_basso, "tasto in alto: scritta in basso")
	check(v.find_children("Avanti", "", true, false).is_empty(), "passo da toccare: niente Avanti")
	v._gui_input(_su(Vector2(300, 600)))
	check(esiti.is_empty(), "tocco fuori dal giallo: non succede niente")
	v._gui_input(_su(alto.get_global_rect().get_center()))
	eq(esiti, ["toccato"], "tocco sul tasto cerchiato")
	eq(premuto[0], 0, "il velo non preme da solo il tasto (lo fa la schermata)")
	# passo informativo su un tasto in basso: scritta in alto, si va avanti solo con Avanti (Luis 2026-12-04)
	alto.position = Vector2(20, 700)
	var esiti2: Array = []
	var v2 := VeloGuida.new()
	v2.trova = func() -> Control: return alto
	v2.testo = "Guarda qui"
	v2.finito.connect(func(come: String) -> void: esiti2.append(come))
	radice.add_child(v2)
	check(not v2.in_basso, "tasto in basso: scritta in alto")
	check(not v2.find_children("Avanti", "", true, false).is_empty(), "passo informativo: c'è Avanti")
	v2._gui_input(_su(Vector2(200, 400)))
	v2._gui_input(_su(alto.get_global_rect().get_center()))
	check(esiti2.is_empty(), "tocco fuori o sul bersaglio di un passo da leggere: non va avanti")
	var avanti: Button = v2.find_children("Avanti", "", true, false)[0]
	avanti.pressed.emit()
	eq(esiti2, ["avanti"], "Avanti va avanti")
	check((v2.get_child(0) as ColorRect).material is ShaderMaterial, "intorno sfocato (shader)")
	radice.get_parent().remove_child(radice)
	radice.free()
	return done()


func _su(p: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = p
	return e


# guida dei Pacchetti col benvenuto da aprire (Luis 2026-12-08): si apre il pacchetto gratis, poi ogni passo trova
# la sua carta, Statistiche apre il dettaglio (e "Avanti" lo chiude), Tieni tutti finisce il pacchetto
func test_guida_pacchetti_apre_il_benvenuto_e_spiega_le_carte() -> bool:
	var c := _carriera()
	c.s.erase("pacchetti")
	_inizia(c)
	var n := _apri("pacchetti")
	var passi: Array = n.passi_guida("pacchetti")
	eq(passi.size(), Guida.PASSI_BENVENUTO.size() + 1, "col benvenuto i passi del benvenuto (più ‹)")
	var apri := n.trova_guida("apri")
	check(apri is BaseButton, "tasto Apri del benvenuto")
	(apri as BaseButton).pressed.emit()
	check(n.guida_occupata(), "durante l'animazione la guida aspetta")
	var giri := 0
	while n.apertura != null and giri < 400:
		n.apertura.tocco()
		n.apertura._process(0.5)
		giri += 1
		if n.apertura != null and n.apertura._fase == "fine":
			var ap: Control = n.apertura
			ap.finita.emit()
			ap.queue_free()
	check(not n.guida_occupata(), "animazione finita")
	for k: String in ["carta", "statistiche", "tieni", "scarta", "tieni_tutti"]:
		check(n.trova_guida(k) != null, "dopo l'apertura c'è %s" % k)
	(n.trova_guida("statistiche") as BaseButton).pressed.emit()
	check(n.trova_guida("stat_gruppo") != null, "statistiche dettagliate aperte, col primo gruppo")
	n.dopo_passo_guida("stat_gruppo")
	check(n._stat_velo == null, "Avanti le chiude")
	(n.trova_guida("tieni_tutti") as BaseButton).pressed.emit()
	check(Pacchetti.in_attesa(c.s).is_empty(), "Tieni tutti: pacchetto finito")
	eq(n.passi_guida("pacchetti").size(), Guida.PASSI.pacchetti.size() + 1, "benvenuto preso: i passi di sempre")
	_finisci(n)
	return done()


# creazione del campione (Luis 2026-12-08): il tasto giallo va alla scheda dopo ("Prosegui"); nell'Esultanza
# diventa "Conferma tutto e prosegui" e parte l'allenamento guidato
func test_editor_prosegui_scheda_per_scheda() -> bool:
	var c := Carriera.new()
	c.percorso = SALVA
	_inizia(c)
	var n := _apri("editor", {"flow": "new", "club": "Prova Prosegui", "kit": 2})
	var visti: Array = []
	var giri := 0
	while giri < 20 and _andate.is_empty():
		giri += 1
		var tasti := n.find_children("TastoProsegui", "", true, false)
		eq(tasti.size(), 1, "un tasto giallo (%s/%s)" % [n.mode, n.tab])
		if tasti.is_empty():
			break
		var b := tasti[0] as Button
		visti.append("%s/%s:%s" % [n.mode, n.tab, b.text])
		b.pressed.emit()
	eq(visti, ["crest/shape:Prosegui", "crest/pattern:Prosegui", "crest/icon:Prosegui", "champ/face:Prosegui",
		"champ/hair:Prosegui", "champ/kit:Prosegui", "champ/me:Prosegui", "champ/cele:Conferma tutto e prosegui"],
		"una scheda alla volta, l'ultima conferma tutto")
	eq(_andate.back()[0] if not _andate.is_empty() else "", "gioca:allenamento", "poi l'allenamento guidato")
	check(c.s is Dictionary and int((c.s as Dictionary).get("squad", []).size()) > 0, "carriera creata")
	_finisci(n)
	return done()


# Luis 2026-12-11: la scritta gialla ("C. Lo Russo entra, K. Leroy va tra le riserve") prendeva tutto lo schermo.
# Deve stare in alto, grande quanto il testo, con il bordo giallo e gli angoli arrotondati
func test_scritta_in_alto_grande_quanto_il_testo() -> bool:
	_inizia(_carriera())
	var n := _apri("rosa")
	for t: String in ["C. Lo Russo entra, K. Leroy va tra le riserve", "Fatto",
			"Una scritta molto lunga che non ci sta in una riga sola dello schermo del telefono e deve andare a capo"]:
		n.toast(t)
		var f: PanelContainer = n._flash
		check(f != null and is_instance_valid(f), "la scritta c'è")
		if f == null:
			continue
		var vis := n.get_viewport_rect().size
		check(f.size.y < 90.0, "%s: alta quanto il testo (%.0f px)" % [t, f.size.y])
		check(f.position.y < 160.0, "in alto (y %.0f)" % f.position.y)
		check(f.position.x >= 0.0 and f.position.x + f.size.x <= vis.x, "dentro lo schermo")
		var sb := f.get_theme_stylebox("panel") as StyleBoxFlat
		check(sb != null and sb.border_width_top >= 2 and sb.border_color.is_equal_approx(MenuTema.GOLD), "bordo giallo")
		check(sb != null and sb.corner_radius_top_left >= 12, "angoli arrotondati")
		if t == "Fatto":
			check(f.size.x < 150.0, "scritta corta = riquadro stretto (%.0f px)" % f.size.x)
	_finisci(n)
	return done()


# Luis 2026-12-11: dal pannello di un titolare "Alle riserve"; il posto resta vuoto, dalla Rosa non si esce finché
# non è pieno; toccandolo si apre la lista (ruolo, seconda scelta, compatibili, altri) e si sceglie chi ci gioca
func test_rosa_alle_riserve_e_posto_vuoto() -> bool:
	var c := _carriera()
	_inizia(c)
	var n := _apri("rosa")
	var ch: Variant = c.campione()
	var i := -1
	for k in c.s.lineup.size():
		if (ch == null or c.s.lineup[k] != ch.id) and c.player(c.s.lineup[k]).pos != "P":
			i = k
			break
	var pid: Variant = c.s.lineup[i]
	n.sel = pid
	n._aggiorna()
	var tb: Array = n.find_children("TastoAlleRiserve", "", true, false)
	eq(tb.size(), 1, "pannello del titolare: tasto Alle riserve")
	if tb.is_empty():
		_finisci(n)
		return done()
	var bt: Node = (tb[0] as Node).get_parent()
	for b: Node in bt.get_children():
		check((b as Control).get_combined_minimum_size().y <= 46.0, "%s: tasto alto al massimo 46 px" % b.name)
	(tb[0] as Button).pressed.emit()
	check(c.s.lineup[i] == null, "il posto resta vuoto")
	check(c.inTribuna(pid), "il giocatore è tra le riserve")
	var vu: Array = n.find_children("PostoVuoto%d" % i, "", true, false)
	eq(vu.size(), 1, "in campo il posto vuoto")
	# non si esce
	_andate.clear()
	n.torna_indietro()
	eq(_andate.size(), 0, "col posto vuoto non si esce dalla Rosa")
	# la lista
	(vu[0] as Button).pressed.emit()
	eq(n._menu, "posto:%d" % i, "toccato il posto vuoto si apre la lista")
	check(n._velo != null and is_instance_valid(n._velo), "lista a schermo")
	var primo: Dictionary = c.candidatiPosto(i)[0]
	n._scelto(str(primo.p.id), n._menu)
	eq(c.s.lineup[i], primo.p.id, "il primo della lista entra nel posto")
	eq(n.find_children("PostoVuoto*", "", true, false).size(), 0, "niente più posto vuoto")
	n.torna_indietro()
	eq(_andate.size(), 1, "posto pieno: si esce")
	# il campione non ha il tasto
	if ch != null:
		n.sel = ch.id
		n._aggiorna()
		eq(n.find_children("TastoAlleRiserve", "", true, false).size(), 0, "il campione non va tra le riserve")
	_finisci(n)
	return done()


## riquadro del report della pausa (Luis 2026-12-13): motivo con la tastiera del telefono (2026-12-14), Salva lo manda
func test_riquadro_report_della_pausa() -> bool:
	var r := RiquadroReport.new(Rect2(0, 0, 390, 844))
	_root().add_child(r)
	var salvati: Array = []
	r.salva.connect(func(t: String) -> void: salvati.append(t))
	var ok: Button = r.find_child("TastoSalvaReport", true, false)
	check(ok != null and ok.disabled, "senza motivo SALVA REPORT è spento")
	check(r.find_child("CampoMotivo", true, false) is TextEdit, "casella con la tastiera del telefono")
	r.scrivi("Il replay non va")
	check(not ok.disabled, "col motivo si salva")
	r.scrivi("x".repeat(RiquadroReport.MOTIVO_MAX + 50))
	eq(r.motivo.length(), RiquadroReport.MOTIVO_MAX, "al massimo MOTIVO_MAX lettere")
	r.scrivi("  Il replay non va  ")
	ok.pressed.emit()
	eq(salvati, ["Il replay non va"], "il motivo va a chi salva")
	r.get_parent().remove_child(r)
	r.free()
	return done()


## Report salvati (Luis 2026-12-14): elenco, Elimina con conferma, Esporta accende il server e mostra l'indirizzo
func test_report_salvati_elimina_ed_esporta() -> bool:
	var dir := "user://prove_report_menu"
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for nome: String in ["report_20261213_224540", "report_20261214_101010"]:
		var f := FileAccess.open(dir.path_join(nome + ".txt"), FileAccess.WRITE)
		f.store_string("x\n\nIL PROBLEMA (scritto da chi gioca):\nProblema di %s\n\n{\"titolo\": \"Amichevole\", \"risultato\": \"1-0\"}\n" % nome)
		f.close()
	var o := _apri("report_salvati", {"cartella": dir})
	check(o.find_child("Report_report_20261213_224540", true, false) != null, "riga del report")
	var riga: Node = o.find_child("Report_report_20261214_101010", true, false)
	var el: Button = riga.find_child("Elimina", true, false) if riga != null else null
	check(el != null, "tasto Elimina")
	if el != null:
		el.pressed.emit()
		eq(ReportArchivio.elenco(dir).size(), 2, "primo tocco: ancora lì")
		riga = o.find_child("Report_report_20261214_101010", true, false)
		(riga.find_child("Elimina", true, false) as Button).pressed.emit()
		eq(ReportArchivio.elenco(dir).size(), 1, "secondo tocco: cancellato")
	var es: Button = o.find_child("TastoEsporta", true, false)
	check(es != null and not es.disabled, "Esporta tutti")
	if es != null:
		es.pressed.emit()
		check(o.server() != null and o.server().acceso(), "server acceso")
		check(o.find_child("RiquadroEsporta", true, false) != null, "riquadro con l'indirizzo")
		(o.find_child("TastoFerma", true, false) as Button).pressed.emit()
		check(not o.server().acceso(), "fermato")
	ReportArchivio.elimina_tutti(dir)
	_finisci(o)
	return done()
