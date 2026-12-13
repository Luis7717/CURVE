# Registrazione della partita per i report (Luis 2026-12-13, "ogni partita viene registrata e alla fine, se faccio,
# ci deve essere un tasto con scritto report... il motivo per cui lo reporto... salvato, così poi da potertelo caricare
# a te con il video della partita").
#
# Non è un video: il motore è ripetibile (seme, sim/match.gd), quindi basta tenere da dove si parte (opzioni della
# partita), la durata di ogni passo del motore e ogni comando dato al motore (dito, tasti, cambi) col numero del
# passo prima del quale è arrivato. Sul PC la partita si rigioca uguale e se ne fa il video
# (res://scenes/partita.tscn -- --rivedi=FILE con --write-movie, vedi tools/rivedi_report.gd). Pochi KB a partita.
# Ogni IMPRONTA_OGNI passi si segna l'impronta della partita (Lockstep.impronta): se sul PC i conti non tornano
# uguali (iPhone e PC possono fare i conti in virgola un po' diversi) si vede da quando.
#
# Comandi (applica()): quelli del dito di Gesti.ComandiPartita (kick, move, stop, dive, sw, path, run, queue, header)
# più calm, sprint, dribble, expire (gioco.gd), secondo (secondo tempo), piazzati, cambia (cambi_partita.gd) e
# cambio_fine (fine della scena del cambio: chi entra resta fermo, cambio_regia.gd _chiudi).
# Report: salva() scrive user://report/report_AAAAMMGG_HHMMSS.partita (store_var compresso) e un .txt col motivo;
# su iPhone la cartella si vede nell'app File (export_presets: user_data/accessible_from_files_app).
class_name RegistrazionePartita
extends RefCounted

const Gesti := preload("res://scripts/partita/gesti.gd")
const Lockstep := preload("res://scripts/rete/lockstep.gd")

const VERSIONE := 1
const IMPRONTA_OGNI := 60       # passi del motore tra due impronte (~1 s di partita)
const CARTELLA := "user://report"

var avvio: Dictionary = {}      # opzioni di avvia() della partita (squadre, seme, durata, meteo...)
var opz_m: Dictionary = {}      # opzioni date a SimMatch.new
var me := 0
var passi := PackedFloat64Array()       # durata di ogni passo del motore
var fot_n := PackedInt32Array()         # per fotogramma col motore acceso: passi fatti
var fot_ts := PackedFloat32Array()      # ... e velocità del tempo (rallenty: solo per il video)
var fot_dt := PackedFloat32Array()      # ... e secondi veri del fotogramma (per gli ultimi 20 s del report)
var comandi: Array = []                 # [passo, nome, argomenti]
var impronte := PackedInt64Array()      # impronta dopo IMPRONTA_OGNI, 2×, ... passi

# rigioco
var _fot := 0
var _cmd := 0


## all'avvio, prima di creare il motore (le opzioni si copiano: il motore e la partita le cambiano)
func _init(avvio_: Dictionary = {}, opz_m_: Dictionary = {}, me_: int = 0) -> void:
	avvio = _copia(avvio_)
	opz_m = _copia(opz_m_)
	me = me_


## copia esatta senza riferimenti condivisi (numeri identici bit per bit)
static func _copia(v: Variant) -> Variant:
	return bytes_to_var(var_to_bytes(v))


var al_comando := Callable()            # (nome, args): anche al diario del report (report_video.gd)


func comando(nome: String, args: Array = []) -> void:
	comandi.append([passi.size(), nome, _copia(args)])
	if al_comando.is_valid():
		al_comando.call(nome, args)


## cambi (SimMatch.cambiaSquadra): chi resta in campo il motore lo riconosce dallo stesso dizionario (is_same), quindi
## si segna il suo posto ({"_campo": i, "src": copia}, rimesso dentro lo stesso dizionario nel rigioco: istruzioni
## cambiate nella pausa comprese); chi entra è una copia
func comando_cambia(m: Object, tm: int, srcs: Array, formation: String, stile_att: Variant, stile_dif: Variant) -> void:
	var rif: Array = []
	for s: Variant in srcs:
		var i := -1
		for j in m.team(tm).size():
			if is_same(m.team(tm)[j].src, s):
				i = j
				break
		rif.append({"_campo": i, "src": s} if i >= 0 else s)
	comando("cambia", [rif, formation, stile_att, stile_dif])


## un passo del motore appena fatto
func passo(m: Object, dt: float) -> void:
	passi.append(dt)
	if passi.size() % IMPRONTA_OGNI == 0:
		impronte.append(Lockstep.impronta(m))


func fotogramma(n: int, ts: float, dt_vero: float = 1.0 / 60.0) -> void:
	fot_n.append(n)
	fot_ts.append(ts)
	fot_dt.append(dt_vero)


## primo fotogramma degli ultimi `secondi` veri registrati (0 = dall'inizio)
func fotogramma_ultimi(secondi: float) -> int:
	var s := 0.0
	var i := fot_n.size()
	while i > 0 and s < secondi:
		i -= 1
		s += fot_dt[i] if i < fot_dt.size() else 1.0 / 60.0
	return i


## salta senza grafica fino al fotogramma `fino` (rigioco degli ultimi secondi): passi fatti
func salta_a(m: Object, fino: int, k: int = 0) -> int:
	while _fot < fino and not finito():
		k = int(rigioca_fotogramma(m, k).k)
	return k


## comandi del dito che passano di qui prima di andare al motore (gesti.out)
class ComandiRegistrati:
	extends RefCounted
	var reg: RegistrazionePartita
	var out: Object

	func _init(reg_: RegistrazionePartita, out_: Object) -> void:
		reg = reg_
		out = out_

	func kick(spec: Dictionary) -> void:
		reg.comando("kick", [spec])
		out.kick(spec)

	func move(x: float, y: float, held: bool, sprint: Variant = null) -> void:
		reg.comando("move", [x, y, held, sprint])
		out.move(x, y, held, sprint)

	func stop() -> void:
		reg.comando("stop")
		out.stop()

	func dive(dx: float, th: float) -> void:
		reg.comando("dive", [dx, th])
		out.dive(dx, th)

	func sw(i: int) -> void:
		reg.comando("sw", [i])
		out.sw(i)

	func path(punti: Array) -> void:
		reg.comando("path", [punti])
		out.path(punti)

	func run(i: int, punti: Array) -> void:
		reg.comando("run", [i, punti])
		out.run(i, punti)

	func queue(i: int, spec: Dictionary) -> void:
		reg.comando("queue", [i, spec])
		out.queue(i, spec)

	func header(spec: Dictionary) -> void:
		reg.comando("header", [spec])
		out.header(spec)


func comandi_del_dito(out: Object) -> ComandiRegistrati:
	return ComandiRegistrati.new(self, out)


## un comando registrato sul motore (tm = la squadra della persona)
static func applica(m: Object, tm: int, nome: String, a: Array) -> void:
	var c := Gesti.ComandiPartita.new(m, tm)
	match nome:
		"kick": c.kick(a[0])
		"move": c.move(a[0], a[1], a[2], a[3])
		"stop": c.stop()
		"dive": c.dive(a[0], a[1])
		"sw": c.sw(a[0])
		"path": c.path(a[0])
		"run": c.run(a[0], a[1])
		"queue": c.queue(a[0], a[1])
		"header": c.header(a[0])
		"calm": m.userCalm(tm)
		"sprint": m.userSprint(tm)
		"dribble": m.userDribble(tm)
		"expire": m.headExpire()
		"secondo":
			if m.phase == "half": # nel rigioco a schermo il secondo tempo l'ha già fatto partire gioco.gd
				m.startSecondHalf()
		"piazzati": m.teams[tm]["piazzati"] = a[0]
		"cambia":
			var srcs: Array = []
			for s: Variant in a[0]:
				if s is Dictionary and (s as Dictionary).has("_campo"):
					var vero: Dictionary = m.team(tm)[int(s._campo)].src
					vero.clear()
					vero.merge(_copia(s.src))
					srcs.append(vero)
				else:
					srcs.append(_copia(s))
			m.cambiaSquadra(tm, srcs, a[1], a[2], a[3])
		"cambio_fine":
			for i: int in a[0]:
				var p: Object = m.team(tm)[i]
				p.vx = 0.0
				p.vy = 0.0
				p.sprint = false
		_:
			push_warning("registrazione: comando sconosciuto %s" % nome)


# ---------------------------------------------------------------- rigioco
func ricomincia() -> void:
	_fot = 0
	_cmd = 0


## dà al motore i comandi arrivati prima del passo k
func comandi_fino(m: Object, k: int) -> void:
	while _cmd < comandi.size() and int(comandi[_cmd][0]) <= k:
		var c: Array = comandi[_cmd]
		applica(m, me, String(c[1]), c[2])
		_cmd += 1


func finito() -> bool:
	return _fot >= fot_n.size()


## rigioca il prossimo fotogramma su m (k = passi già fatti): {k: passi fatti dopo, ts: velocità del tempo}.
## controlla = Callable(m, passi fatti) chiamata dopo ogni passo (impronte)
func rigioca_fotogramma(m: Object, k: int, controlla := Callable()) -> Dictionary:
	var n := int(fot_n[_fot])
	var ts := float(fot_ts[_fot])
	_fot += 1
	for i in n:
		comandi_fino(m, k)
		m.step(passi[k])
		k += 1
		if controlla.is_valid():
			controlla.call(m, k)
	comandi_fino(m, k)
	return {"k": k, "ts": ts}


## impronta registrata dopo k passi uguale a quella di m? (true anche dove non c'è impronta)
func impronta_ok(m: Object, k: int) -> bool:
	if k % IMPRONTA_OGNI != 0:
		return true
	var i := k / IMPRONTA_OGNI - 1
	return i >= impronte.size() or Lockstep.impronta(m) == impronte[i]


## rigioca tutta la partita senza grafica: {m, passi, diversa: passo della prima impronta diversa (-1 = uguali)}
func rigioca_tutto(SimMatch: GDScript) -> Dictionary:
	ricomincia()
	var m: Object = SimMatch.new(_copia(opz_m))
	var stato := {"diversa": -1}
	var controlla := func(mm: Object, kk: int) -> void:
		if stato.diversa < 0 and not impronta_ok(mm, kk):
			stato.diversa = kk
	var k := 0
	while not finito():
		k = int(rigioca_fotogramma(m, k, controlla).k)
	return {"m": m, "passi": k, "diversa": stato.diversa}


# ---------------------------------------------------------------- file del report
func dati(motivo: String = "", info: Dictionary = {}) -> Dictionary:
	return {"versione": VERSIONE, "gioco": str(ProjectSettings.get_setting("application/config/version", "")),
		"data": Time.get_datetime_string_from_system(), "motivo": motivo, "info": info, "avvio": avvio,
		"opz_m": opz_m, "me": me, "passi": passi, "fot_n": fot_n, "fot_ts": fot_ts, "fot_dt": fot_dt, "comandi": comandi,
		"impronte": impronte, "impronta_ogni": IMPRONTA_OGNI}


static func da_dati(d: Dictionary) -> RegistrazionePartita:
	var r := RegistrazionePartita.new()
	r.avvio = d.get("avvio", {})
	r.opz_m = d.get("opz_m", {})
	r.me = int(d.get("me", 0))
	r.passi = d.get("passi", PackedFloat64Array())
	r.fot_n = d.get("fot_n", PackedInt32Array())
	r.fot_ts = d.get("fot_ts", PackedFloat32Array())
	r.fot_dt = d.get("fot_dt", PackedFloat32Array())
	r.comandi = d.get("comandi", [])
	r.impronte = d.get("impronte", PackedInt64Array())
	return r


## salva il report: ritorna il percorso del file .partita ("" se non riesce); foto = schermo (PNG accanto)
## extra = righe in più nel .txt (diario del report); video = chi scrive il video (salva_avi(percorso) -> bool)
func salva(motivo: String, info: Dictionary = {}, cartella: String = CARTELLA, foto: Image = null, extra := "",
		video: Object = null) -> String:
	DirAccess.make_dir_recursive_absolute(cartella)
	var ora := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var base := cartella.path_join("report_" + ora)
	var n := 2
	while FileAccess.file_exists(base + ".partita"): # due report nello stesso secondo
		base = cartella.path_join("report_%s_%d" % [ora, n])
		n += 1
	var f := FileAccess.open_compressed(base + ".partita", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		push_warning("report: non riesco a scrivere %s (%d)" % [base, FileAccess.get_open_error()])
		return ""
	f.store_var(dati(motivo, info))
	f.close()
	if foto != null and not foto.is_empty():
		foto.save_png(base + ".png")
	var con_video: bool = video != null and bool(video.call("salva_avi", base + ".avi"))
	var t := FileAccess.open(base + ".txt", FileAccess.WRITE)
	if t != null:
		t.store_string("CURVE %s · %s · %s %s\n\nIL PROBLEMA (scritto da chi gioca):\n%s\n\n%s\nvideo: %s\n\n%s\n" % [
			ProjectSettings.get_setting("application/config/version", ""), Time.get_datetime_string_from_system(),
			OS.get_name(), OS.get_model_name(), motivo, JSON.stringify(info),
			(base + ".avi").get_file() if con_video else "nessuno", extra])
		t.close()
	return base + ".partita"


static func carica(percorso: String) -> Dictionary:
	var f := FileAccess.open_compressed(percorso, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var d: Variant = f.get_var()
	f.close()
	return d if d is Dictionary else {}
