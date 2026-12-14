# Invio automatico dei report al PC (Luis 2026-12-14: "puoi fare in modo che te li manda in automatico a te?").
# Sul PC gira il ricevitore tools/ricevi_report.mjs (porta HTTP PORTA_HTTP, ricerca UDP PORTA_CERCA). Il gioco lo cerca
# sulla stessa Wi-Fi: prima l'ultimo PC trovato (user://report_pc.txt), poi un messaggio a tutti ("CURVE-REPORT?"),
# poi, se nessuno risponde (iPhone senza permesso per i messaggi a tutti), prova gli indirizzi della rete uno a uno
# (GET /ciao). Trovato il PC, manda con PUT /report/<file> i file dei report non ancora mandati; quelli arrivati sono
# segnati in INVIATI (nome → byte), così non partono due volte. Parte all'avvio (app.gd), dopo ogni report salvato
# (gioco.gd) e aprendo Report salvati; poi ogni RIPROVA_S finché resta qualcosa da mandare (senza il giro degli
# indirizzi). Nodo sulla radice (di()), gira anche a gioco in pausa, non ferma il gioco (HTTPRequest coi thread).
# Spento senza schermo (test e prove headless), tranne con `forza`.
class_name InvioReport
extends Node

const ReteLan := preload("res://scripts/rete/rete_lan.gd")
const NOME_NODO := "InvioReport"
const PORTA_HTTP := 47290
const PORTA_CERCA := 47291
const DOMANDA := "CURVE-REPORT?"
const RISPOSTA := "CURVE-REPORT!"
const CIAO := "CURVE-REPORT"
const INVIATI := "user://report_inviati.json"
const PC_FILE := "user://report_pc.txt"
const ATTESA_UDP_S := 1.5      # risposta al messaggio a tutti
const ATTESA_TCP_S := 0.7      # collegamento a un indirizzo nel giro della rete
const GRUPPO := 32             # indirizzi provati insieme nel giro della rete
const ATTESA_HTTP_S := 2.0     # risposta a /ciao
const ATTESA_FILE_S := 90.0    # un file intero
const RIPROVA_S := 180.0

signal inviato(nome_file: String)
signal finito(mandati: int, pc: String)

var cartella := "user://report"
var inviati_file := INVIATI
var pc_file := PC_FILE
var forza := false             # anche senza schermo (prove)
var indirizzi_prova: Array = []  # prove: indirizzi da usare al posto della rete del telefono
var senza_udp := false         # prove: salta il messaggio a tutti (solo il giro degli indirizzi)
var pc := ""                   # "ip:porta" del PC trovato
var occupato := false
var ultimo_esito := ""         # "", "mandati", "nessun_pc", "errore"
var _ancora := false
var _conto := 0.0


static func di(albero: SceneTree) -> InvioReport:
	var n := albero.root.get_node_or_null(NOME_NODO) as InvioReport
	if n == null:
		n = InvioReport.new()
		n.name = NOME_NODO
		albero.root.add_child(n)
	return n


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(d: float) -> void:
	_conto += d
	if _conto >= RIPROVA_S:
		_conto = 0.0
		if not occupato and attivo() and not da_inviare().is_empty():
			invia(false)


func attivo() -> bool:
	return forza or DisplayServer.get_name() != "headless"


## file dei report non ancora arrivati al PC: [nome file]
func da_inviare() -> Array:
	var segnati := _segnati()
	var out: Array = []
	for r: Dictionary in ReportArchivio.elenco(cartella):
		for f: String in r.file:
			if int(segnati.get(f, -1)) != _byte(cartella.path_join(f)):
				out.append(f)
	return out


## tutti i file di questo report sono arrivati al PC
func report_inviato(r: Dictionary) -> bool:
	var segnati := _segnati()
	for f: String in r.file:
		if int(segnati.get(f, -1)) != _byte(cartella.path_join(f)):
			return false
	return not (r.file as Array).is_empty()


## cerca il PC e manda quello che manca (giro = prova anche gli indirizzi uno a uno)
func invia(giro := true) -> void:
	if not attivo():
		return
	if occupato:
		_ancora = true
		return
	occupato = true
	_conto = 0.0
	var mandati := 0
	if not da_inviare().is_empty():
		var trovato := await _cerca_pc(giro)
		if trovato == "":
			ultimo_esito = "nessun_pc"
		else:
			pc = trovato
			ultimo_esito = "mandati"
			for f: String in da_inviare():
				if await _manda(f):
					mandati += 1
				else:
					ultimo_esito = "errore"
					break
	occupato = false
	finito.emit.call_deferred(mandati, pc)   # anche senza attese: chi fa await invia() lo riceve
	if _ancora:
		_ancora = false
		invia(giro)


# ---------------------------------------------------------------- ricerca del PC

func _cerca_pc(giro: bool) -> String:
	var noto := pc
	if noto == "" and FileAccess.file_exists(pc_file):
		noto = FileAccess.get_file_as_string(pc_file).strip_edges()
	if noto != "" and await _e_il_pc(noto):
		return noto
	var da_udp := "" if senza_udp else await _chiedi_a_tutti()
	if da_udp != "" and await _e_il_pc(da_udp):
		_ricorda(da_udp)
		return da_udp
	if not giro:
		return ""
	var da_giro := await _giro_rete()
	if da_giro != "":
		_ricorda(da_giro)
	return da_giro


func _ricorda(indirizzo: String) -> void:
	var f := FileAccess.open(pc_file, FileAccess.WRITE)
	if f != null:
		f.store_string(indirizzo)
		f.close()


func _chiedi_a_tutti() -> String:
	var u := PacketPeerUDP.new()
	u.set_broadcast_enabled(true)
	if u.bind(0) != OK:
		return ""
	var bersagli: Array = ["255.255.255.255"]
	for ip: String in _mie_reti():
		bersagli.append(ip.substr(0, ip.rfind(".")) + ".255")
	for b: String in bersagli:
		u.set_dest_address(b, PORTA_CERCA)
		u.put_packet(DOMANDA.to_utf8_buffer())
	var fine := Time.get_ticks_msec() + int(ATTESA_UDP_S * 1000.0)
	var out := ""
	while Time.get_ticks_msec() < fine and out == "":
		while u.get_available_packet_count() > 0:
			var testo := u.get_packet().get_string_from_utf8().strip_edges()
			if testo.begins_with(RISPOSTA):
				out = "%s:%s" % [u.get_packet_ip(), testo.get_slice(" ", 1)]
		await get_tree().process_frame
	u.close()
	return out


## prova gli indirizzi delle reti del telefono a gruppi: il primo che apre la porta e risponde a /ciao
func _giro_rete() -> String:
	var candidati: Array = indirizzi_prova.duplicate()
	if candidati.is_empty():
		for ip: String in _mie_reti():
			var base := ip.substr(0, ip.rfind(".") + 1)
			for i in range(1, 255):
				var a := base + str(i)
				if a != ip:
					candidati.append(a)
	var k := 0
	while k < candidati.size():
		var gruppo: Array = []
		for a: String in candidati.slice(k, k + GRUPPO):
			var s := StreamPeerTCP.new()
			if s.connect_to_host(a, PORTA_HTTP) == OK:
				gruppo.append([a, s])
		k += GRUPPO
		var fine := Time.get_ticks_msec() + int(ATTESA_TCP_S * 1000.0)
		var aperti: Array = []
		while Time.get_ticks_msec() < fine and aperti.is_empty():
			for g: Array in gruppo:
				var s: StreamPeerTCP = g[1]
				s.poll()
				if s.get_status() == StreamPeerTCP.STATUS_CONNECTED and not aperti.has(g[0]):
					aperti.append(g[0])
			await get_tree().process_frame
		for g: Array in gruppo:
			(g[1] as StreamPeerTCP).disconnect_from_host()
		for a: String in aperti:
			var indirizzo := "%s:%d" % [a, PORTA_HTTP]
			if await _e_il_pc(indirizzo):
				return indirizzo
	return ""


func _mie_reti() -> Array:
	if not indirizzi_prova.is_empty():
		return []
	return ReteLan.miei_ip()


# ---------------------------------------------------------------- HTTP

func _e_il_pc(indirizzo: String) -> bool:
	var r: Array = await _richiesta("http://%s/ciao" % indirizzo, HTTPClient.METHOD_GET, PackedByteArray(), ATTESA_HTTP_S)
	return int(r[0]) == 200 and (r[1] as PackedByteArray).get_string_from_utf8().strip_edges() == CIAO


func _manda(nome_file: String) -> bool:
	var percorso := cartella.path_join(nome_file)
	var dati := FileAccess.get_file_as_bytes(percorso)
	if dati.is_empty() and _byte(percorso) != 0:
		return false
	var r: Array = await _richiesta("http://%s/report/%s" % [pc, nome_file.uri_encode()], HTTPClient.METHOD_PUT, dati, ATTESA_FILE_S)
	if int(r[0]) != 200:
		return false
	var segnati := _segnati()
	segnati[nome_file] = dati.size()
	var f := FileAccess.open(inviati_file, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(segnati))
		f.close()
	inviato.emit(nome_file)
	return true


## [codice, corpo] (codice 0 = niente risposta)
func _richiesta(url: String, metodo: int, corpo: PackedByteArray, attesa: float) -> Array:
	var h := HTTPRequest.new()
	h.use_threads = true
	h.timeout = attesa
	add_child(h)
	var esito: Array = [0, PackedByteArray()]
	var err := h.request_raw(url, ["Content-Type: application/octet-stream"], metodo, corpo)
	if err == OK:
		var r: Array = await h.request_completed
		if int(r[0]) == HTTPRequest.RESULT_SUCCESS:
			esito = [int(r[1]), r[3]]
	h.queue_free()
	return esito


func _segnati() -> Dictionary:
	if not FileAccess.file_exists(inviati_file):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(inviati_file))
	return d if d is Dictionary else {}


static func _byte(percorso: String) -> int:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return -2
	var n := f.get_length()
	f.close()
	return n
