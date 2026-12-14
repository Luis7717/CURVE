# Esportazione dei report via Wi-Fi (Luis 2026-12-14, "dammi un tasto nel gioco per esportare tutti i report"; su
# iPhone con TrollStore la cartella dell'app non compare nell'app File, e Godot su iOS non ha la finestra "salva in").
# Un piccolo server HTTP sul telefono, acceso solo mentre la schermata Report salvati lo tiene acceso: dal PC sulla
# stessa Wi-Fi si apre http://<ip del telefono>:PORTA e si scarica.
#   /             pagina coi report (link ai file e a tutti.zip)
#   /elenco.json  [{nome, file, byte, quando, problema, titolo, risultato}] (ReportArchivio.elenco)
#   /f/<file>     un file della cartella dei report
#   /tutti.zip    tutti i report in uno zip (fatto alla richiesta, senza ricomprimere)
# Solo lettura: niente si cancella da qui. I file grandi si mandano a pezzi (PEZZO per fotogramma), senza fermare il gioco.
class_name ServerReport
extends Node

const ReteLan := preload("res://scripts/rete/rete_lan.gd")
const PORTA := 47280
const PEZZO := 256 * 1024        # byte mandati per connessione a ogni fotogramma
const ATTESA_MAX_MS := 10000     # connessione che non manda la richiesta: chiusa
const ZIP := "user://report_tutti.zip"

signal scaricato(cosa: String)   # una risposta mandata per intero (percorso chiesto)

var cartella := "user://report"
var _srv: TCPServer = null
var _conn: Array = []            # [{peer, dentro, fuori, pos, file: FileAccess, t, cosa, pronta}]


## accende il server: false se la porta non si apre
func avvia() -> bool:
	ferma()
	_srv = TCPServer.new()
	if _srv.listen(PORTA, "*") != OK:
		_srv = null
		return false
	return true


func ferma() -> void:
	for c: Dictionary in _conn:
		_chiudi(c)
	_conn.clear()
	if _srv != null:
		_srv.stop()
		_srv = null
	if FileAccess.file_exists(ZIP):
		DirAccess.remove_absolute(ZIP)


func acceso() -> bool:
	return _srv != null and _srv.is_listening()


## indirizzi da scrivere a schermo (uno per rete di casa del telefono)
static func indirizzi() -> Array:
	var out: Array = []
	for ip: String in ReteLan.miei_ip():
		out.append("http://%s:%d" % [ip, PORTA])
	return out


func _process(_d: float) -> void:
	servi()


func _exit_tree() -> void:
	ferma()


## un giro: nuove connessioni, richieste lette, pezzi mandati (anche dai test, senza albero)
func servi() -> void:
	if _srv == null:
		return
	while _srv.is_connection_available():
		_conn.append({"peer": _srv.take_connection(), "dentro": PackedByteArray(), "fuori": PackedByteArray(),
			"pos": 0, "file": null, "t": Time.get_ticks_msec(), "cosa": "", "pronta": false})
	for c: Dictionary in _conn.duplicate():
		var peer: StreamPeerTCP = c.peer
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			_chiudi(c)
			_conn.erase(c)
			continue
		if st != StreamPeerTCP.STATUS_CONNECTED:
			continue
		if not c.pronta:
			_leggi(c)
			if not c.pronta and Time.get_ticks_msec() - int(c.t) > ATTESA_MAX_MS:
				_chiudi(c)
				_conn.erase(c)
			continue
		if _manda(c):
			scaricato.emit(c.cosa)
			_chiudi(c)
			_conn.erase(c)


func _leggi(c: Dictionary) -> void:
	var peer: StreamPeerTCP = c.peer
	var n := peer.get_available_bytes()
	if n > 0:
		var r: Array = peer.get_data(n)
		if r[0] == OK:
			c.dentro.append_array(r[1])
	var testo: String = c.dentro.get_string_from_utf8()
	if not testo.contains("\r\n\r\n") and not testo.contains("\n\n"):
		return
	var prima := testo.get_slice("\n", 0).strip_edges().split(" ")
	var percorso := prima[1].uri_decode() if prima.size() >= 2 else "/"
	c.cosa = percorso
	_rispondi(c, percorso)
	c.pronta = true


func _rispondi(c: Dictionary, percorso: String) -> void:
	if percorso == "/" or percorso == "/index.html":
		_testo(c, 200, "text/html; charset=utf-8", _pagina())
	elif percorso == "/elenco.json":
		_testo(c, 200, "application/json; charset=utf-8", JSON.stringify(ReportArchivio.elenco(cartella)))
	elif percorso == "/tutti.zip":
		if ReportArchivio.zip(cartella, ZIP):
			_file(c, ZIP, "application/zip", "report_curve.zip")
		else:
			_testo(c, 500, "text/plain; charset=utf-8", "zip non riuscito")
	elif percorso.begins_with("/f/"):
		var nome := percorso.trim_prefix("/f/")
		# solo un file della cartella dei report: niente percorsi (../) né altri file del telefono
		if nome.contains("/") or nome.contains("\\") or nome.contains("..") or not nome.begins_with("report_") \
				or not FileAccess.file_exists(cartella.path_join(nome)):
			_testo(c, 404, "text/plain; charset=utf-8", "non trovato")
		else:
			_file(c, cartella.path_join(nome), _tipo(nome), nome)
	else:
		_testo(c, 404, "text/plain; charset=utf-8", "non trovato")


func _testo(c: Dictionary, codice: int, tipo: String, corpo: String) -> void:
	var b := corpo.to_utf8_buffer()
	c.fuori = _testa(codice, tipo, b.size(), "") + b


func _file(c: Dictionary, percorso: String, tipo: String, nome: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		_testo(c, 404, "text/plain; charset=utf-8", "non trovato")
		return
	c.file = f
	c.fuori = _testa(200, tipo, f.get_length(), nome)


static func _testa(codice: int, tipo: String, lunghezza: int, scarica_come: String) -> PackedByteArray:
	var stato: String = {200: "OK", 404: "Not Found", 500: "Internal Server Error"}.get(codice, "OK")
	var h := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\n" % [codice, stato, tipo, lunghezza]
	if scarica_come != "":
		h += "Content-Disposition: attachment; filename=\"%s\"\r\n" % scarica_come
	return (h + "\r\n").to_utf8_buffer()


## manda un pezzo: true quando ha finito
func _manda(c: Dictionary) -> bool:
	var peer: StreamPeerTCP = c.peer
	var budget := PEZZO
	while budget > 0:
		if int(c.pos) >= c.fuori.size():
			var f: FileAccess = c.file
			if f == null or f.get_position() >= f.get_length():
				return true
			c.fuori = f.get_buffer(mini(PEZZO, f.get_length() - f.get_position()))
			c.pos = 0
		var resto: PackedByteArray = c.fuori.slice(int(c.pos), int(c.pos) + budget)
		var r: Array = peer.put_partial_data(resto)
		if r[0] != OK:
			return true
		var n: int = r[1]
		c.pos = int(c.pos) + n
		budget -= n
		if n < resto.size():
			return false # il socket non ne prende altri ora: al prossimo fotogramma
	return false


func _chiudi(c: Dictionary) -> void:
	var f: FileAccess = c.file
	if f != null:
		f.close()
		c.file = null
	var peer: StreamPeerTCP = c.peer
	peer.disconnect_from_host()


static func _tipo(nome: String) -> String:
	match nome.get_extension():
		"txt":
			return "text/plain; charset=utf-8"
		"png":
			return "image/png"
		"avi":
			return "video/x-msvideo"
	return "application/octet-stream"


func _pagina() -> String:
	var righe := PackedStringArray()
	righe.append("<!DOCTYPE html><html><head><meta charset='utf-8'><title>CURVE · report</title>")
	righe.append("<style>body{font-family:sans-serif;background:#0d1626;color:#eee;margin:24px}a{color:#ffd93d}"
		+ "li{margin:10px 0}small{color:#9ab}</style></head><body>")
	var tutti := ReportArchivio.elenco(cartella)
	righe.append("<h1>CURVE · report salvati (%d)</h1>" % tutti.size())
	if not tutti.is_empty():
		righe.append("<p><a href='/tutti.zip'><b>Scarica tutti (zip)</b></a></p>")
	righe.append("<ul>")
	for r: Dictionary in tutti:
		var link := PackedStringArray()
		for f: String in r.file:
			link.append("<a href='/f/%s'>%s</a>" % [f.uri_encode(), f.get_extension()])
		righe.append("<li><b>%s</b> · v%s · %s %s<br>%s<br><small>%s · %.1f MB</small></li>" % [r.quando, _html(r.versione),
			_html(r.titolo), _html(r.risultato), _html(r.problema), " · ".join(link), float(r.byte) / 1048576.0])
	righe.append("</ul></body></html>")
	return "\n".join(righe)


static func _html(s: Variant) -> String:
	return str(s).xml_escape()
