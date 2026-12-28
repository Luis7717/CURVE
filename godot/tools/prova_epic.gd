# Prova del 1 contro 1 su internet col codice vero (scripts/rete/rete_epic.gd): due processi su questo PC, due identità.
#   $G --headless --path godot -s res://tools/prova_epic.gd -- --chi=A [--codice=123456] [--tempo=30]
#   $G --headless --path godot -s res://tools/prova_epic.gd -- --chi=B --epic-nuovo [--codice=123456]
# Senza --codice: "Trova avversario". Accordo ciao/via, poi una partita intera a turni insieme con comandi a caso;
# alla fine stampa turni, risultato, impronta e quanto si è aspettato: le due righe FINE devono avere la stessa impronta.
extends SceneTree

const ReteLan := preload("res://scripts/rete/rete_lan.gd")
const Lockstep := preload("res://scripts/rete/lockstep.gd")
const SimMatchScript := preload("res://sim/match.gd")
const Squadre := preload("res://scripts/partita/squadre_prova.gd")
const LIMITE_S := 200.0

var chi := "A"
var codice := ""
var tempo := 30.0
var rete: Node
var ls: Object = null
var m: Object = null
var r := RandomNumberGenerator.new()
var t0 := 0
var attese := 0
var giocati := 0
var fine_ms := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chi="): chi = a.trim_prefix("--chi=")
		if a.begins_with("--codice="): codice = a.trim_prefix("--codice=")
		if a.begins_with("--tempo="): tempo = float(a.trim_prefix("--tempo="))
	r.seed = hash(chi)
	t0 = Time.get_ticks_msec()
	_via()


func _dico(s: String) -> void:
	print("[%s %.1f s] %s" % [chi, (Time.get_ticks_msec() - t0) / 1000.0, s])


func _via() -> void:
	await process_frame
	rete = ReteLan.di(self)
	rete.collegato.connect(func() -> void:
		_dico("collegato, ospito=%s" % rete.ospita)
		if not rete.ospita:
			rete.manda({"t": "ciao", "squadra": Squadre.ospiti()}))
	rete.scollegato.connect(func() -> void: _dico("l'altro si è scollegato"))
	rete.messaggio.connect(_msg)
	var err: String
	if codice == "":
		err = await rete.epic.cerca_avversario("Prova " + chi)
	elif chi == "A":
		err = await rete.epic.crea_con_codice("Prova A", codice)
	else:
		err = await rete.epic.entra_con_codice("Prova B", codice)
	_dico("stanza: %s" % ("ok" if err == "" else err))
	if err != "":
		quit(1)


func _msg(msg: Dictionary) -> void:
	match str(msg.get("t", "")):
		"ciao":
			var opz := {"seme": 77, "a": Squadre.casa(), "b": msg.squadra, "ritardo": await rete.ritardo(), "tempo": tempo}
			_dico("ritardo scelto: %d turni" % opz.ritardo)
			rete.manda({"t": "via", "opz": opz})
			_parti(opz, 0)
		"via":
			_parti(msg.opz, 1)
		_:
			if ls != null:
				ls.ricevi(msg)


func _parti(opz: Dictionary, me: int) -> void:
	m = SimMatchScript.new({"seed": int(opz.seme), "halfLen": float(opz.tempo), "human": [true, true], "autoGk": [true, true],
		"teams": [opz.a, opz.b], "testa": true, "parata": true, "rifiniture": true, "attacco": true, "portaAuto": true,
		"riprese": true, "falli": true, "contatti": true, "retropassaggio": true, "cervello": true, "zone": true})
	ls = Lockstep.new(m, me, int(opz.ritardo))
	ls.invia = rete.manda


func _process(dt: float) -> bool:
	if ls != null and fine_ms == 0:
		if r.randf() < 0.03:
			var dir := 1.0 if ls.me == 0 else -1.0
			if r.randf() < 0.5:
				ls.comandi().kick({"type": "auto", "tx": r.randf_range(-20, 20), "ty": r.randf_range(-40, 40), "tratto": true, "curve": 0.0})
			else:
				ls.comandi().kick({"type": "shot", "tx": r.randf_range(-3, 3), "ty": dir * 52.5, "th": r.randf_range(0, 2)})
		giocati += 1
		ls.passo(dt)
		attese += 1 if ls.attese > 0 else 0
		if m.phase == "full":
			fine_ms = Time.get_ticks_msec()
			_dico("FINE turni %d, risultato %s, impronta %d, desync %s, fotogrammi in attesa %.1f%%" % [ls.tick, m.score, Lockstep.impronta(m), ls.desync, 100.0 * attese / giocati])
	if fine_ms > 0 and Time.get_ticks_msec() - fine_ms > 4000:
		fine_ms = Time.get_ticks_msec() + 100000
		rete.chiudi()
		create_timer(2.0).timeout.connect(func() -> void: quit(1 if ls.desync else 0))
	if Time.get_ticks_msec() - t0 > LIMITE_S * 1000.0:
		_dico("tempo scaduto")
		return true
	return false
