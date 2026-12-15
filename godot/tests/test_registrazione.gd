# Registrazione della partita per il report (scripts/partita/registrazione.gd, Luis 2026-12-13): passi di durata
# diversa, comandi del dito e dei tasti a caso, cambi; rigiocata dal file deve tornare identica (stesse impronte,
# stesso risultato, stessa posizione di tutti).
extends "test_base.gd"

const Squadre := preload("res://scripts/partita/squadre_prova.gd")
const Lockstep := preload("res://scripts/rete/lockstep.gd")
const Reg := preload("res://scripts/partita/registrazione.gd")
const DIR := "user://prove_report"


static func _opz(seme: int) -> Dictionary:
	return {"seed": seme, "halfLen": 25, "human": [true, false], "autoGk": [false, false],
		"teams": [Squadre.casa(), Squadre.ospiti()], "testa": true, "parata": true, "rifiniture": true, "attacco": true,
		"portaAuto": true, "riprese": true, "falli": true, "contatti": true, "retropassaggio": true, "cervello": true,
		"zone": true}


static func _comando_a_caso(reg: Reg, out: Object, m: Object, r: RandomNumberGenerator) -> void:
	match r.randi_range(0, 9):
		0:
			out.kick({"type": "auto", "tx": r.randf_range(-20, 20), "ty": r.randf_range(-40, 40), "tratto": true, "curve": r.randf_range(0, 4)})
		1:
			out.kick({"type": "shot", "tx": r.randf_range(-3, 3), "ty": 52.5, "th": r.randf_range(0, 2)})
		2:
			out.move(r.randf_range(-30, 30), r.randf_range(-45, 45), true)
		3:
			out.sw(r.randi_range(1, 10))
		4:
			out.run(r.randi_range(1, 10), [{"x": r.randf_range(-30, 30), "y": r.randf_range(-45, 45)}, {"x": r.randf_range(-30, 30), "y": r.randf_range(-45, 45)}])
		5:
			reg.comando("sprint")
			m.userSprint(0)
		6:
			reg.comando("dribble")
			m.userDribble(0)
		7:
			reg.comando("calm")
			m.userCalm(0)
		8:
			out.stop()
		9:
			if m.phase == "half":
				reg.comando("secondo")
				m.startSecondHalf()


## partita giocata con passi di durata diversa e comandi a caso, registrata
static func _gioca(seme: int) -> Array:
	var opz := _opz(seme)
	var reg := Reg.new({"seme": seme}, opz, 0)
	var m: Object = SimMatchScript.new(opz)
	var out: Object = reg.comandi_del_dito(Gesti.ComandiPartita.new(m, 0))
	var r := RandomNumberGenerator.new()
	r.seed = seme
	var f := 0
	while m.phase != "full" and f < 100000:
		f += 1
		if r.randf() < 0.04:
			_comando_a_caso(reg, out, m, r)
		if m.phase == "half":
			reg.comando("secondo")
			m.startSecondHalf()
		if f == 900: # cambio: lo stesso giocatore al suo posto e un modulo diverso
			var srcs: Array = []
			for p: Object in m.team(0):
				srcs.append(p.src)
			srcs[4]["istr"] = {"att": "x"} # istruzione cambiata nella pausa: sullo stesso dizionario
			reg.comando_cambia(m, 0, srcs, "4-3-3", null, null)
			m.cambiaSquadra(0, srcs, "4-3-3")
			reg.comando("cambio_fine", [[3]])
			Reg.applica(m, 0, "cambio_fine", [[3]])
		var dt := r.randf_range(0.004, 0.05)
		var sdt := dt * (0.1 if r.randf() < 0.2 else 1.0)
		var n := maxi(1, ceili(sdt / (1.0 / 60.0)))
		for i in n:
			m.step(sdt / n)
			reg.passo(m, sdt / n)
		reg.fotogramma(n, sdt / dt, dt)
	return [m, reg]


const Gesti := preload("res://scripts/partita/gesti.gd")


func test_rigiocata_uguale() -> bool:
	for seme: int in [3, 11]:
		var g := _gioca(seme)
		var m: Object = g[0]
		var reg: Reg = g[1]
		check(m.phase == "full", "seme %d: partita finita" % seme)
		check(reg.comandi.size() > 20, "seme %d: comandi registrati (%d)" % [seme, reg.comandi.size()])
		var r := reg.rigioca_tutto(SimMatchScript)
		eq(r.diversa, -1, "seme %d: tutte le impronte uguali" % seme)
		eq(Lockstep.impronta(r.m), Lockstep.impronta(m), "seme %d: stessa partita alla fine" % seme)
		eq(r.m.score, m.score, "seme %d: stesso risultato" % seme)
		r.m.dispose()
		m.dispose()
	return done()


## report dalla pausa: si rigioca senza grafica fino agli ultimi secondi veri e la partita è quella di allora
func test_ultimi_secondi() -> bool:
	var g := _gioca(7)
	var m: Object = g[0]
	var reg: Reg = g[1]
	var tot := 0.0
	for d: float in reg.fot_dt:
		tot += d
	var da := reg.fotogramma_ultimi(20.0)
	var dopo := 0.0
	for i in range(da, reg.fot_dt.size()):
		dopo += reg.fot_dt[i]
	check(da > 0 and dopo >= 20.0 and dopo < 20.0 + 0.06, "ultimi 20 s veri da %d (%.2f s, su %.0f)" % [da, dopo, tot])
	eq(reg.fotogramma_ultimi(tot + 50.0), 0, "più della registrazione: dall'inizio")
	reg.ricomincia()
	var m2: Object = SimMatchScript.new(Reg._copia(reg.opz_m))
	var k := reg.salta_a(m2, da)
	while not reg.finito():
		k = int(reg.rigioca_fotogramma(m2, k).k)
	eq(Lockstep.impronta(m2), Lockstep.impronta(m), "saltato e rigiocato: stessa partita")
	m2.dispose()
	m.dispose()
	return done()


func test_salvato_e_ricaricato() -> bool:
	var g := _gioca(5)
	var m: Object = g[0]
	var reg: Reg = g[1]
	var dir := DIR + "/%d" % Time.get_ticks_usec()
	var percorso := reg.salva("Il colpo di testa nel replay", {"tipo": "amichevole"}, dir)
	check(percorso != "" and FileAccess.file_exists(percorso), "file del report scritto")
	check(FileAccess.file_exists(percorso.get_basename() + ".txt"), "e il testo col motivo")
	var kb := FileAccess.open(percorso, FileAccess.READ).get_length() / 1024.0
	check(kb < 400.0, "file piccolo (%.0f KB)" % kb)
	var d := Reg.carica(percorso)
	eq(d.get("motivo"), "Il colpo di testa nel replay", "motivo ricaricato")
	var r2 := Reg.da_dati(d)
	var r := r2.rigioca_tutto(SimMatchScript)
	eq(r.diversa, -1, "dal file: impronte uguali")
	eq(Lockstep.impronta(r.m), Lockstep.impronta(m), "dal file: stessa partita")
	r.m.dispose()
	m.dispose()
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	return done()


## video del report: AVI MJPEG leggibile (RIFF, fotogrammi e indice giusti) coi JPEG dentro uguali
func test_video_avi() -> bool:
	var jpgs: Array = []
	for k in 3:
		var img := Image.create(32, 64, false, Image.FORMAT_RGB8)
		img.fill(Color(0.1 * k, 0.5, 0.2))
		jpgs.append(img.save_jpg_to_buffer(0.7))
	var d: PackedByteArray = ReportVideo.Avi.mjpeg(jpgs, 32, 64, 12.0)
	eq(d.slice(0, 4).get_string_from_ascii(), "RIFF", "RIFF")
	eq(d.decode_u32(4) + 8, d.size(), "lunghezza del RIFF")
	eq(d.slice(8, 12).get_string_from_ascii(), "AVI ", "AVI")
	var movi := _trova(d, "movi")
	var idx := _trova(d, "idx1")
	check(movi > 0 and idx > movi, "movi e poi idx1")
	eq(d.decode_u32(idx + 4), 16 * 3, "indice di 3 fotogrammi")
	for k in 3:
		var off := d.decode_u32(idx + 8 + 16 * k + 8)
		var n := d.decode_u32(idx + 8 + 16 * k + 12)
		eq(d.slice(movi + off - 0, movi + off + 4).get_string_from_ascii(), "00dc", "fotogramma %d dove dice l'indice" % k)
		eq(d.slice(movi + off + 8, movi + off + 8 + n), jpgs[k], "JPEG %d intero" % k)
	return done()


static func _trova(d: PackedByteArray, fcc: String) -> int:
	var b := fcc.to_ascii_buffer()
	for i in d.size() - 4:
		if d[i] == b[0] and d[i + 1] == b[1] and d[i + 2] == b[2] and d[i + 3] == b[3]:
			return i
	return -1


## diario del report: solo gli ultimi 10 s, giocatori col nome
func test_diario_report() -> bool:
	var v := ReportVideo.new()
	v.scrivi("vecchio")
	v._t = 4.0
	var p := R.Player.new()
	p.name = "L. Rossi"
	p.i = 7
	v.evento({"type": "tackle", "p": p, "ok": true}, 65.0)
	v._t = 12.5
	v.comando("kick", [p, {"x": 1.5}])
	var r := v.righe()
	check(not r.contains("vecchio"), "più vecchio di 10 s: fuori")
	check(r.contains("evento tackle · 1:05 · {p=L. Rossi (n.7, squadra 0), ok=true}"), "evento col nome: " + r)
	check(r.contains("-8.50 s"), "tempo rispetto alla fine")
	check(r.contains("comando kick [L. Rossi (n.7, squadra 0), {x=1.50}]"), "comando")
	v.free()
	return done()


## i compiti dei thread del video si aspettano tutti (Luis 2026-12-15, "il gioco dopo un po' di tempo crasha":
## 12 compiti al secondo mai aspettati tenevano le loro risorse per tutta la partita)
func test_video_compiti_dei_thread_aspettati() -> bool:
	var v := ReportVideo.new()
	v._dim = Vector2i(8, 8)
	var dati := PackedByteArray()
	dati.resize(8 * 8 * 4)
	for i in 30:
		v._t = i * 0.1
		v._comprimi(dati, v._t)
	eq(v.compiti.size(), 30, "compiti in corso")
	var fine := Time.get_ticks_msec() + 5000
	while not v.compiti.is_empty() and Time.get_ticks_msec() < fine:
		OS.delay_msec(5)
		v._metti_pronti()
	eq(v.compiti.size(), 0, "finiti = aspettati e tolti")
	eq(v.fotogrammi.size(), 30, "JPEG pronti")
	for i in 5:
		v._comprimi(dati, 3.0)
	v._exit_tree()
	eq(v.compiti.size(), 0, "uscendo li aspetta tutti")
	v._comprimi(dati, 3.1)
	eq(v.compiti.size(), 0, "fuori dall'albero niente compiti nuovi")
	v.free()
	return done()


## stato alla pausa del report: linea del fuorigioco e una riga per ognuno dei 22 giocatori (Luis 2026-12-14)
func test_stato_con_tutti_i_giocatori() -> bool:
	var m: Object = SimMatchScript.new(_opz(5))
	for i in 600:
		m.step(DT)
	var righe := ReportVideo.stato_partita(m, 0, 1.0).split("\n")
	check(righe[1].begins_with("  linea del fuorigioco"), "linea del fuorigioco")
	eq(righe.size(), 4 + m.players.size(), "due righe delle squadre e una per giocatore")
	check(righe[2].begins_with("  squadra 0: modulo"), "modulo e stili della squadra: " + righe[2])
	check(righe[4].contains("meta (") and righe[4].contains("squadra 0"), "posizione e meta: " + righe[4])
	# istruzioni del posto nella riga del giocatore (Luis 2026-12-14: "ti salvi le istruzioni delle squadre e dei
	# singoli giocatori vero?")
	var o := _opz(5)
	o.teams[0].players[9]["istr"] = {"compito": "falso9/offensivo", "movimento": "incontro"}
	var m2: Object = SimMatchScript.new(o)
	var r2 := ReportVideo.stato_partita(m2, 0, 1.0).split("\n")
	check(r2[4 + 9].contains("istruzioni {compito=falso9/offensivo, movimento=incontro}"), "istruzioni: " + r2[4 + 9])
	return done()
