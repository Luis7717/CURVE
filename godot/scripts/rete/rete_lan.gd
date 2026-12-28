# Collegamento Wi-Fi tra due telefoni per il 1 contro 1 (Luis 2026-12-01: "1v1 local... wifi"). Un nodo solo, appeso
# alla radice dell'albero (di()), che resta vivo dal menu alla partita.
# - crea(): questo telefono ospita (server ENet sulla PORTA) e si annuncia sulla rete ogni secondo (UDP broadcast
#   sulla PORTA_RICERCA: "TAG|versione|nome"). Mostra anche il suo indirizzo (miei_ip()): su iPhone l'annuncio può
#   non arrivare (permessi della rete locale), allora l'altro scrive l'indirizzo a mano.
# - cerca(): ascolta gli annunci (segnale trovata(ip, nome)); entra(ip): si collega.
# - manda(msg): Dictionary spedito sicuro e in ordine (var_to_bytes, senza oggetti); arrivano col segnale messaggio.
# - collegato / scollegato: l'altro telefono c'è o è andato via.
# - su internet (scripts/rete/rete_epic.gd, nodo figlio `epic`): stessi segnali e stessi manda()/chiudi().
# Usato da scripts/menu/uno_contro_uno.gd (accordo e avvio) e scripts/partita/gioco.gd (cornici del lockstep).
extends Node

const ReteEpic := preload("res://scripts/rete/rete_epic.gd")

signal trovata(ip: String, nome: String)
signal collegato
signal scollegato
signal messaggio(msg: Dictionary)

const PORTA := 47271
const PORTA_RICERCA := 47272
const VERSIONE := 1             # cambia se cambiano i messaggi: telefoni con versioni diverse non giocano insieme
const ANNUNCIO_MS := 1000
const NOME_NODO := "ReteLan"
const DATI_PROFONDITA := 10      # limiti dei dati che arrivano da un altro telefono (dati_sani)
const DATI_VOCI := 600
const DATI_TESTO := 200

var peer: ENetMultiplayerPeer = null
var ospita := false
var connesso := false
var nome := ""
var epic: Node = null
var _udp: PacketPeerUDP = null
var _annuncio_ms := 0


## il nodo della rete (creato la prima volta)
static func di(albero: SceneTree) -> Node:
	var n := albero.root.get_node_or_null(NOME_NODO)
	if n == null:
		n = (load("res://scripts/rete/rete_lan.gd") as GDScript).new()
		n.name = NOME_NODO
		albero.root.add_child(n)
	return n


func _ready() -> void:
	epic = ReteEpic.new()
	epic.name = "epic"
	add_child(epic)
	epic.collegato.connect(func() -> void:
		connesso = true
		ospita = epic.ospita
		collegato.emit())
	epic.scollegato.connect(func() -> void:
		connesso = false
		scollegato.emit())
	epic.messaggio.connect(_arrivato)


## numeri finiti, testi corti e liste non enormi: niente dati strani da un altro telefono
static func dati_sani(v: Variant, livello: int = 0) -> bool:
	if livello > DATI_PROFONDITA:
		return false
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_COLOR:
			return true
		TYPE_FLOAT:
			return is_finite(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return str(v).length() <= DATI_TESTO
		TYPE_ARRAY:
			return (v as Array).size() <= DATI_VOCI and (v as Array).all(func(x: Variant) -> bool: return dati_sani(x, livello + 1))
		TYPE_DICTIONARY:
			return (v as Dictionary).size() <= DATI_VOCI and (v as Dictionary).keys().all(func(k: Variant) -> bool:
				return dati_sani(k, livello + 1) and dati_sani(v[k], livello + 1))
	return false


func _arrivato(msg: Dictionary) -> void:
	if dati_sani(msg):
		messaggio.emit(msg)


## indirizzi IPv4 di questo telefono nella rete di casa (192.168.x.x, 10.x.x.x, 172.16-31.x.x)
static func miei_ip() -> Array:
	var out: Array = []
	for a: String in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or _privato_172(a):
			out.append(a)
	return out


static func _privato_172(a: String) -> bool:
	if not a.begins_with("172."):
		return false
	var b := int(a.get_slice(".", 1))
	return b >= 16 and b <= 31


static func ip_valido(a: String) -> bool:
	var p := a.strip_edges().split(".")
	if p.size() != 4:
		return false
	for x: String in p:
		if not x.is_valid_int() or int(x) < 0 or int(x) > 255:
			return false
	return true


## ospita una partita; "" se va, altrimenti il motivo
func crea(nome_squadra: String) -> String:
	chiudi()
	nome = nome_squadra
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(PORTA, 1)
	if err != OK:
		peer = null
		return Lingua.t("Non riesco ad aprire la partita (errore %d)") % err
	_collega_segnali()
	ospita = true
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	_udp.set_dest_address("255.255.255.255", PORTA_RICERCA)
	return ""


## ascolta gli annunci delle partite vicine
func cerca() -> void:
	if _udp != null and not ospita:
		return
	_udp = PacketPeerUDP.new()
	var err := _udp.bind(PORTA_RICERCA)
	if err != OK:
		push_warning("rete: ricerca non disponibile (errore %d)" % err)


## si collega alla partita di ip; "" se il tentativo parte, altrimenti il motivo
func entra(ip: String) -> String:
	if not ip_valido(ip):
		return "Indirizzo non valido"
	if peer != null:
		peer.close()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), PORTA)
	if err != OK:
		peer = null
		return Lingua.t("Collegamento non riuscito (errore %d)") % err
	_collega_segnali()
	ospita = false
	return ""


func _collega_segnali() -> void:
	peer.peer_connected.connect(func(_id: int) -> void:
		connesso = true
		collegato.emit())
	peer.peer_disconnected.connect(func(_id: int) -> void:
		var era := connesso
		connesso = false
		if era:
			scollegato.emit())


func manda(msg: Dictionary) -> void:
	if epic != null and epic.attiva:
		epic.manda(msg)
		return
	if peer == null or not connesso:
		return
	peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	peer.set_target_peer(MultiplayerPeer.TARGET_PEER_BROADCAST)
	peer.put_packet(var_to_bytes(msg))


## turni di ritardo dei comandi: fisso in Wi-Fi, misurato su internet
func ritardo() -> int:
	return await epic.ritardo() if epic.attiva else ReteEpic.RITARDO_MIN


func chiudi() -> void:
	if epic != null:
		epic.chiudi()
	if peer != null:
		peer.close()
	peer = null
	connesso = false
	ospita = false
	if _udp != null:
		_udp.close()
	_udp = null


func _process(_delta: float) -> void:
	if peer != null:
		peer.poll()
		while peer != null and peer.get_available_packet_count() > 0:
			var b := peer.get_packet()
			var msg: Variant = bytes_to_var(b) # senza oggetti: dati dell'altro telefono, mai codice
			if msg is Dictionary:
				_arrivato(msg)
	if _udp == null:
		return
	if ospita:
		var ora := Time.get_ticks_msec()
		if ora >= _annuncio_ms and not connesso:
			_annuncio_ms = ora + ANNUNCIO_MS
			_udp.put_packet(("TAG|%d|%s" % [VERSIONE, nome.left(24)]).to_utf8_buffer())
	else:
		while _udp.get_available_packet_count() > 0:
			var testo := _udp.get_packet().get_string_from_utf8()
			var ip := _udp.get_packet_ip()
			var pezzi := testo.split("|")
			if pezzi.size() >= 3 and pezzi[0] == "TAG" and int(pezzi[1]) == VERSIONE and ip_valido(ip):
				trovata.emit(ip, pezzi[2])
