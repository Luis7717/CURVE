# 1 contro 1 in Wi-Fi (Luis 2026-12-01: "puoi mettere l'1v1 local?", "tutto anche il multiplayer"; scelte sue: solo
# Wi-Fi, ognuno con la propria rosa). Due telefoni sulla stessa rete Wi-Fi:
# - "Crea la sfida": questo telefono ospita (scripts/rete/rete_lan.gd crea()) e mostra il suo indirizzo;
# - "Entra in una sfida": l'elenco delle sfide trovate sulla rete (annuncio) o l'indirizzo scritto a mano (su iPhone
#   l'annuncio può non arrivare), con un tastierino del gioco.
# Accordo: chi entra manda {t: "ciao", v, squadra: Carriera.squadraPartita()}; chi ospita prepara la partita
# (App.opzioni_uno_contro_uno: sua squadra in casa, durata dei suoi tempi) e manda {t: "via", opz}; tutti e due
# Su internet (rete_epic.gd, solo se disponibile): "Trova avversario" e "Gioca con un amico" (codice di 6 cifre);
# poi stesso accordo, con in più opz.ritardo misurato sul collegamento.
# partono (App.gioca_uno_contro_uno, me = 0 chi ospita, 1 chi entra). La partita va a turni insieme (lockstep.gd).
extends MenuSchermata

const ReteLan := preload("res://scripts/rete/rete_lan.gd")
const ReteEpic := preload("res://scripts/rete/rete_epic.gd")

# motivi di rete_epic.gd
const MOTIVI := {
	"rete": "Collegamento a internet non riuscito",
	"spento": "Partite online non disponibili",
	"codice": "Codice non valido",
	"nessuna": "Nessuna sfida con questo codice",
	"diversi": "Serve la stessa versione del gioco e lo stesso tipo di telefono",
}

var _fase := "scelta"           # "scelta", "ospita", "cerca", "collega"; su internet "trova", "amico", "codice"
var _trovate := {}              # ip → nome della squadra
var _ip := ""                   # indirizzo scritto a mano
var _codice := ""               # codice della stanza (creata qui) o scritto a mano
var _avviso := ""
var _rete: Node = null


func prepara() -> void:
	titolo = "1 contro 1"


func _ready() -> void:
	super._ready()
	if is_inside_tree():
		_rete = ReteLan.di(get_tree())
		_rete.trovata.connect(_trovata)
		_rete.collegato.connect(_collegato)
		_rete.scollegato.connect(_scollegato)
		_rete.messaggio.connect(_messaggio)


func _exit_tree() -> void:
	if _rete != null:
		for coppia: Array in [[_rete.trovata, _trovata], [_rete.collegato, _collegato], [_rete.scollegato, _scollegato], [_rete.messaggio, _messaggio]]:
			if (coppia[0] as Signal).is_connected(coppia[1]):
				(coppia[0] as Signal).disconnect(coppia[1])
		if _fase != "via":
			_rete.chiudi()


## guida dei menu: solo nella scelta iniziale (non mentre si crea o si cerca una sfida)
func nome_guida() -> String:
	return super() if _fase == "scelta" and not stato().is_empty() else ""


func costruisci() -> void:
	if stato().is_empty():
		corpo.add_child(U.paragrafo("Prima crea la tua squadra.", 15))
		return
	if _avviso != "":
		corpo.add_child(U.bb("[color=#ff7079][b]%s[/b][/color]" % U.esc(_avviso), 14, T.TXT))
	match _fase:
		"scelta":
			_scelta()
		"ospita":
			_ospita()
		"cerca":
			_cerca()
		"trova":
			corpo.add_child(U.paragrafo("Cerco un avversario...", 16, T.TXT, T.PESO_FORTE))
			corpo.add_child(U.bottone("Annulla", "BtnFantasma", _annulla, 46))
		"amico":
			_amico()
		"codice":
			_codice_mio()
		_:
			corpo.add_child(U.paragrafo("Collegamento in corso...", 16, T.TXT, T.PESO_FORTE))
			corpo.add_child(U.bottone("Annulla", "BtnFantasma", _annulla, 46))


func _scelta() -> void:
	if is_inside_tree() and ReteEpic.disponibile(get_tree()):
		_scelta_online()
	var carta := U.pannello("Carta")
	var v := U.vbox(10)
	carta.add_child(v)
	v.add_child(U.paragrafo("Sfida un amico vicino: tutti e due sulla stessa rete Wi-Fi, ognuno con la sua squadra.", 15, T.TXT, T.PESO_MEDIO))
	var crea := U.bottone("Crea la sfida", "BtnGrande", _crea, 56)
	crea.set_meta("guida", "crea")
	v.add_child(crea)
	var entra := U.bottone("Entra in una sfida", "", _entra_menu, 50)
	entra.set_meta("guida", "entra")
	v.add_child(entra)
	corpo.add_child(carta)
	corpo.add_child(U.paragrafo("Chi crea la sfida gioca in casa e sceglie la durata (quella delle sue Impostazioni). Su iPhone, la prima volta, permetti l'accesso alla rete locale.", 12.5, T.DIM, T.PESO_MEDIO))


func _scelta_online() -> void:
	var carta := U.pannello("Carta")
	var v := U.vbox(10)
	carta.add_child(v)
	v.add_child(U.paragrafo("Gioca su internet, ognuno con la sua squadra.", 15, T.TXT, T.PESO_MEDIO))
	v.add_child(U.bottone("Trova avversario", "BtnGrande", _trova, 56))
	v.add_child(U.bottone("Gioca con un amico", "", func() -> void:
		_codice = ""
		_avviso = ""
		_fase = "amico"
		ridisegna(), 50))
	corpo.add_child(carta)


func _trova() -> void:
	_online("trova", _rete.epic.cerca_avversario.bind(str(stato().club)), "scelta")


## apre la stanza (azione) mostrando la fase; se non riesce torna alla fase `dopo` col motivo
func _online(fase: String, azione: Callable, dopo: String) -> void:
	_avviso = ""
	_fase = fase
	ridisegna()
	var err: String = await azione.call()
	if not is_inside_tree() or _fase != fase or err == "":
		return
	_avviso = str(MOTIVI.get(err, MOTIVI.rete))
	_fase = dopo
	ridisegna()


func _amico() -> void:
	var c1 := U.pannello("Carta")
	c1.add_child(U.bottone("Crea un codice", "BtnGrande", func() -> void:
		_codice = ReteEpic.nuovo_codice()
		_online("codice", _rete.epic.crea_con_codice.bind(str(stato().club), _codice), "amico"), 56))
	corpo.add_child(c1)
	var c2 := U.pannello("Carta")
	var v := U.vbox(8)
	c2.add_child(v)
	v.add_child(U.testo("Codice dell'amico", 15, T.TXT, T.PESO_NERO))
	v.add_child(U.testo(_codice if _codice != "" else "—", 26, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
	var g := U.griglia(3, 8, 8)
	for t: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"]:
		var b := U.bottone(t, "BtnFantasma", _cifra.bind(t), 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = t == ""
		g.add_child(b)
	v.add_child(g)
	var e := U.bottone("Entra", "BtnGrande", func() -> void:
		_online("collega", _rete.epic.entra_con_codice.bind(str(stato().club), _codice), "amico"), 52)
	e.disabled = not ReteEpic.codice_valido(_codice)
	v.add_child(e)
	corpo.add_child(c2)
	corpo.add_child(U.bottone("Annulla", "BtnFantasma", _annulla, 46))


func _cifra(t: String) -> void:
	if t == "⌫":
		_codice = _codice.left(maxi(0, _codice.length() - 1))
	elif _codice.length() < ReteEpic.CODICE_CIFRE:
		_codice += t
	ridisegna()


func _codice_mio() -> void:
	var carta := U.pannello("Carta")
	var v := U.vbox(10)
	carta.add_child(v)
	v.add_child(U.paragrafo("Manda questo codice al tuo amico: lo scrive in \"Gioca con un amico\".", 14, T.DIM, T.PESO_MEDIO))
	v.add_child(U.testo(_codice, 34, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(U.paragrafo("In attesa dell'amico...", 14, T.TXT, T.PESO_FORTE))
	corpo.add_child(carta)
	corpo.add_child(U.bottone("Annulla", "BtnFantasma", _annulla, 46))


func _crea() -> void:
	var err: String = _rete.crea(str(stato().club))
	if err != "":
		_avviso = err
		ridisegna()
		return
	_avviso = ""
	_fase = "ospita"
	ridisegna()


func _ospita() -> void:
	var carta := U.pannello("Carta")
	var v := U.vbox(10)
	carta.add_child(v)
	v.add_child(U.testo("Sfida aperta", 19, T.TXT, T.PESO_NERO))
	var ips := ReteLan.miei_ip()
	if ips.is_empty():
		v.add_child(U.paragrafo("Non trovo la rete Wi-Fi: collegati al Wi-Fi e riprova.", 14, T.BAD, T.PESO_MEDIO))
	else:
		v.add_child(U.paragrafo("Il tuo amico tocca \"Entra in una sfida\": ti vede nell'elenco, oppure scrive questo indirizzo:", 14, T.DIM, T.PESO_MEDIO))
		for ip: String in ips:
			v.add_child(U.testo(ip, 26, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(U.paragrafo("In attesa dell'amico...", 14, T.TXT, T.PESO_FORTE))
	corpo.add_child(carta)
	corpo.add_child(U.bottone("Annulla", "BtnFantasma", _annulla, 46))


func _entra_menu() -> void:
	_rete.chiudi()
	_rete.cerca()
	_trovate = {}
	_avviso = ""
	_fase = "cerca"
	ridisegna()


func _cerca() -> void:
	var carta := U.pannello("Carta")
	var v := U.vbox(8)
	carta.add_child(v)
	v.add_child(U.testo("Sfide vicine", 18, T.TXT, T.PESO_NERO))
	if _trovate.is_empty():
		v.add_child(U.paragrafo("Cerco... (se non compare, scrivi sotto l'indirizzo che vede il tuo amico)", 13.5, T.DIM, T.PESO_MEDIO))
	for ip: String in _trovate:
		v.add_child(U.bottone("%s · %s" % [str(_trovate[ip]), ip], "", _entra_ip.bind(ip), 48))
	corpo.add_child(carta)
	var c2 := U.pannello("Carta")
	var v2 := U.vbox(8)
	c2.add_child(v2)
	v2.add_child(U.testo("Indirizzo", 15, T.TXT, T.PESO_NERO))
	v2.add_child(U.testo(_ip if _ip != "" else "—", 26, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
	var g := U.griglia(4, 8, 8)
	for t: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "⌫"]:
		var b := U.bottone(t, "BtnFantasma", _tasto.bind(t), 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	v2.add_child(g)
	var e := U.bottone("Entra", "BtnGrande", func() -> void: _entra_ip(_ip), 52)
	e.disabled = not ReteLan.ip_valido(_ip)
	v2.add_child(e)
	corpo.add_child(c2)
	corpo.add_child(U.bottone("Annulla", "BtnFantasma", _annulla, 46))


func _tasto(t: String) -> void:
	if t == "⌫":
		_ip = _ip.left(maxi(0, _ip.length() - 1))
	elif _ip.length() < 15:
		_ip += t
	ridisegna()


func _trovata(ip: String, nome: String) -> void:
	if _fase == "cerca" and not _trovate.has(ip):
		_trovate[ip] = nome
		ridisegna()


func _entra_ip(ip: String) -> void:
	var err: String = _rete.entra(ip)
	if err != "":
		_avviso = err
		ridisegna()
		return
	_avviso = ""
	_fase = "collega"
	ridisegna()
	# senza risposta entro 8 s: indirizzo sbagliato o reti diverse
	get_tree().create_timer(8.0).timeout.connect(func() -> void:
		if is_instance_valid(self) and _fase == "collega" and not _rete.connesso:
			_rete.chiudi()
			_avviso = Lingua.t("Nessuna risposta da %s: siete sulla stessa rete Wi-Fi?") % ip
			_fase = "cerca"
			_rete.cerca()
			ridisegna())


func _annulla() -> void:
	_rete.chiudi()
	_fase = "scelta"
	_avviso = ""
	ridisegna()


func _collegato() -> void:
	if _rete.ospita:
		return # chi ospita aspetta il "ciao"
	var c := carriera()
	_rete.manda({"t": "ciao", "v": ReteLan.VERSIONE, "squadra": c.squadraPartita(), "nome": str(stato().club)})


func _scollegato() -> void:
	if _fase == "via":
		return
	_avviso = "L'avversario si è scollegato" if _rete.epic.attiva else "L'amico si è scollegato"
	_rete.chiudi()
	_fase = "scelta"
	ridisegna()


func _messaggio(msg: Dictionary) -> void:
	var app := get_node_or_null("/root/App")
	match str(msg.get("t", "")):
		"ciao":
			if not _rete.ospita or _fase in ["via", "accordo"]:
				return
			if int(msg.get("v", 0)) != ReteLan.VERSIONE:
				_rete.manda({"t": "no", "perche": "Versioni diverse del gioco: aggiornate tutti e due"})
				_avviso = "L'amico ha un'altra versione del gioco"
				ridisegna()
				return
			var sq: Variant = msg.get("squadra")
			if not squadra_valida(sq) or app == null:
				_rete.manda({"t": "no", "perche": "Squadra non valida"})
				return
			_fase = "accordo"
			var opz: Dictionary = app.opzioni_uno_contro_uno(sq)
			opz["ritardo"] = await _rete.ritardo()
			if not is_inside_tree() or not _rete.connesso or _fase != "accordo":
				return
			_rete.manda({"t": "via", "opz": opz})
			_fase = "via"
			app.gioca_uno_contro_uno(opz, 0)
		"via":
			if _rete.ospita or app == null:
				return
			var opz: Variant = msg.get("opz")
			if not (opz is Dictionary and squadra_valida(opz.get("squadra_a")) and squadra_valida(opz.get("squadra_b"))):
				_avviso = "Partita non valida"
				ridisegna()
				return
			_fase = "via"
			app.gioca_uno_contro_uno(opz, 1)
		"no":
			_avviso = str(msg.get("perche", "Sfida rifiutata")).left(80)
			_rete.chiudi()
			_fase = "scelta"
			ridisegna()


## squadra arrivata dall'altro telefono: almeno 11 giocatori con le statistiche e una formazione conosciuta
static func squadra_valida(sq: Variant) -> bool:
	if not sq is Dictionary or not sq.get("players") is Array or (sq.players as Array).size() < 11:
		return false
	if not str(sq.get("formation", "")) in Carriera.FORMATIONS:
		return false
	for p: Variant in sq.players:
		if not p is Dictionary or not str(p.get("pos", "")) in ["P", "D", "C", "A"]:
			return false
		for k: String in ["vel", "fis", "dri", "tir", "dif", "pas", "por"]:
			if not (p.get(k) is int or p.get(k) is float) or float(p.get(k)) < 0.0 or float(p.get(k)) > 120.0:
				return false
	return true
