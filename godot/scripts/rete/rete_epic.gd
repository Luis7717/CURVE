# 1 contro 1 su internet con Epic Online Services (Luis 2026-12-28: "Ok proviamo a metterlo in gioco"): stanze
# ("lobby") e collegamento diretto tra i due telefoni, gratis, senza account per chi gioca (identità anonima).
# Figlio di rete_lan.gd, che gli passa manda()/chiudi() e riemette i suoi segnali: menu e partita non sanno se sotto
# c'è il Wi-Fi o Epic.
# - cerca_avversario(): entra in una stanza libera o ne apre una e aspetta;
# - crea_con_codice() / entra_con_codice(c): stanza di un amico con un codice di CODICE_CIFRE cifre.
# Si gioca solo tra telefoni con lo stesso gioco (versione) e lo stesso sistema (gioco()): iPhone e Android potrebbero
# fare i conti in virgola diversi e vedere due partite diverse.
# Il plugin (addons/epic-online-services-godot, 3.1.0) e override.cfg che lo accende stanno fuori da git, le chiavi in
# Documenti/epic_chiavi.txt: senza, disponibile() è falso e i tasti non compaiono (build dei telefoni comprese). Per
# questo qui il plugin si usa solo per nome dei nodi, mai con le sue classi.
extends Node

signal collegato
signal scollegato
signal messaggio(msg: Dictionary)

const FILE_CHIAVI := "epic_chiavi.txt"
const CHIAVI := {"Product ID": "product_id", "Sandbox ID": "sandbox_id", "Deployment ID": "deployment_id",
	"Client ID": "client_id", "Client Secret": "client_secret"}
const CREDENZIALI := "res://addons/epic-online-services-godot/heos/hcredentials.gd"
const TRASPORTO_EPIC := 1       # HMultiplayer.Transport.EOS
const STANZA := "curve:1v1"
const CODICE_CIFRE := 6
const PEZZO := 1000             # byte per pacchetto (Epic ne accetta al massimo 1170)
const MESSAGGIO_MAX := 512 * 1024
const PING_N := 12
const PING_OGNI_S := 0.08
const MISURA_MAX_MS := 2500
const RITARDO_MIN := 6          # turni (0,1 s, come il Wi-Fi)
const RITARDO_MAX := 24         # turni (0,4 s): oltre il dito si sentirebbe troppo in ritardo
const MARGINE_MS := 30.0        # oltre al viaggio: un fotogramma per telefono

var attiva := false             # una ricerca o una partita con Epic è in corso
var connesso := false
var ospita := false
var _arrivo := PackedByteArray()
var _attesa: Array = []         # messaggi arrivati prima di collegato
var _rtt: Array = []            # andata e ritorno in ms
var _inizio_misura := 0
var _giro := 0                  # cambia a ogni chiudi(): le attese vecchie si fermano


static func percorso_chiavi() -> String:
	return OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join(FILE_CHIAVI)


static func disponibile(albero: SceneTree) -> bool:
	return albero.root.has_node("HMultiplayer") and ResourceLoader.exists(CREDENZIALI) and FileAccess.file_exists(percorso_chiavi())


## righe "Nome = valore" → {product_id, ...}; {} se ne manca una
static func leggi_chiavi(testo: String) -> Dictionary:
	var out := {}
	for riga: String in testo.split("\n"):
		var i := riga.find("=")
		if i > 0 and CHIAVI.has(riga.left(i).strip_edges()):
			var v := riga.substr(i + 1).strip_edges()
			if v != "":
				out[CHIAVI[riga.left(i).strip_edges()]] = v
	return out if out.size() == CHIAVI.size() else {}


## chi può giocare insieme: stessa versione del gioco e stesso sistema
static func gioco() -> String:
	return "%s|%s" % [ProjectSettings.get_setting("application/config/version", ""), OS.get_name()]


static func codice_valido(c: String) -> bool:
	return c.length() == CODICE_CIFRE and c.is_valid_int() and not c.contains("-") and not c.contains("+")


## turni di ritardo dei comandi per un'andata e ritorno di rtt_ms: metà viaggio più il margine
static func ritardo_per(rtt_ms: float) -> int:
	return clampi(ceili((rtt_ms / 2.0 + MARGINE_MS) * 60.0 / 1000.0), RITARDO_MIN, RITARDO_MAX)


func _n(nome: String) -> Node:
	return get_tree().root.get_node(nome)


# ---------------------------------------------------------------- stanze
## "" se è partita (poi arriva collegato), altrimenti il motivo: "rete", "spento", "codice", "nessuna", "diversi"
## (testi in uno_contro_uno.gd MOTIVI)
func cerca_avversario(nome: String) -> String:
	return await _apri(nome, func(hm: Node) -> bool:
		return await hm.quick_join_async(_stanza({"tipo": "veloce", "gioco": gioco()})))


func crea_con_codice(nome: String, codice: String) -> String:
	return await _apri(nome, func(hm: Node) -> bool:
		return await hm.host_async(_stanza({"tipo": "amico", "gioco": gioco(), "codice": codice})))


func entra_con_codice(nome: String, codice: String) -> String:
	if not codice_valido(codice):
		return "codice"
	var perche := [""]
	var err: String = await _apri(nome, func(hm: Node) -> bool:
		var trovate: Array = await _n("HLobbies").search_by_attribute_async({"tipo": "amico", "codice": codice})
		if trovate.is_empty():
			perche[0] = "nessuna"
			return false
		if str(trovate[0].get_attribute_value("gioco", "")) != gioco():
			perche[0] = "diversi"
			return false
		return await hm.join_async(trovate[0]))
	return perche[0] if err != "" and perche[0] != "" else err


static func nuovo_codice() -> String:
	return str(randi_range(int(pow(10, CODICE_CIFRE - 1)), int(pow(10, CODICE_CIFRE)) - 1))


static func _stanza(attributi: Dictionary) -> Dictionary:
	return {"max_players": 2, "bucket_id": STANZA, "attributes": attributi}


func _apri(nome: String, azione: Callable) -> String:
	await _ferma()
	var giro := _giro
	attiva = true
	var err: String = await _accedi(nome)
	if giro != _giro:
		return ""
	if err == "":
		var hm := _n("HMultiplayer")
		hm.transport = TRASPORTO_EPIC
		hm.eos_socket_name = "CURVE"
		_collega_segnali(hm)
		if not await azione.call(hm) and giro == _giro:
			err = "rete"
	if err != "" and giro == _giro:
		attiva = false
	return err if giro == _giro else ""


## accende Epic (una volta) ed entra con l'identità anonima di questo telefono
func _accedi(nome: String) -> String:
	if not _n("HPlatform").is_ready():
		var chiavi := leggi_chiavi(FileAccess.get_file_as_string(percorso_chiavi()))
		if chiavi.is_empty():
			return "spento"
		var c: Object = (load(CREDENZIALI) as GDScript).new()
		c.product_name = "CURVE"
		c.product_version = str(ProjectSettings.get_setting("application/config/version", "1.0"))
		for k: String in chiavi:
			c.set(k, chiavi[k])
		if not await _n("HPlatform").setup_eos_async(c):
			return "spento"
	if not _n("HAuth").is_logged_in():
		if "--epic-nuovo" in OS.get_cmdline_user_args(): # prova: due giochi sullo stesso PC, due identità
			await _n("HAuth").delete_device_id_async()
		if not await _n("HAuth").login_anonymous_async(nome.left(32) if nome != "" else "CURVE"):
			return "rete"
	return ""


func _collega_segnali(hm: Node) -> void:
	for coppia: Array in [[hm.peer_joined, _arrivato], [hm.ended, _finita], [multiplayer.peer_packet, _pacchetto]]:
		if not (coppia[0] as Signal).is_connected(coppia[1]):
			(coppia[0] as Signal).connect(coppia[1])


func _arrivato(_id: int) -> void:
	if not attiva or connesso:
		return
	connesso = true
	ospita = _n("HMultiplayer").is_host()
	_inizio_misura = Time.get_ticks_msec()
	_misura()
	collegato.emit()
	var prima := _attesa
	_attesa = []
	for msg: Dictionary in prima:
		messaggio.emit(msg)
	if not _n("HMultiplayer").peer_left.is_connected(_perso):
		_n("HMultiplayer").peer_left.connect(_perso)


func _perso(_id: int) -> void:
	_finita(0)


func _finita(_motivo: int) -> void:
	var era := connesso
	connesso = false
	if era and attiva:
		scollegato.emit()


func chiudi() -> void:
	_ferma()


func _ferma() -> void:
	_giro += 1
	var era := attiva
	attiva = false
	connesso = false
	ospita = false
	_arrivo.clear()
	_attesa = []
	_rtt = []
	if era and is_inside_tree() and _n("HPlatform").is_ready(): # fuori dall'albero = il gioco si sta chiudendo
		await _n("HMultiplayer").leave_async()


# ---------------------------------------------------------------- messaggi
## i messaggi grandi (le squadre) si spezzano: primo byte 1 = ultimo pezzo; arrivano sicuri e in ordine
func manda(msg: Dictionary) -> void:
	if not connesso:
		return
	var b := var_to_bytes(msg)
	for pezzo: PackedByteArray in spezza(b):
		(multiplayer as SceneMultiplayer).send_bytes(pezzo, 0, MultiplayerPeer.TRANSFER_MODE_RELIABLE)


static func spezza(b: PackedByteArray) -> Array:
	var out: Array = []
	var i := 0
	while i < b.size():
		var p := PackedByteArray([1 if i + PEZZO >= b.size() else 0])
		p.append_array(b.slice(i, i + PEZZO))
		out.append(p)
		i += PEZZO
	return out


## aggiunge un pezzo; ritorna il messaggio intero quando è l'ultimo, altrimenti null
func unisci(p: PackedByteArray) -> Variant:
	if p.size() < 2 or _arrivo.size() + p.size() > MESSAGGIO_MAX:
		_arrivo.clear()
		return null
	_arrivo.append_array(p.slice(1))
	if p[0] == 0:
		return null
	var msg: Variant = bytes_to_var(_arrivo) # senza oggetti: dati di un altro telefono, mai codice
	_arrivo.clear()
	return msg if msg is Dictionary else null


func _pacchetto(_id: int, b: PackedByteArray) -> void:
	if not attiva:
		return
	var msg: Variant = unisci(b)
	if msg == null:
		return
	match str(msg.get("t", "")):
		"ping":
			manda({"t": "pong", "o": msg.get("o", 0)})
		"pong":
			if msg.get("o") is int:
				_rtt.append(clampf((Time.get_ticks_usec() - int(msg.o)) / 1000.0, 0.0, 5000.0))
		_:
			if connesso:
				messaggio.emit(msg)
			else:
				_attesa.append(msg)


# ---------------------------------------------------------------- ritardo
func _misura() -> void:
	var giro := _giro
	for i in PING_N:
		if giro != _giro or not connesso:
			return
		manda({"t": "ping", "o": Time.get_ticks_usec()})
		await get_tree().create_timer(PING_OGNI_S).timeout


## turni di ritardo per questo collegamento (aspetta la misura): tra i viaggi conta uno dei più lenti
func ritardo() -> int:
	while connesso and _rtt.size() < PING_N and Time.get_ticks_msec() - _inizio_misura < MISURA_MAX_MS:
		await get_tree().process_frame
	if _rtt.is_empty():
		return RITARDO_MAX
	var v := _rtt.duplicate()
	v.sort()
	return ritardo_per(v[int((v.size() - 1) * 0.9)])
