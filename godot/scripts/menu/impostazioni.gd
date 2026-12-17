# Impostazioni (settings() di src/ui.js): lingua (settings.lingua, Lingua), durata di un tempo, difficoltà, portiere, nomi sopra i giocatori, audio; in più musica e
# vibrazione (campi nuovi del salvataggio, accesi se mancano); stile della divisa e stemma; cancella la carriera
# (secondo tocco = conferma). Ogni scelta si salva subito e avvisa App (App.impostazioni(), come api.settings).
extends MenuSchermata

const ReportSalvatiCartella := preload("res://scripts/partita/registrazione.gd").CARTELLA
var _conferma := false
var _conferma_rc := false


func prepara() -> void:
	titolo = "Impostazioni"


func costruisci() -> void:
	var s := stato()
	if s.is_empty():
		return
	var st: Dictionary = s.get("settings", {})
	# lingua (Luis 2026-12-03, "fallo multilingua"): automatica = quella del telefono; i nomi nella loro lingua
	var lingue: Array = [["", "Automatica (telefono)"]]
	for l: Array in Lingua.LINGUE:
		lingue.append(l)
	_opzioni(st, "Lingua", "lingua", lingue, "")
	_opzioni(st, "Durata di un tempo", "half", [[60, "1:00"], [90, "1:30"], [150, "2:30"], [240, "4:00"], [360, "6:00"]], 60)
	_opzioni(st, "Difficoltà avversari", "diff", [[0, "Facile"], [1, "Normale"], [2, "Difficile"]], 1)
	_opzioni(st, "Portiere", "gkManuale", [[false, "Automatico"], [true, "Manuale (prova)"]], false)
	_opzioni(st, "Nomi sopra i giocatori", "nomi", [["tutti", "Rallenty e portatore"], ["pallone", "Sempre pallone e controllato"], ["nessuno", "Nessuno"]], "tutti")
	_opzioni(st, "Audio", "sound", [[true, "Acceso"], [false, "Spento"]], true)
	_opzioni(st, "Musica", "music", [[true, "Accesa"], [false, "Spenta"]], true)
	_opzioni(st, "Vibrazione", "vibra", [[true, "Accesa"], [false, "Spenta"]], true)

	corpo.add_child(U.sezione("Squadra"))
	var g := U.griglia(2, 8, 8)
	var kit := U.bottone("Stile della divisa", "", func() -> void: vai("editor", {"flow": "kit"}), 48)
	kit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(kit)
	var cr := U.bottone("", "", func() -> void: vai("editor", {"flow": "crest"}), 48)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var k := D.kit(s.kit)
	U.contenuto_centrato(cr, MenuStemma.nuovo(carriera().crest(), int(k[1]), int(k[2]), Vector2(22, 26)), "Stemma", 16, T.TXT, T.PESO_FORTE)
	g.add_child(cr)
	corpo.add_child(g)

	corpo.add_child(U.sezione("Carriera"))
	# rivedere la guida dei menu (Luis 2026-12-04): tutto da capo, si riparte dalla casa
	var rg := U.bottone("Rivedi la guida", "", func() -> void:
		GuidaMenu.ricomincia(stato())
		salva()
		vai("hub"), 48)
	rg.set_meta("guida", "rivedi")
	corpo.add_child(rg)
	# ricomincia da capo con la stessa squadra e lo stesso campione (Luis 2026-12-01)
	var rc := U.bottone("Ricomincia da capo", "", Callable())
	rc.pressed.connect(func() -> void:
		if U.al_tocco.is_valid():
			U.al_tocco.call()
		if not _conferma_rc:
			_conferma_rc = true
			rc.text = "Sicuro? Si riparte dalla Terza Divisione"
			return
		carriera().ricomincia()
		vai("hub")) # come una nuova carriera, ma senza tutorial (Luis 2026-12-02: "in pratica salto il tutorial")
	corpo.add_child(rc)
	corpo.add_child(U.paragrafo("Come una nuova carriera, senza rifare squadra e campione: restano nome, maglie, stemma e l'aspetto e il ruolo del campione (le sue statistiche ripartono). Tutto il resto da zero: rosa, crediti, divisione, pacchetti e obiettivi. Il tutorial si salta.", 12.5, T.DIM, T.PESO_MEDIO))
	var w := U.bottone("Cancella la carriera salvata", "BtnFantasma", Callable())
	w.pressed.connect(func() -> void:
		if U.al_tocco.is_valid():
			U.al_tocco.call()
		if not _conferma:
			_conferma = true
			w.text = "Sicuro? Tocca di nuovo per cancellare tutto"
			return
		carriera().reset()
		vai("nuova_carriera"))
	corpo.add_child(w)
	# report della partita (Luis 2026-12-14): esportarli sul PC e cancellarli (report_salvati.gd)
	corpo.add_child(U.sezione("Report"))
	var n_report := ReportArchivio.elenco(ReportSalvatiCartella).size()
	var rep := U.bottone(Lingua.t("Report salvati (%d)") % n_report, "", func() -> void: vai("report_salvati"), 48)
	rep.name = "TastoReportSalvati"
	corpo.add_child(rep)
	# log dell'app (Luis 2026-12-17): lag, blocchi e crash (diario_app.gd)
	corpo.add_child(U.sezione("Log"))
	var lg := U.bottone("Scarica il log", "", _scarica_log, 48)
	lg.name = "TastoScaricaLog"
	corpo.add_child(lg)
	corpo.add_child(U.paragrafo("Se il gioco va a scatti, si blocca o si chiude da solo, riaprilo, scarica questo file e mandalo a chi ha fatto il gioco: dice cosa è successo. Dentro ci sono solo il modello del telefono e quello che ha fatto il gioco.", 12.5, T.DIM, T.PESO_MEDIO))
	# numero della versione (Luis 2026-12-01: "così almeno riesco a capire" se l'app si è aggiornata)
	corpo.add_child(U.testo(Lingua.t("Versione %s") % versione(), 13.0, T.TXT, T.PESO_MEDIO, HORIZONTAL_ALIGNMENT_CENTER))


func _scarica_log() -> void:
	var d := DiarioApp.di(get_tree())
	if d == null:
		return
	ScaricaLog.avvia(d, func(testo: String) -> void:
		if is_inside_tree():
			toast(testo))


## numero della versione dell'app (application/config/version di project.godot, uguale a short_version dell'IPA)
static func versione() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "?"))


func _opzioni(st: Dictionary, nome: String, chiave: String, valori: Array, predefinito: Variant) -> void:
	corpo.add_child(U.sezione(nome))
	var attuale: Variant = st.get(chiave, predefinito)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	for v: Array in valori:
		var on := str(attuale) == str(v[0])
		chips.add_child(U.chip(v[1], on, _imposta.bind(chiave, v[0])))
	chips.set_meta("guida", chiave)   # guida dei menu (guida.gd)
	corpo.add_child(chips)


func _imposta(chiave: String, valore: Variant) -> void:
	var s := stato()
	if not s.has("settings"):
		s.settings = {}
	s.settings[chiave] = valore
	salva()
	var ap := app()
	if ap != null and ap.has_method("impostazioni"):
		ap.impostazioni()
	ridisegna()
