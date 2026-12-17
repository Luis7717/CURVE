# Diario dell'app e log da scaricare (Luis 2026-12-17: "un pulsante per scaricare il log, così da capire cosa succede
# dentro le app, se si bloccano, se crashano e perché"): scripts/diario_app.gd e scripts/menu/scarica_log.gd.
extends "test_base.gd"

const DIR := "user://prova_diario"


func _pulisci() -> void:
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


func _diario() -> DiarioApp:
	var d := DiarioApp.new()
	d.cartella = DIR
	check(d.avvia(), "il diario parte")
	return d


func _ultimo(d: DiarioApp) -> String:
	return FileAccess.get_file_as_string(DIR.path_join(d.sessioni()[0]))


func test_scrive_subito_telefono_schermate_ed_errori() -> bool:
	_pulisci()
	var d := _diario()
	d.schermata("rosa")
	for i in 8:
		d.errore("res://finto.gd:12 prova", "errore finto", 2)
	var t := _ultimo(d) # letto mentre è ancora aperto: è quello che resta se il gioco si chiude di colpo
	check(t.contains("AVVIO") and t.contains("Godot 4"), "versione e telefono")
	check(t.contains("SCHERMATA  rosa") and t.contains("MISURE") and t.contains("nodi"), "schermata e memoria")
	eq(t.count("errore finto"), DiarioApp.ERRORE_MAX, "lo stesso errore non riempie il file")
	check(d.testo().contains("in corso"), "la sessione aperta è in corso")
	d.ferma()
	eq(DiarioApp.come_finita(_ultimo(d)), "chiusa normalmente", "chiusa bene")
	d.free()
	_pulisci()
	return done()


func test_gli_errori_veri_finiscono_nel_diario() -> bool:
	_pulisci()
	var d := _diario()
	push_warning("avviso di prova del diario")
	check(_ultimo(d).contains("avviso di prova del diario"), "preso dal motore")
	d.ferma()
	d.free()
	_pulisci()
	return done()


func test_il_blocco_si_scrive_mentre_succede() -> bool:
	_pulisci()
	var d := _diario()
	d.attivita = "partita"
	OS.delay_msec(int(DiarioApp.BLOCCO_S * 1000.0) + 700) # il gioco resta fermo: nessun fotogramma
	var t := _ultimo(d)
	check(t.contains("BLOCCATO") and t.contains("(partita)"), "scritto dal thread mentre è fermo")
	check(DiarioApp.come_finita(t).begins_with("SI È BLOCCATA"), "se si chiude lì si capisce")
	d._process(0.0)
	check(_ultimo(d).contains("RIPARTITO"), "e quando riparte lo dice")
	d.ferma()
	d.free()
	_pulisci()
	return done()


func test_in_sottofondo_non_e_un_blocco() -> bool:
	_pulisci()
	var d := _diario()
	d.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	OS.delay_msec(int(DiarioApp.BLOCCO_S * 1000.0) + 500)
	var t := _ultimo(d)
	check(not t.contains("BLOCCATO"), "niente blocco")
	check(DiarioApp.come_finita(t).contains("sottofondo"), "chiusa in sottofondo = normale")
	d.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(DiarioApp.come_finita(_ultimo(d)).begins_with("SI È CHIUSA DI COLPO"), "tornata e poi sparita = di colpo")
	d.ferma()
	d.free()
	_pulisci()
	return done()


func test_restano_solo_le_ultime_sessioni() -> bool:
	_pulisci()
	for i in DiarioApp.SESSIONI + 3:
		var d := _diario()
		d.ferma()
		eq(d.sessioni().size(), mini(i + 1, DiarioApp.SESSIONI), "sessioni tenute")
		d.free()
	_pulisci()
	return done()


func test_memoria_del_processo_e_file_salvato() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	check(ScaricaLog.salva(DIR.path_join("stato"), "Name:\tcurve\nVmRSS:\t  512000 kB\nThreads:\t42\nVmSwap:\t  10240 kB\n"), "file salvato")
	eq(DiarioApp.memoria_processo(DIR.path_join("stato")), "processo 500 MB  thread 42  swap 10 MB", "letta da /proc")
	check(not ScaricaLog.salva("user://cartella_che_non_c_e/x.txt", "a"), "se non si salva lo dice")
	_pulisci()
	return done()
