# Flusso dell'app (autoload `App`): carriera corrente, schermate del menu, partita, fine partita e ritorno.
# La scena principale (scenes/app.tscn) chiama App.avvio() al primo fotogramma.
#
# API per i menu:
#   App.carriera                      la Carriera corrente (scripts/carriera/carriera.gd); App.carriera.s == null
#                                     se non c'è ancora una carriera (allora il menu propone di crearne una)
#   App.vai(schermata, arg = null)    mostra scenes/menu/<schermata>.tscn (se manca: segnaposto.tscn). Se la scena
#                                     ha `func apri(arg)` la si chiama subito dopo averla messa in scena; `arg` è anche
#                                     nel meta "arg" del nodo, leggibile già in _ready
#                                     (get_meta("arg") if has_meta("arg") else null: un meta null non viene scritto)
#   App.gioca_campionato()            prossima partita di campionato (Carriera.nextMatch)
#   App.gioca_amichevole(avversario)  amichevole: id di una squadra ("t3"), oppure livello (numero, come il web),
#                                     oppure null (livello della mia squadra)
#   App.allenamento()                 partita di allenamento (avversario debole, senza fine)
#   App.allenamento_libero(prova)     allenamento libero a punti: "tiri", "punizioni" o "rigori" (prove_tiro.gd);
#                                     finito o abbandonato si torna alla schermata "allenamento_libero"
#   App.ultimo_esito                  {esito, res, titolo, tipo} dell'ultima partita (anche come arg della schermata)
#   App.clic()                        suono del tocco (api.click del web), se l'audio è acceso
#   App.impostazioni()                applica subito le impostazioni della carriera (api.settings del web):
#                                     audio spento = bus principale muto (menu e partita); musica di sottofondo
#                                     (più brani a rotazione, scripts/menu/musiche.gd) solo nei menu, con audio e
#                                     musica accesi.
#                                     Durata, difficoltà e portiere valgono dalla partita dopo (le legge _partita);
#                                     la vibrazione la legge MenuSchermata._tocco a ogni tocco.
#   segnale schermata_cambiata(nome)
#
# Dopo la partita (risultato registrato al fischio finale, schermata cambiata col tasto "Continua"):
# campionato → Carriera.finishMatch + Carriera.dopoPartita (derby, crescita del campione, forma e infortuni,
# obiettivo a fine stagione) e schermata "dopo_partita" (arg = ultimo_esito, con res.season a fine stagione); amichevole finita → "dopo_partita" (res = null); amichevole abbandonata e
# allenamento → "hub" (casa della carriera, salvata). L'app che va in sottofondo salva subito.
#
# Prove da riga di comando (dopo "--"):
#   le opzioni della partita (--bot, --scena, --schermata, --veloce, --seme, --tempo, --vista-finta, --esci-a-fine,
#   --partita) senza --app fanno partire subito la partita di prova, come prima della fase 3;
#   --app forza il flusso dell'app; --salvataggio=user://altro.json usa un altro file;
#   --stagione-bot, --app-schermate=CARTELLA, --prova-uscite: vedi scripts/app_prove.gd; --esci-dopo=SEC esce dopo SEC secondi.
extends Node

signal schermata_cambiata(nome: String)

const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const ProveApp := preload("res://scripts/app_prove.gd")
const AudioPartita := preload("res://scripts/partita/audio_partita.gd")
const Meteo := preload("res://scripts/partita/meteo.gd")
const DiviseScript := preload("res://scripts/carriera/divise.gd")
const NomiGiocatori := preload("res://scripts/partita/nomi_giocatori.gd")
const ReteLan := preload("res://scripts/rete/rete_lan.gd")
const ProvaShader := preload("res://scripts/partita/prova_shader.gd")
const Musiche := preload("res://scripts/menu/musiche.gd")
const Obiettivi := preload("res://scripts/carriera/obiettivi.gd")
const MUSICA_VOLUME := 0.35     # come Sfx.music del web (gain 0,35)
const CLIC_HZ := 520.0          # tocco: come Sfx.click del web (triangolo 520 Hz, 0,05 s, volume 0,12)
const CLIC_DURATA := 0.05
const CLIC_VOLUME := 0.12
const SCENA_PARTITA := "res://scenes/partita.tscn"
const DIR_MENU := "res://scenes/menu/"
const SEGNAPOSTO := "res://scenes/menu/segnaposto.tscn"
const PRINCIPALE := "principale"
const DOPO_PARTITA := "dopo_partita"
const OPZIONI_PARTITA := ["bot", "scena", "schermata", "esci-a-fine", "veloce", "vista-finta", "seme", "tempo", "partita"]
const ALLENAMENTO_TEMPO := 99999.0  # l'allenamento non finisce da solo (come il web)
const AVVERSARIO_ALLENAMENTO := {"name": "Allenamento", "short": "ALL", "rating": 40, "seed": 7}
const AVVERSARIO_PROVE := {"name": "Allenamento", "short": "ALL", "rating": 60, "seed": 11} # portiere sempre uguale: record confrontabili
const ALLENAMENTO_LIBERO := "allenamento_libero"

var carriera: CarrieraScript
var schermata := ""
var partita: Node = null        # la scena della partita in corso (scripts/partita/gioco.gd)
var ultimo_esito := {}
var opzioni := {}               # opzioni da riga di comando

var _avviata := false
var _clic: AudioStreamPlayer
var _musica: AudioStreamPlayer
var _brani: Array[String] = []   # musiche dei menu che ci sono davvero (Musiche.disponibili)
var _brano := -1                  # indice in _brani del brano caricato
var _coda: Array[int] = []        # brani che restano da suonare in questo giro (Musiche.mazzo)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var parti := arg.substr(2).split("=", true, 1)
			opzioni[parti[0]] = parti[1] if parti.size() > 1 else "1"
	_avvia_diario()
	carriera = CarrieraScript.new()
	if opzioni.has("salvataggio"):
		carriera.percorso = opzioni.salvataggio
	carriera.load()
	if opzioni.has("lingua"):
		Lingua.forzata = str(opzioni.lingua)
	Lingua.applica(_lingua())
	_prepara_audio()
	# report salvati e non ancora arrivati al PC: partono da soli se il ricevitore è acceso (invio_report.gd)
	(func() -> void: InvioReport.di(get_tree()).invia()).call_deferred()   # dopo: la radice sta ancora aggiungendo i figli
	# a ogni cambio di schermata: musica sì/no (niente nella partita) e impostazioni di una carriera appena
	# creata o cancellata
	schermata_cambiata.connect(func(_nome: String) -> void: impostazioni())


## primo avvio (da scenes/app.tscn): menu principale, oppure subito la partita di prova se ci sono le sue opzioni
func avvio() -> void:
	if _avviata:
		return
	_avviata = true
	impostazioni()
	if opzioni.has("esci-dopo"):
		var t0 := Time.get_ticks_msec()
		var f0 := Engine.get_process_frames()
		get_tree().create_timer(float(opzioni["esci-dopo"])).timeout.connect(func() -> void:
			var secondi := maxf(0.001, (Time.get_ticks_msec() - t0) / 1000.0)
			print("FPS medi %.1f · schermata %s" % [(Engine.get_process_frames() - f0) / secondi, schermata]) # la build lo cerca
			Uscita.esci(get_tree(), 0)) # toglie la scena e lascia le risorse grafiche prima di uscire
	if not opzioni.has("app") and OPZIONI_PARTITA.any(func(k: String) -> bool: return opzioni.has(k)):
		_metti((load(SCENA_PARTITA) as PackedScene).instantiate()) # partita di prova: parte da sola
		schermata = "partita"
		return
	if opzioni.has("stagione-bot") or opzioni.has("app-schermate") or opzioni.has("prova-uscite"):
		add_child(ProveApp.new())
	await _prova_shader()
	vai(PRINCIPALE)


# telefoni che rifiutano lo shader dei giocatori (invisibili): si sceglie la versione che si vede, prima del menu
func _prova_shader() -> void:
	if DisplayServer.get_name() == "headless" or not (OS.has_feature("android") or opzioni.has("prova-shader")):
		return
	if not opzioni.has("prova-shader") and ProvaShader.gia_fatta():
		_segna("SHADER", "scelti prima: " + str(ProvaShader.Livelli.livelli))
		return
	var p := ProvaShader.new()
	p.rotto_sotto = int(opzioni.get("shader-rotto", 0))
	add_child(p)
	await p.prova()
	for r: String in p.righe:
		_segna("SHADER", r)
		if opzioni.has("prova-shader"):
			print("shader: ", r)
	p.queue_free()


## mostra una schermata del menu (scenes/menu/<nome>.tscn); se non esiste ancora, il segnaposto
func vai(nome: String, arg: Variant = null) -> void:
	var percorso := DIR_MENU + nome + ".tscn"
	if not ResourceLoader.exists(percorso):
		percorso = SEGNAPOSTO
	var n: Node = (load(percorso) as PackedScene).instantiate()
	if arg != null:
		n.set_meta("arg", arg)
	n.set_meta("schermata", nome)
	_metti(n)
	partita = null
	schermata = nome
	if n.has_method("apri"):
		n.apri(arg)
	schermata_cambiata.emit(nome)


func gioca_campionato() -> void:
	if not _ha_carriera():
		return
	var nm: Variant = carriera.nextMatch()
	if nm == null:
		vai(PRINCIPALE)
		return
	var derby := carriera.isDerby(nm.opp)
	var titolo := (Lingua.t("Derby · ") if derby else "") + Lingua.t("Giornata %d · %s") % [nm.day, Lingua.t(CarrieraScript.DIV_NAMES[nm.div])]
	if nm.get("coppa", false): # Champions (champions.gd)
		titolo = Lingua.t("Finale di Champions") if nm.get("finale", false) else Lingua.t("Champions · Turno %d") % int(nm.turno)
	# stadio (taglio e manto dell'erba) della squadra di casa: in casa il mio, fuori quello dell'avversario
	var stadio: Variant = carriera.s.get("seed") if nm.home else nm.opp.get("seed")
	_partita("campionato", carriera.avversarioPartita(nm.opp), titolo, float(carriera.s.settings.half), stadio, derby,
		Meteo.per_giornata(int(carriera.s.get("seed", 0)), int(carriera.s.get("season", 1)), int(ceil(float(nm.day) * Meteo.GIORNATE / carriera.giornate()))), {}, bool(nm.home))


## avversario: id di una squadra del campionato, oppure livello (numero), oppure null = livello della mia squadra
func gioca_amichevole(avversario: Variant = null) -> void:
	if not _ha_carriera():
		return
	var t: Dictionary
	if avversario is String and carriera.team(avversario) != null:
		t = carriera.team(avversario)
	else:
		var lvl: float = float(avversario) if (avversario is int or avversario is float) else float(carriera.myRating())
		t = {"name": "Amichevole", "short": "AMI", "kit": _kit_avversario(), "rating": lvl, "seed": randi() % 1000000000}
	_partita("amichevole", carriera.avversarioPartita(t), "Amichevole", float(carriera.s.settings.half))


func allenamento() -> void:
	if not _ha_carriera():
		return
	var t := AVVERSARIO_ALLENAMENTO.duplicate()
	t["kit"] = _kit_avversario()
	_partita("allenamento", carriera.avversarioPartita(t), "Allenamento guidato", ALLENAMENTO_TEMPO)


func allenamento_libero(prova: String) -> void:
	if not _ha_carriera():
		return
	var t := AVVERSARIO_PROVE.duplicate()
	t["kit"] = _kit_avversario()
	_partita("prove", carriera.avversarioPartita(t), "Allenamento libero", ALLENAMENTO_TEMPO, null, false, {}, {"prova": prova})


func _kit_avversario() -> int:
	return (int(carriera.s.kit) + 4) % CarrieraScript.KITS.size()


func _ha_carriera() -> bool:
	if carriera.s == null:
		push_warning("App: nessuna carriera, prima crearne una (App.carriera.create)")
		vai(PRINCIPALE)
		return false
	return true


## 1 contro 1 in Wi-Fi (chi ospita): opzioni della partita con la mia squadra (casa) e quella dell'amico (ospite),
## maglie ben distinguibili. Le spedisce all'altro telefono (uno_contro_uno.gd) e le usa anche lui (me = 1)
func opzioni_uno_contro_uno(ospite: Dictionary) -> Dictionary:
	var s: Dictionary = carriera.s
	var opz := {"squadra_a": carriera.squadraPartita(), "squadra_b": ospite, "tipo": "uno_contro_uno", "rete": true,
		"durata_tempo": float(s.settings.half), "seme": randi() % 1000000000, "titolo": "1 contro 1",
		"autoGk": true}
	var ko := DiviseScript.indice_di(ospite.get("kit", {}))
	if ko >= 0:
		DiviseScript.assegna(opz.squadra_a, int(s.kit), ospite, ko, true)
	return opz


## parte la partita del 1 contro 1 (opz di opzioni_uno_contro_uno; me = 0 chi ospita, 1 chi entra)
func gioca_uno_contro_uno(opz: Dictionary, me: int) -> void:
	if schermata == "partita":
		return
	var o := opz.duplicate()
	o["me"] = me
	o["rete"] = true
	o["tipo"] = "uno_contro_uno"
	o["nomi"] = NomiGiocatori.modo_valido(carriera.s.settings.get("nomi")) if carriera.s != null else "tutti"
	var scena: Node = (load(SCENA_PARTITA) as PackedScene).instantiate()
	scena.avvia(o)
	scena.finita.connect(_fine_partita.bind("1 contro 1"))
	scena.continua.connect(_continua)
	_metti(scena)
	partita = scena
	schermata = "partita"
	schermata_cambiata.emit("partita")


# stadio_seme: seme della squadra di casa (taglio e manto dell'erba); null = a caso col seme della partita
# meteo: {meteo, ora} previsti (campionato: gli stessi dell'hub); vuoto = a caso col seme della partita
# extra: altre opzioni di avvia() (allenamento libero: {prova})
# casa_mia: in campionato fuori casa la mia squadra è l'ospite (maglie: DiviseScript.assegna)
func _partita(tipo: String, avversario: Dictionary, titolo: String, durata: float, stadio_seme: Variant = null, derby := false, meteo := {}, extra := {}, casa_mia := true) -> void:
	if schermata == "partita":
		return # doppio tocco sul tasto: la partita sta già partendo
	var s: Dictionary = carriera.s
	# squadraPartita: niente infortunati, tutti a energia piena
	var opz := {"squadra_a": carriera.squadraPartita(), "squadra_b": avversario, "me": 0, "tipo": tipo,
		"durata_tempo": durata, "seme": randi() % 1000000000, "titolo": titolo, "autoGk": Carriera.portiere_auto(s.settings, tipo),
		"derby": derby, "nomi": NomiGiocatori.modo_valido(s.settings.get("nomi"))}
	# maglia di casa e da trasferta: le due squadre sempre ben distinguibili (Luis 2026-11-24)
	var ko := DiviseScript.indice_di(avversario.get("kit", {}))
	if ko >= 0:
		DiviseScript.assegna(opz.squadra_a, int(s.kit), avversario, ko, casa_mia)
	if tipo == "allenamento": # lezioni guidate: squadre senza stile di gioco, come sempre
		for k: String in ["squadra_a", "squadra_b"]:
			(opz[k] as Dictionary).erase("stileAtt")
			(opz[k] as Dictionary).erase("stileDif")
	if stadio_seme is int or stadio_seme is float:
		opz["stadio_seme"] = int(stadio_seme)
	opz.merge(meteo)
	opz.merge(extra)
	s.tut = int(s.get("tut", 0)) + 1 # partite iniziate (come il web)
	carriera.save()
	_segna("INIZIO", "partita %s · %s · tempo %d s" % [tipo, titolo, int(durata)])
	var scena: Node = (load(SCENA_PARTITA) as PackedScene).instantiate()
	scena.avvia(opz)
	scena.finita.connect(_fine_partita.bind(titolo))
	scena.continua.connect(_continua)
	_metti(scena)
	partita = scena
	schermata = "partita"
	schermata_cambiata.emit("partita")


# fischio finale o "Esci": il risultato si registra subito; la schermata cambia con "Continua" (o subito se si esce)
func _fine_partita(esito: Dictionary, titolo: String) -> void:
	var tipo: String = esito.tipo
	_segna("FISCHIO", "partita finita: %s · %s%s" % [tipo, titolo, " · abbandonata" if esito.get("abbandonata", false) else ""])
	if tipo == "allenamento":
		if esito.get("completato", false): # allenamento finito (come il web: tutDone)
			carriera.s.tutDone = true
		carriera.save() # anche se saltato: la carriera appena creata resta salvata
		# dopo il tutorial si va alla casa della carriera, non al titolo con "Nuova carriera" (Luis 2026-11-21)
		ultimo_esito = {}
		vai("hub" if carriera.s != null else PRINCIPALE)
		return
	if tipo == "prove": # i record li ha già salvati la partita (prove_tiro_regia.gd)
		carriera.save()
		ultimo_esito = {}
		vai(ALLENAMENTO_LIBERO)
		return
	if tipo == "uno_contro_uno": # 1 contro 1 in Wi-Fi: niente carriera; la rete si chiude poco dopo (l'ultimo messaggio parte)
		get_tree().create_timer(1.0).timeout.connect(func() -> void: ReteLan.di(get_tree()).chiudi())
		if esito.abbandonata:
			ultimo_esito = {}
			vai("uno_contro_uno")
			return
	if tipo == "amichevole" and esito.abbandonata:
		if carriera.tieniCampione():
			carriera.save()
		ultimo_esito = {}
		vai(PRINCIPALE)
		return
	var res: Variant = null
	if tipo == "campionato":
		var me: int = esito.me
		var mie: int = esito.gol_a if me == 0 else esito.gol_b
		var loro: int = esito.gol_b if me == 0 else esito.gol_a
		res = carriera.finishMatch(mie, loro, _marcatori_per_me(esito.marcatori, me))
		if (res as Dictionary).is_empty(): # nessuna partita da registrare (calendario finito o rotto)
			res = null
		else:
			res = carriera.dopoPartita(res, esito)
	# obiettivi giornalieri e traguardi (obiettivi.gd): partite della carriera (campionato, Champions, amichevole)
	var obiettivi: Array = []
	if (tipo == "campionato" or tipo == "amichevole") and not esito.abbandonata and carriera.s is Dictionary and not (carriera.s as Dictionary).is_empty():
		obiettivi = Obiettivi.dopo_partita(carriera, esito, res)
	ultimo_esito = {"esito": esito, "res": res, "titolo": titolo + (" · abbandonata" if esito.abbandonata else ""), "tipo": tipo,
		"obiettivi": obiettivi}
	if carriera.tieniCampione(): # sostituito in partita (Rosa e tattica): fuori partita torna titolare
		carriera.save()
	if esito.abbandonata:
		_continua()


func _continua() -> void:
	if schermata != "partita":
		return
	if ultimo_esito.is_empty():
		vai(PRINCIPALE)
	else:
		vai(DOPO_PARTITA, ultimo_esito)


# finishMatch conta i gol della squadra 0: se la persona fosse la squadra 1 si girano
static func _marcatori_per_me(log: Array, me: int) -> Array:
	if me == 0:
		return log
	return log.map(func(g: Dictionary) -> Dictionary:
		var c := g.duplicate()
		c.team = 1 - int(g.team)
		return c)


# diario dell'app (Luis 2026-12-17, diario_app.gd): il log da scaricare dalle Impostazioni. Senza schermo (test) solo
# con --diario
func _avvia_diario() -> void:
	if DisplayServer.get_name() == "headless" and not opzioni.has("diario"):
		return
	var d := DiarioApp.new()
	add_child(d)
	d.avvia()
	schermata_cambiata.connect(func(nome: String) -> void: d.schermata(nome))


func _segna(cosa: String, testo: String) -> void:
	var d := DiarioApp.di(get_tree())
	if d != null:
		d.scrivi(cosa, testo)


# sostituisce la scena corrente con `n`
func _metti(n: Node) -> void:
	var albero := get_tree()
	var vecchia := albero.current_scene
	albero.root.add_child(n)
	albero.current_scene = n
	if vecchia != null and vecchia != n:
		vecchia.queue_free()


# ---------------------------------------------------------------- suoni dei menu e impostazioni
func _prepara_audio() -> void:
	_clic = AudioStreamPlayer.new()
	_clic.name = "Clic"
	add_child(_clic)
	_musica = AudioStreamPlayer.new()
	_musica.name = "Musica"
	_musica.volume_db = linear_to_db(MUSICA_VOLUME)
	add_child(_musica)
	if DisplayServer.get_name() == "headless":
		return # senza schermo (prove, build) niente suoni, come audio_partita.gd
	_clic.stream = AudioPartita.tono_triangolo(CLIC_HZ, CLIC_DURATA, CLIC_VOLUME)
	_brani = Musiche.disponibili()
	_carica_brano()
	# finito un brano parte il successivo (i brani non sono in loop)
	_musica.finished.connect(func() -> void:
		_carica_brano()
		impostazioni())


# carica nel lettore il brano dopo quello attuale (a mazzo fin dall'avvio: tutti prima di ripeterne uno, mai lo stesso
# di fila); senza brani niente musica
func _carica_brano() -> void:
	if _coda.is_empty():
		_coda = Musiche.mazzo(_brani.size(), _brano, func() -> float: return randf())
	_brano = _coda.pop_front() if not _coda.is_empty() else -1
	_musica.stream = load(_brani[_brano]) as AudioStream if _brano >= 0 else null
	# volumi dei file molto diversi: ogni brano col suo correttivo (Musiche.VOLUME_DB)
	_musica.volume_db = linear_to_db(MUSICA_VOLUME) + (Musiche.volume_db(_brani[_brano]) if _brano >= 0 else 0.0)


## suono breve a ogni tocco nei menu (api.click del web)
func clic() -> void:
	if _clic != null and _clic.stream != null and _impostazione("sound"):
		_clic.play()


## applica subito le impostazioni (api.settings del web); la chiamano la schermata Impostazioni dopo ogni scelta,
## l'avvio e ogni cambio di schermata
func impostazioni() -> void:
	Lingua.applica(_lingua())
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not _impostazione("sound"))
	if _musica == null:
		return
	var suona := _musica.stream != null and _impostazione("sound") and _impostazione("music") 		and schermata != "" and schermata != "partita"
	if suona and not _musica.playing:
		_musica.play()
	elif not suona and _musica.playing:
		_musica.stop()
		# tornando al menu (dopo la partita o riaccesa la musica) parte un altro brano
		if _musica.stream != null:
			_carica_brano()


# lingua scelta nelle Impostazioni (settings.lingua; "" o senza carriera = lingua del telefono)
func _lingua() -> String:
	if carriera == null or carriera.s == null:
		return ""
	var st: Variant = carriera.s.get("settings")
	return str(st.get("lingua", "")) if st is Dictionary else ""


# impostazione della carriera (accese se mancano o se la carriera non c'è ancora: come SETTINGS_DEFAULT)
func _impostazione(chiave: String) -> bool:
	if carriera == null or carriera.s == null:
		return true
	var st: Variant = carriera.s.get("settings")
	return bool(st.get(chiave, true)) if st is Dictionary else true


# a fine programma si fermano i suoni (un suono ancora in corso resterebbe in memoria)
func _exit_tree() -> void:
	for p: AudioStreamPlayer in [_clic, _musica]:
		if p != null:
			p.stop()
			p.stream = null
	# e si lasciano le risorse grafiche condivise (variabili static): sul Mac della build, senza, a fine programma
	# uno shader risultava "leaked" (2026-11-22) e la prova della build falliva. Solo pulizia, niente attese
	Uscita.libera_cache_grafiche()


# l'app va in sottofondo o si chiude: si salva subito
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if carriera != null and carriera.s != null:
			carriera.save()
