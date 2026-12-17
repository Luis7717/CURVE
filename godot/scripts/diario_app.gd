# Diario dell'app (Luis 2026-12-17: "mettimi nelle impostazioni in fondo un pulsante per scaricare il log, così da
# capire cosa succede dentro le app, se si bloccano, se crashano e perché").
#
# Un file di testo per ogni avvio in user://diario (gli ultimi SESSIONI), scritto subito su disco riga per riga: se il
# gioco si chiude di colpo le ultime righe ci sono lo stesso. Dentro:
#   - versione, telefono, sistema, scheda grafica, memoria del telefono;
#   - ogni cambio di schermata, inizio e fine partita, app in sottofondo e ritorno, avviso di poca memoria;
#   - ogni OGNI_S secondi: FPS, fotogramma più lento, scatti, memoria del gioco, della grafica e del processo, nodi;
#   - gli errori del motore e degli script (Logger), ognuno al massimo ERRORE_MAX volte;
#   - i blocchi: un thread a parte guarda se il gioco è fermo da BLOCCO_S secondi e lo scrive mentre succede.
# Come è finita una sessione si capisce dall'ultima riga di stato (come_finita): FINE = chiusa bene, SOTTOFONDO = chiusa
# mentre non si usava (normale), altrimenti si è chiusa di colpo mentre si giocava.
# Su Android 11+ testo() chiede anche al sistema perché le ultime volte il gioco si è chiuso (ApplicationExitInfo:
# crash, poca memoria, non risponde...). Il pulsante: scripts/menu/scarica_log.gd.
class_name DiarioApp
extends Node

const CARTELLA := "user://diario"
const NOME_NODO := "DiarioApp"
const SESSIONI := 6
const OGNI_S := 5.0
const SCATTO_MS := 50.0          # un fotogramma più lungo di così è uno scatto
const BLOCCO_S := 3.0
const ERRORE_MAX := 5
const BYTE_MAX := 2 * 1024 * 1024 # oltre, niente più misure (restano eventi ed errori)
const MOTIVI := {1: "chiusa da sola", 2: "fermata da un segnale del sistema", 3: "POCA MEMORIA", 4: "CRASH (Java)",
	5: "CRASH (motore)", 6: "NON RISPONDEVA (ANR)", 7: "avvio non riuscito", 8: "permessi cambiati",
	9: "USAVA TROPPE RISORSE", 10: "chiusa dall'utente", 11: "utente del telefono fermato", 12: "dipendenza chiusa",
	13: "altro", 14: "congelata dal sistema"}

var cartella := CARTELLA
var attivita := "avvio"
var _file: FileAccess = null
var _blocca := Mutex.new()       # file, errori e battito: li toccano più thread
var _scrivo := false             # un errore nato mentre si scrive non si riscrive
var _errori := {}
var _ascolto: Ascolto = null
var _guardia: Thread = null
var _battito := 0                # ms dell'ultimo fotogramma
var _sfondo := false
var _fermo := false              # la guardia ha scritto un blocco non ancora finito
var _esci := false
var _t := 0.0
var _foto := 0
var _scatti := 0
var _lento := 0.0


# riceve gli errori del motore e degli script, anche da altri thread
class Ascolto extends Logger:
	var diario: WeakRef

	func _log_error(funzione: String, file: String, riga: int, codice: String, perche: String, _e: bool, tipo: int, _b: Array[ScriptBacktrace]) -> void:
		var d: DiarioApp = diario.get_ref()
		if d != null:
			d.errore("%s:%d %s" % [file, riga, funzione], perche if perche != "" else codice, tipo)


## il diario dell'app (nodo sotto App), null se spento
static func di(albero: SceneTree) -> DiarioApp:
	return albero.root.get_node_or_null("App/" + NOME_NODO) as DiarioApp


func _init() -> void:
	name = NOME_NODO
	process_mode = Node.PROCESS_MODE_ALWAYS


## apre il file di questa sessione e comincia a scrivere
func avvia() -> bool:
	DirAccess.make_dir_recursive_absolute(cartella)
	var vecchi := sessioni()
	while vecchi.size() >= SESSIONI:
		DirAccess.remove_absolute(cartella.path_join(vecchi.pop_back()))
	var base := "sessione_" + Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var nome := base + ".txt"
	var n := 1
	while FileAccess.file_exists(cartella.path_join(nome)):
		nome = "%s_%d.txt" % [base, n]
		n += 1
	_file = FileAccess.open(cartella.path_join(nome), FileAccess.WRITE)
	if _file == null:
		return false
	scrivi("AVVIO", _telefono())
	_battito = Time.get_ticks_msec()
	_ascolto = Ascolto.new()
	_ascolto.diario = weakref(self)
	OS.add_logger(_ascolto)
	_guardia = Thread.new()
	_guardia.start(_guarda)
	return true


func ferma() -> void:
	if _file == null:
		return
	OS.remove_logger(_ascolto)
	_ascolto = null
	_blocca.lock()
	_esci = true
	_blocca.unlock()
	_guardia.wait_to_finish()
	_guardia = null
	scrivi("FINE", "chiusa normalmente")
	_file.close()
	_file = null


func _exit_tree() -> void:
	ferma()


## una riga del diario, subito su disco
func scrivi(cosa: String, testo_riga := "") -> void:
	_blocca.lock()
	if _file != null and not _scrivo:
		_scrivo = true
		_file.store_line("%s  %8.1f  %-10s %s" % [Time.get_time_string_from_system(), Time.get_ticks_msec() / 1000.0, cosa, testo_riga.replace("\n", " | ")])
		_file.flush()
		_scrivo = false
	_blocca.unlock()


func schermata(nome: String, altro := "") -> void:
	_blocca.lock()
	attivita = nome
	_blocca.unlock()
	scrivi("SCHERMATA", (nome + "  " + altro).strip_edges())
	scrivi("MISURE", misure())


func errore(dove: String, testo_errore: String, tipo := 0) -> void:
	_blocca.lock()
	var volte := int(_errori.get(dove, 0)) + 1
	if not _scrivo:
		_errori[dove] = volte
	_blocca.unlock()
	if volte <= ERRORE_MAX:
		scrivi("AVVISO" if tipo == Logger.ERROR_TYPE_WARNING else "ERRORE", "%s  (%s)%s" % [testo_errore, dove,
			"  [altre volte uguali non scritte]" if volte == ERRORE_MAX else ""])


func _process(_d: float) -> void:
	if _file == null:
		return
	var ora := Time.get_ticks_msec()
	_blocca.lock()
	var ms := float(ora - _battito)
	_battito = ora
	var ripartito := _fermo
	_fermo = false
	_blocca.unlock()
	if ripartito:
		scrivi("RIPARTITO", "dopo %.1f s" % (ms / 1000.0))
	_foto += 1
	_lento = maxf(_lento, ms)
	if ms > SCATTO_MS:
		_scatti += 1
	_t += ms / 1000.0
	if _t >= OGNI_S:
		if _file.get_length() < BYTE_MAX:
			scrivi("MISURE", "fps %.0f  lento %.0f ms  scatti %d  %s" % [_foto / _t, _lento, _scatti, misure()])
		_t = 0.0
		_foto = 0
		_scatti = 0
		_lento = 0.0


func _notification(cosa: int) -> void:
	if _file == null:
		return
	match cosa:
		NOTIFICATION_APPLICATION_PAUSED:
			_cambia_sfondo(true)
			scrivi("SOTTOFONDO", attivita)
		NOTIFICATION_APPLICATION_RESUMED:
			_cambia_sfondo(false)
			scrivi("RITORNO", attivita)
		NOTIFICATION_OS_MEMORY_WARNING:
			scrivi("MEMORIA!", "il telefono avvisa che la memoria sta finendo  " + misure())


func _cambia_sfondo(si: bool) -> void:
	_blocca.lock()
	_sfondo = si
	_battito = Time.get_ticks_msec() # il tempo passato in sottofondo non è un blocco
	_blocca.unlock()


# thread: scrive il blocco mentre succede (se poi il telefono chiude il gioco, la riga c'è già)
func _guarda() -> void:
	var soglia := BLOCCO_S
	while true:
		OS.delay_msec(200)
		_blocca.lock()
		var fine := _esci
		var s := (Time.get_ticks_msec() - _battito) / 1000.0
		var conta := not _sfondo and s >= BLOCCO_S
		if conta:
			_fermo = true
		var dove := attivita
		_blocca.unlock()
		if fine:
			return
		if not conta:
			soglia = BLOCCO_S
		elif s >= soglia:
			scrivi("BLOCCATO", "il gioco è fermo da %.0f s (%s)" % [s, dove])
			soglia *= 2.0


## memoria e nodi adesso
static func misure() -> String:
	var mb := 1048576.0
	var out := "mem %.0f MB  grafica %.0f MB  nodi %d  oggetti %d" % [OS.get_static_memory_usage() / mb,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / mb,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))]
	if OS.has_feature("android"):
		var p := memoria_processo("/proc/self/status")
		if p != "":
			out += "  " + p
	return out


## memoria vera del processo dal file di stato di Android (Linux); "" se non si legge
static func memoria_processo(percorso: String) -> String:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return ""
	var out := PackedStringArray()
	for i in 80: # i file di /proc dicono di essere lunghi 0: si legge riga per riga
		var r := f.get_line()
		var n := r.get_slice(":", 1).strip_edges().get_slice(" ", 0).to_int()
		if r.begins_with("VmRSS:"):
			out.append("processo %d MB" % (n / 1024))
		elif r.begins_with("VmSwap:"):
			out.append("swap %d MB" % (n / 1024))
		elif r.begins_with("Threads:"):
			out.append("thread %d" % n)
	return "  ".join(out)


static func _telefono() -> String:
	var mem := OS.get_memory_info()
	return "CURVE %s · %s · %s %s · %s · %s · memoria telefono %d MB (libera %d) · schermo %s · Godot %s" % [
		str(ProjectSettings.get_setting("application/config/version", "?")), OS.get_model_name(), OS.get_name(), OS.get_version(),
		OS.get_processor_name(), RenderingServer.get_video_adapter_name(), int(mem.get("physical", 0)) / 1048576,
		int(mem.get("available", 0)) / 1048576, str(DisplayServer.screen_get_size()), str(Engine.get_version_info().string)]


## file delle sessioni, dalla più nuova
func sessioni() -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at(cartella):
		if f.begins_with("sessione_") and f.ends_with(".txt"):
			out.append(f)
	out.sort()
	out.reverse()
	return out


## dal testo di una sessione: com'è finita
static func come_finita(testo_sessione: String) -> String:
	var stato := ""
	var ultima := ""
	for r: String in testo_sessione.split("\n", false):
		ultima = r
		for k: String in ["  FINE ", "  SOTTOFONDO ", "  RITORNO ", "  BLOCCATO ", "  RIPARTITO "]:
			if r.substr(0, 34).contains(k):
				stato = k.strip_edges()
	match stato:
		"FINE":
			return "chiusa normalmente"
		"SOTTOFONDO":
			return "chiusa mentre era in sottofondo (normale)"
		"BLOCCATO":
			return "SI È BLOCCATA e poi chiusa. Ultima riga: " + ultima.strip_edges()
	return "SI È CHIUSA DI COLPO mentre si usava. Ultima riga: " + ultima.strip_edges()


## tutto il log da mandare: riassunto, motivi dati da Android, sessioni dalla più nuova
func testo() -> String:
	var out := PackedStringArray(["CURVE %s · log dell'app · %s" % [str(ProjectSettings.get_setting("application/config/version", "?")),
		Time.get_datetime_string_from_system(false, true)], "", "COME SONO FINITE LE ULTIME VOLTE"])
	var corpo := PackedStringArray()
	var tutte := sessioni()
	for i in tutte.size():
		var t := FileAccess.get_file_as_string(cartella.path_join(tutte[i]))
		out.append("%s: %s" % [tutte[i], "in corso" if i == 0 and _file != null else come_finita(t)])
		corpo.append("\n===== %s =====\n%s" % [tutte[i], t])
	out.append("")
	out.append("PERCHÉ SI È CHIUSA SECONDO ANDROID")
	out.append_array(_motivi_android())
	return "\n".join(out) + "\n" + "\n".join(corpo)


# ApplicationExitInfo di Android 11+. Un segno su disco protegge: se la domanda stessa facesse chiudere il gioco, la
# volta dopo non si rifà
func _motivi_android() -> PackedStringArray:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return PackedStringArray(["(non è un telefono Android)"])
	var segno := cartella.path_join("domanda_android")
	if FileAccess.file_exists(segno):
		return PackedStringArray(["(saltato: l'altra volta la domanda non è finita)"])
	var f := FileAccess.open(segno, FileAccess.WRITE)
	if f != null:
		f.close()
	var out := _chiedi_android()
	DirAccess.remove_absolute(segno)
	return out


func _chiedi_android() -> PackedStringArray:
	var out := PackedStringArray()
	var versione: Object = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if versione == null or int(versione.get("SDK_INT")) < 30:
		return PackedStringArray(["(serve Android 11 o più nuovo)"])
	var ctx: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var am: Object = ctx.getSystemService("activity") if ctx != null else null
	if am == null:
		return PackedStringArray(["(Android non risponde)"])
	var lista: Variant = am.getHistoricalProcessExitReasons(ctx.getPackageName(), 0, 8)
	if JavaClassWrapper.get_exception() != null or lista == null:
		return PackedStringArray(["(Android non dà i motivi)"])
	var n: int = lista.size()
	for i in n:
		var info: Object = lista[i] if lista is Array else lista.get(i)
		if info == null:
			continue
		var motivo := int(info.getReason())
		out.append("%s · %s" % [str(MOTIVI.get(motivo, "motivo %d" % motivo)), str(info.toString())])
	if out.is_empty():
		out.append("(nessuna chiusura registrata)")
	return out
