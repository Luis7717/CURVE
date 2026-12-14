# Report salvati (Luis 2026-12-14: "un tasto nel gioco per esportare tutti i report... nella stessa schermata posso
# cancellarli o esportarli... anche singoli... te li do solo una volta, poi li cancello"), da Impostazioni.
# In alto Esporta tutti (accende ServerReport: indirizzo da aprire sul PC sulla stessa Wi-Fi, "scaricati: N", Ferma)
# ed Elimina tutti (secondo tocco = conferma); sotto un riquadro per report (data, partita, il problema, MB) con
# Elimina (secondo tocco = conferma). I file li legge e cancella ReportArchivio (scripts/partita/report_archivio.gd).
extends MenuSchermata

const Reg := preload("res://scripts/partita/registrazione.gd")

var cartella := Reg.CARTELLA
var _server: ServerReport = null
var _scaricati := 0
var _conferma := ""          # nome del report (o "*" = tutti) che aspetta il secondo tocco


func prepara() -> void:
	titolo = "Report salvati"
	indietro = "impostazioni"
	if arg is Dictionary and (arg as Dictionary).has("cartella"): # prove
		cartella = String(arg.cartella)


func costruisci() -> void:
	var tutti := ReportArchivio.elenco(cartella)
	corpo.add_child(U.paragrafo("Ogni report ha il video degli ultimi 10 secondi, i tocchi e il problema che hai scritto. Esportali sul PC, poi cancellali per fare spazio.", 13, T.NOTE, T.PESO_MEDIO))
	if _server != null and _server.acceso():
		corpo.add_child(_riquadro_esporta())
	else:
		var es := U.bottone("Esporta tutti", "BtnGrande", _esporta, 52)
		es.name = "TastoEsporta"
		es.disabled = tutti.is_empty()
		corpo.add_child(es)
	var el := U.bottone("Sicuro? Tocca di nuovo per cancellarli tutti" if _conferma == "*" else "Elimina tutti", "BtnFantasma",
		func() -> void: _elimina("*"), 46)
	el.name = "TastoEliminaTutti"
	el.disabled = tutti.is_empty()
	corpo.add_child(el)
	corpo.add_child(U.sezione(Lingua.t("Report (%d)") % tutti.size()))
	if tutti.is_empty():
		corpo.add_child(U.paragrafo("Nessun report. In partita: pausa → Report.", 13, T.DIM, T.PESO_MEDIO))
	for r: Dictionary in tutti:
		corpo.add_child(_riga(r))


func _riga(r: Dictionary) -> Control:
	var carta := U.pannello("Carta")
	carta.name = "Report_" + String(r.nome)
	var v := U.vbox(6)
	carta.add_child(v)
	var su := U.hbox(8)
	var t := U.testo("%s · %s %s" % [r.quando, Lingua.t(String(r.titolo)) if r.titolo != "" else "", r.risultato], 14, T.TXT, T.PESO_FORTE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	su.add_child(t)
	su.add_child(U.testo("%.1f MB" % (float(r.byte) / 1048576.0), 12, T.DIM, T.PESO_MEDIO))
	v.add_child(su)
	var problema := String(r.problema)
	if problema != "":
		v.add_child(U.paragrafo(problema if problema.length() <= 160 else problema.left(160) + "…", 13, T.NOTE, T.PESO_MEDIO))
	var conferma := _conferma == String(r.nome)
	var el := U.bottone("Sicuro? Tocca di nuovo" if conferma else "Elimina", "BtnFantasma", func() -> void: _elimina(String(r.nome)), 40)
	el.name = "Elimina"
	v.add_child(el)
	return carta


func _riquadro_esporta() -> Control:
	var carta := U.pannello("Carta")
	carta.name = "RiquadroEsporta"
	var v := U.vbox(8)
	carta.add_child(v)
	v.add_child(U.testo("Esportazione accesa", 15, T.GOOD, T.PESO_NERO))
	v.add_child(U.paragrafo("Sul PC collegato alla stessa Wi-Fi apri nel browser:", 13, T.NOTE, T.PESO_MEDIO))
	var ind := ServerReport.indirizzi()
	if ind.is_empty():
		v.add_child(U.paragrafo("Wi-Fi non trovata: collega il telefono a una rete Wi-Fi.", 13, T.BAD, T.PESO_FORTE))
	for a: String in ind:
		var l := U.testo(a, 20, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER)
		l.name = "Indirizzo"
		v.add_child(l)
	v.add_child(U.paragrafo("Lì c'è «Scarica tutti (zip)». Tieni aperta questa schermata finché il PC ha finito.", 12.5, T.DIM, T.PESO_MEDIO))
	v.add_child(U.testo(Lingua.t("File scaricati: %d") % _scaricati, 13, T.TXT, T.PESO_FORTE))
	var f := U.bottone("Ferma l'esportazione", "", _ferma, 46)
	f.name = "TastoFerma"
	v.add_child(f)
	return carta


func _esporta() -> void:
	if _server == null:
		_server = ServerReport.new()
		_server.cartella = cartella
		_server.scaricato.connect(func(_c: String) -> void:
			_scaricati += 1
			ridisegna())
		add_child(_server)
	_scaricati = 0
	if not _server.avvia():
		toast("Esportazione non riuscita: riprova")
	ridisegna()


func _ferma() -> void:
	if _server != null:
		_server.ferma()
	ridisegna()


func _elimina(nome: String) -> void:
	if U.al_tocco.is_valid():
		U.al_tocco.call()
	if _conferma != nome:
		_conferma = nome
		ridisegna()
		return
	_conferma = ""
	if nome == "*":
		ReportArchivio.elimina_tutti(cartella)
	else:
		ReportArchivio.elimina(cartella, nome)
	toast("Report cancellato" if nome != "*" else "Report cancellati")
	ridisegna()


## server dell'esportazione (prove)
func server() -> ServerReport:
	return _server
