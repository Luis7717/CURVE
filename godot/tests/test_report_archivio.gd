# Report salvati (Luis 2026-12-14): elenco, cancellazione, zip (scripts/partita/report_archivio.gd) ed esportazione
# via Wi-Fi (scripts/rete/server_report.gd), con un client HTTP vero su 127.0.0.1.
extends "test_base.gd"

const DIR := "user://prove_archivio"


func _prepara() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	_scrivi("report_20261213_224540.txt", "CURVE 0.1.26 · x\n\nIL PROBLEMA (scritto da chi gioca):\nIl replay non va.\nRiga due.\n\n"
		+ JSON.stringify({"titolo": "Amichevole", "risultato": "0-1"}) + "\nvideo: x\n")
	_scrivi("report_20261213_224540.avi", "RIFF finto")
	_scrivi("report_20261213_224540.partita", "dati")
	_scrivi("report_20261214_101010.txt", "CURVE 0.1.25 · x\n{\"titolo\": \"Terza Divisione\", \"risultato\": \"2-2\"}\n\nMotivo:\nVecchio formato\n")
	_scrivi("altro.txt", "non è un report")


func _scrivi(nome: String, testo: String) -> void:
	var f := FileAccess.open(DIR.path_join(nome), FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func test_elenco_e_cancella() -> bool:
	_prepara()
	var e := ReportArchivio.elenco(DIR)
	eq(e.size(), 2, "due report, altro.txt fuori")
	eq(e[0].nome, "report_20261214_101010", "il più nuovo per primo")
	eq(e[0].problema, "Vecchio formato", "formato 0.1.25")
	eq(e[0].titolo, "Terza Divisione", "titolo")
	eq([e[0].versione, e[1].versione], ["0.1.25", "0.1.26"], "versione dalla prima riga")
	eq(e[1].quando, "13/12 22:45", "data")
	eq(e[1].problema, "Il replay non va. Riga due.", "problema su più righe")
	eq(e[1].risultato, "0-1", "risultato")
	eq(e[1].file, ["report_20261213_224540.avi", "report_20261213_224540.partita", "report_20261213_224540.txt"], "file del report")
	eq(ReportArchivio.elimina(DIR, "report_20261213_224540"), 3, "cancellati i suoi 3 file")
	eq(ReportArchivio.elenco(DIR).size(), 1, "ne resta uno")
	check(FileAccess.file_exists(DIR.path_join("altro.txt")), "gli altri file restano")
	eq(ReportArchivio.elimina_tutti(DIR), 1, "tutti")
	eq(ReportArchivio.elenco(DIR).size(), 0, "nessuno")
	return done()


func test_zip() -> bool:
	_prepara()
	var z := "user://prove_archivio_tutti.zip"
	check(ReportArchivio.zip(DIR, z), "zip fatto")
	var r := ZIPReader.new()
	eq(r.open(z), OK, "zip leggibile")
	var dentro := Array(r.get_files()).filter(func(x: String) -> bool: return not x.ends_with("/"))
	eq(dentro.size(), 4, "4 file dei report")
	check(dentro.has("report_20261213_224540/report_20261213_224540.avi"), "in una cartella per report")
	eq(r.read_file("report_20261213_224540/report_20261213_224540.avi").get_string_from_utf8(), "RIFF finto", "contenuto uguale")
	r.close()
	DirAccess.remove_absolute(z)
	return done()


func test_server_esporta() -> bool:
	_prepara()
	var s := ServerReport.new()
	s.cartella = DIR
	check(s.avvia(), "server acceso")
	var pagina := _chiedi(s, "/")
	check(int(pagina.codice) == 200 and String(pagina.testo).contains("Il replay non va.") and String(pagina.testo).contains("/tutti.zip"),
		"pagina coi report")
	var el: Variant = JSON.parse_string(String(_chiedi(s, "/elenco.json").testo))
	check(el is Array and (el as Array).size() == 2, "elenco json")
	var f := _chiedi(s, "/f/report_20261213_224540.avi")
	eq(f.codice, 200, "file")
	eq(f.testo, "RIFF finto", "file intero")
	eq(_chiedi(s, "/f/..%2Fprove_archivio%2Faltro.txt").codice, 404, "niente percorsi")
	eq(_chiedi(s, "/f/altro.txt").codice, 404, "solo i report")
	var zip := _chiedi(s, "/tutti.zip")
	eq(zip.codice, 200, "zip")
	check(PackedByteArray(zip.byte).slice(0, 2).get_string_from_ascii() == "PK", "zip vero")
	s.ferma()
	check(not s.acceso(), "spento")
	s.free()
	return done()


# richiesta GET col client HTTP di Godot, facendo girare il server a mano (niente albero nei test)
func _chiedi(s: ServerReport, percorso: String) -> Dictionary:
	var c := HTTPClient.new()
	c.connect_to_host("127.0.0.1", ServerReport.PORTA)
	var corpo := PackedByteArray()
	var codice := 0
	var chiesto := false
	for i in 4000:
		s.servi()
		c.poll()
		var st := c.get_status()
		if st == HTTPClient.STATUS_CONNECTED and not chiesto:
			c.request(HTTPClient.METHOD_GET, percorso, [])
			chiesto = true
		elif st == HTTPClient.STATUS_BODY:
			codice = c.get_response_code()
			corpo.append_array(c.read_response_body_chunk())
		elif chiesto and (st == HTTPClient.STATUS_CONNECTED or st == HTTPClient.STATUS_DISCONNECTED) and c.has_response():
			codice = c.get_response_code()
			break
		elif st == HTTPClient.STATUS_CONNECTION_ERROR or st == HTTPClient.STATUS_CANT_CONNECT:
			break
		OS.delay_msec(1)
	c.close()
	return {"codice": codice, "testo": corpo.get_string_from_utf8(), "byte": corpo}
