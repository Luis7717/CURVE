# Animazioni dei calci (Luis 2026-12-04, "migliora le animazioni di tiro"; solo grafica, il motore non cambia):
#   - lo stile giusto per ogni calcio del motore (mosse/calcio_posa.gd stile_calcio) e la clip giusta;
#   - i ritocchi della postura entrano ed escono dolci (niente salti da un fotogramma all'altro);
#   - la carica: col dito che disegna dal pallone la clip parte prima del contatto e si ferma con la gamba carica,
#     al calcio va sul contatto (stessa clip); nella rincorsa e nel calcio di prima arriva al contatto col calcio;
#   - con lo scheletro vero (figura nell'albero, partita vera del motore): per ogni tipo di tiro niente salti di
#     ginocchia e caviglie da un fotogramma all'altro, ginocchio mai al contrario, piede d'appoggio
#     a terra e quasi fermo sul campo intorno al contatto, piede che calcia vicino al pallone quando il pallone parte.
extends "test_base.gd"

const CP := preload("res://scripts/partita/mosse/calcio_posa.gd")
const FM := preload("res://scripts/partita/figura_mocap.gd")
const Figura := preload("res://scripts/partita/figura.gd")
const TV := preload("res://scripts/partita/texture_vista.gd")
const Coord := preload("res://scripts/coord.gd")
const PV := preload("res://scripts/partita/prova_vista.gd")
const KIT := {"maglia": Color.RED, "calzoncini": Color.WHITE, "calzettoni": Color.RED, "bordino": Color.WHITE}
const LOOK := {"pelle": Color.TAN, "capelli": Color.BLACK}
const RALLENTY := 0.22
# soglie (m del campo per fotogramma vero, come tests/test_skill_gambe.gd: 0,3 m = 18 m/s, più di un calcio)
const SALTO_CAVIGLIA := 0.3
const SALTO_GINOCCHIO := 0.3
const GINOCCHIO_DIETRO := -0.35  # quanto il ginocchio può piegare all'indietro (parte del verso del corpo)
const APPOGGIO_H := 0.18         # m del campo: caviglia del piede d'appoggio sopra terra al massimo (in piedi ~0,1; poco
                                 # dopo il contatto il tallone comincia ad alzarsi)
const APPOGGIO_SCIVOLA := 0.35   # m del campo: quanto scivola il piede d'appoggio mentre la gamba è carica e al contatto
const PIEDE_PALLA := 0.45        # m del campo: punta del piede che calcia dal pallone quando parte (orizzontale)
const PIEDE_PALLA_PRIMA := 1.0   # di prima il motore calcia appena il pallone entra nel raggio di controllo (reachOf in
                                 # sim/motion.gd: 0,95 m dal giocatore sul passaggio di un compagno): la figura non si
                                 # sposta verso il pallone (limite, solo grafica). Era 0,9: con i tiri da lontano del
                                 # 2026-12-18 le partite del test cambiano e capita un calcio di prima a 0,91 m


# ---------------------------------------------------------------- stile e clip
func test_stile_dal_calcio_del_motore() -> bool:
	eq(CP.stile_calcio("ground", 0.2, 0.0, 12.0, 0.0, 0.0, ""), "piatto", "passaggio a terra")
	eq(CP.stile_calcio("loft", 0.0, 7.0, 14.0, 0.0, 0.0, ""), "lancio", "lancio")
	eq(CP.stile_calcio("loft", 0.0, 7.0, 14.0, 6.0, 0.0, ""), "lancio", "cross a giro = lancio")
	eq(CP.stile_calcio("shot", 0.0, 5.5, 28.0, 0.0, 0.0, ""), "collo", "tiro dritto che sale")
	eq(CP.stile_calcio("shot", 0.0, 0.0, 28.0, 0.0, 0.0, ""), "rasoterra", "tiro rasoterra")
	eq(CP.stile_calcio("shot", 0.0, 6.0, 22.0, 4.0, 0.0, ""), "giro", "tiro a giro")
	eq(CP.stile_calcio("shot", 2.0, 5.5, 20.0, 0.0, 0.0, ""), "piatto", "tiro col corpo girato")
	eq(CP.stile_calcio("shot", 0.0, 2.0, 22.0, 0.0, 0.8, ""), "volo", "pallone a mezz'altezza: al volo")
	eq(CP.stile_calcio("shot", 0.0, 2.0, 22.0, 0.0, 0.0, "penalty"), "rigore", "rigore")
	eq(CP.stile_calcio("ground", 0.0, 0.0, 9.0, 0.0, 0.0, "throw"), "rimessa", "rimessa")
	eq(CP.clip_di("giro"), ["collo", CP.GIRO_PIATTO], "tiro a giro: collo mescolato col piatto")
	eq(CP.clip_di("rasoterra")[0], "piatto", "rasoterra di piatto")
	eq(CP.clip_di("lancio")[0], "collo", "lancio di collo")
	return done()


func test_i_ritocchi_entrano_ed_escono_senza_salti() -> bool:
	var passo := 1.0 / 600.0
	for st: String in ["collo", "giro", "rasoterra", "lancio", "volo", "piatto", "rigore"]:
		for salita: float in [0.05, 0.5]:
			var prima := CP.ritocchi(st, -1.0, salita, 0.6)
			for k: String in prima:
				eq(prima[k], 0.0, "%s: %s fermo prima della carica" % [st, k])
			var u := -1.0
			var peggio := 0.0
			var massimo := 0.0
			while u < 1.0:
				var r := CP.ritocchi(st, u, salita, 0.6)
				for k: String in r:
					peggio = maxf(peggio, absf(float(r[k]) - float(prima[k])))
					massimo = maxf(massimo, absf(float(r[k])))
				prima = r
				u += passo
			check(peggio < 0.01, "%s: salto di %.4f rad in 1/600 s" % [st, peggio])
			check(massimo <= CP.VOLO_ANCA_MAX + 1e-6, "%s: ritocco troppo grande %.2f rad" % [st, massimo])
			var dopo := CP.ritocchi(st, 1.0, salita, 0.6)
			for k: String in dopo:
				eq(dopo[k], 0.0, "%s: %s finito dopo l'accompagnamento" % [st, k])
	# al volo la gamba si apre di più col pallone più alto, mai oltre il massimo
	check(CP.volo_anca(0.9) > CP.volo_anca(0.5), "al volo: pallone più alto, anca più aperta")
	check(CP.volo_anca(0.13) < 0.02, "al volo col pallone a terra: niente apertura")
	check(CP.volo_anca(2.0) <= CP.VOLO_ANCA_MAX, "apertura al massimo")
	return done()


# ---------------------------------------------------------------- carica (scelte della clip)
class PartitaFinta:
	extends RefCounted
	var phase := "play"
	var restart: Object = null
	var goalsLog: Array = []
	var players: Array = []
	var ball: Object = null
	var queued: Array = [null, null]
	var spot := Vector2.ZERO

	func runupHit(_r: Object) -> Vector2:
		return spot


func giocatore(team: int, i: int, x: float, y: float) -> R.Player:
	var p := R.Player.new()
	p.team = team
	p.i = i
	p.name = "G%d_%d" % [team, i]
	p.pos = "A"
	p.x = x
	p.y = y
	p.fx = 0.0
	p.fy = 1.0
	p.src = {"name": p.name}
	return p


func nuova() -> Node3D:
	var f := Figura.new()
	f.prepara(KIT, LOOK, 0.0, TV.avviso())
	return f


func ctx(m: PartitaFinta, carica: Dictionary = {}) -> Dictionary:
	return {"t": 0.0, "phase": m.phase, "flip": 1.0, "yaw": 0.0, "ball": m.ball, "trick": null, "m": m,
		"carica": carica, "replay": false}


func test_carica_col_dito_poi_contatto_sulla_stessa_clip() -> bool:
	var f := nuova()
	var m := PartitaFinta.new()
	m.ball = R.Ball.new()
	var p := giocatore(0, 7, 0.0, 0.0)
	m.players = [p]
	m.ball.owner = p
	m.ball.y = 0.6
	f.posa(p, DT, ctx(m))
	eq(f.mocap.tipo, "", "niente carica senza dito")
	var cc := {"p": p, "stile": "collo"}
	f.posa(p, DT * RALLENTY, ctx(m, cc))
	var s: Dictionary = f.mocap.stato()
	eq(s.tipo, "carica", "il dito disegna: la gamba si carica")
	eq(s.clip, "collo_dx", "carica del collo")
	var c: float = FM.info("collo_dx").contatto
	near(s.t, c - FM.CARICA_DA, 0.02, "parte CARICA_DA prima del contatto")
	for i in 200:
		f.posa(p, DT * RALLENTY, ctx(m, cc))
	s = f.mocap.stato()
	near(s.t, c - FM.CARICA_FERMA, DT * RALLENTY + 1e-3, "aspetta con la gamba carica")
	eq(s.ts, 0.0, "ferma")
	check(s.peso > 0.99, "a peso pieno")
	# il dito si alza: il motore calcia
	m.ball.owner = null
	m.ball.kick = R.Kick.make(0, p, "shot")
	m.ball.vx = 0.0
	m.ball.vy = 26.0
	m.ball.vh = 5.0
	p.kickAnim = 0.35
	f.posa(p, DT * RALLENTY, ctx(m))
	s = f.mocap.stato()
	eq(s.tipo, "calcio", "calcio")
	eq(s.clip, "collo_dx", "stessa clip")
	near(s.t, c, 1e-4, "sul contatto quando parte il pallone")
	eq(s.stile, "collo", "stile collo")
	check(not f.mocap.secco, "dopo la carica non serve l'inerzia corta")
	f.free()
	return done()


func test_tiro_a_giro_mescola_il_piatto_e_il_dito_che_si_alza_senza_calcio_esce() -> bool:
	var f := nuova()
	var m := PartitaFinta.new()
	m.ball = R.Ball.new()
	var p := giocatore(0, 7, 0.0, 0.0)
	m.players = [p]
	m.ball.owner = p
	var cc := {"p": p, "stile": "giro"}
	for i in 10:
		f.posa(p, DT * RALLENTY, ctx(m, cc))
	var s: Dictionary = f.mocap.stato()
	eq(s.clip, "collo_dx", "giro: collo ...")
	near(s.mix, CP.GIRO_PIATTO, 1e-6, "... mescolato col piatto")
	# il dito disegna una linea troppo corta e si alza: niente calcio, la carica se ne va
	for i in 60:
		f.posa(p, DT, ctx(m))
	s = f.mocap.stato()
	eq(s.tipo, "", "senza calcio la carica esce")
	for i in 30:
		f.posa(p, DT, ctx(m))
	eq(f.mocap.stato().clip, "", "e la clip finisce")
	# calcio a giro senza carica (la CPU): parte sul contatto, inerzia corta
	m.ball.owner = null
	m.ball.kick = R.Kick.make(0, p, "shot")
	m.ball.vx = -3.0
	m.ball.vy = 22.0
	m.ball.vh = 6.0
	m.ball.cax = 5.0
	p.kickAnim = 0.35
	f.posa(p, DT, ctx(m))
	s = f.mocap.stato()
	eq(s.stile, "giro", "tiro a giro della CPU")
	near(s.mix, CP.GIRO_PIATTO, 1e-6, "mescolato")
	check(f.mocap.secco, "senza carica: inerzia corta")
	near(s.t, float(FM.info("collo_dx").contatto), 1e-4, "sul contatto")
	f.free()
	return done()


func test_rincorsa_e_calcio_di_prima_arrivano_al_contatto_col_calcio() -> bool:
	var f := nuova()
	var m := PartitaFinta.new()
	m.ball = R.Ball.new()
	var p := giocatore(0, 9, 0.0, 30.0)
	m.players = [p]
	# rigore: il battitore corre verso il pallone a 5 m/s, arriva tra 0,4 s
	var r := R.Restart.new()
	r.type = "penalty"
	r.taker = p
	r.pend = {"tx": 0.0, "ty": 50.0}
	m.phase = "restart"
	m.restart = r
	m.spot = Vector2(0.0, 30.0 + 0.45 + 2.0)
	p.vy = 5.0
	var arrivo := 2.0 / 5.0
	var tt := 0.0
	while tt < arrivo - 1e-6:
		f.posa(p, DT, ctx(m))
		p.y += p.vy * DT
		tt += DT
	var s: Dictionary = f.mocap.stato()
	eq(s.tipo, "carica", "rincorsa: carica")
	check(String(s.clip).begins_with("rigore"), "clip del rigore: %s" % s.clip)
	check(absf(float(s.t) - float(s.contatto)) < 0.08, "arrivato al pallone la clip è sul contatto: %.3f contro %.3f" % [s.t, s.contatto])
	f.free()
	# calcio di prima: il pallone arriva al compagno a 12 m/s da 4 m
	f = nuova()
	m = PartitaFinta.new()
	m.ball = R.Ball.new()
	p = giocatore(0, 9, 0.0, 30.0)
	m.players = [p]
	m.ball.x = 0.0
	m.ball.y = 30.6 + 4.0
	m.ball.vy = -12.0
	m.queued = [{"p": p, "spec": {"type": "shot"}}, null]
	tt = 0.0
	while m.ball.y - 12.0 * DT > 30.6 + 0.9:
		f.posa(p, DT, ctx(m))
		m.ball.y -= 12.0 * DT
		tt += DT
	s = f.mocap.stato()
	eq(s.tipo, "carica", "di prima: carica")
	eq(s.clip, "collo_dx", "tiro di prima di collo")
	check(absf(float(s.t) - float(s.contatto)) < 0.08, "arriva il pallone: clip sul contatto (%.3f contro %.3f)" % [s.t, s.contatto])
	f.free()
	return done()


func test_col_dito_ma_di_corsa_niente_gamba_ferma() -> bool:
	var f := nuova()
	var m := PartitaFinta.new()
	m.ball = R.Ball.new()
	var p := giocatore(0, 7, 0.0, 0.0)
	p.vy = 5.0   # portatore che corre da solo (portaAuto): una posa ferma scivolerebbe sul campo
	m.players = [p]
	m.ball.owner = p
	for i in 20:
		f.posa(p, DT * RALLENTY, ctx(m, {"p": p, "stile": "collo"}))
	eq(f.mocap.stato().tipo, "", "di corsa resta la corsa")
	p.vy = 0.5   # quasi fermo (punizione, palla protetta): la gamba si carica
	f.posa(p, DT * RALLENTY, ctx(m, {"p": p, "stile": "collo"}))
	eq(f.mocap.stato().tipo, "carica", "quasi fermo: carica")
	f.free()
	return done()


# ---------------------------------------------------------------- scheletro vero in una partita vera del motore
# calci veri del motore; la figura è nell'albero dei nodi (così l'AnimationTree muove lo scheletro come in partita) e
# viene messa come fa vista.gd (_posa). Per fotogramma vero (rallenty: la vista va ad almeno il 25%) si misura nel
# riferimento della figura quanto saltano caviglie e ginocchia, da che parte piegano i ginocchi, il piede d'appoggio
# (a terra e fermo sul campo da poco prima del contatto a poco dopo) e la distanza tra il piede che calcia e il pallone
# nel fotogramma in cui il pallone parte.
const TIPI_SCHELETRO := ["collo", "giro", "rasoterra", "piatto", "lancio", "volo", "prima", "rigore", "fermo"]
const APPOGGIO_DA := -0.1      # s di clip rispetto al contatto: finestra del piede d'appoggio a terra
const APPOGGIO_A := 0.08
const FRUSTA_S := 0.02   # figura.gd FRUSTA_S


func scena(m: SimMatchScript, tipo: String) -> Dictionary:
	var p: R.Player = m.players[9]
	var q: R.Player = m.players[10]
	for g: R.Player in m.players:
		if g == p or g == q or (g.team == 1 and g.pos == "P"):
			continue
		g.x = clampf(g.x, -30.0, 30.0)
		g.y = -20.0 - g.i * 1.5 if g.team == 0 else -12.0 - g.i * 1.5
		g.vx = 0.0
		g.vy = 0.0
	var metti := func(g: R.Player, x: float, y: float, v: float) -> void:
		g.x = x
		g.y = y
		g.fx = 0.0
		g.fy = 1.0
		g.vx = 0.0
		g.vy = v
		g.state = "play"
	var palla := func(g: R.Player) -> void:
		m.phase = "play"
		m.restart = null
		m.ball.owner = g
		m.ball.last = g
		m.ball.kick = null
		m.ball.x = g.x + g.fx * 0.6
		m.ball.y = g.y + g.fy * 0.6
		m.ball.h = 0.0
		m.ctrl[0] = g
	match tipo:
		"fermo":
			# punizione: il battitore aspetta fermo sul pallone mentre il dito disegna il tiro (la gamba resta carica)
			m.setRestart("freekick", 0, 3.0, 24.0, p)
			var tk: R.Player = m.restart.taker
			m.ctrl[0] = tk
			return {"p": tk, "calcia": func() -> void: m.userKick(0, {"type": "shot", "tx": 1.2, "ty": 50.0, "th": 1.7,
				"tratto": true, "curve": 0.0}), "a": 1.6, "dito": {"p": tk, "stile": "collo"}}
		"collo", "giro", "rasoterra":
			metti.call(p, 3.0, 22.0, 5.5)
			palla.call(p)
			var spec := {"type": "shot", "tx": 1.2, "ty": 50.0, "th": 1.7, "tratto": true, "curve": 0.0}
			if tipo == "giro":
				spec = {"type": "shot", "tx": -2.6, "ty": 50.0, "th": 1.6, "tratto": true, "curve": 7.0}
			elif tipo == "rasoterra":
				spec.th = 0.0
			return {"p": p, "calcia": func() -> void: m.userKick(0, spec), "a": 0.75, "dito": {}}
		"piatto", "lancio":
			metti.call(p, 3.0, 4.0, 5.0)
			metti.call(q, -6.0 if tipo == "piatto" else -18.0, 14.0 if tipo == "piatto" else 34.0, 0.0)
			palla.call(p)
			var sp := {"type": "auto", "tx": q.x, "ty": q.y, "tratto": true, "curve": 0.0}
			return {"p": p, "calcia": func() -> void: m.userKick(0, sp), "a": 0.75, "dito": {}}
		"volo":
			metti.call(p, 2.0, 38.0, 0.0)
			metti.call(q, 22.0, 34.0, 0.0)
			m.phase = "play"
			m.restart = null
			m.ball.owner = null
			m.ball.kick = R.Kick.make(0, q, "loft", 0.0, [], true)
			# pallone che arriva di lato all'altezza del ginocchio, già a portata: colpo al volo subito (sotto 1,7 m
			# il motore lo stopperebbe al primo contatto)
			m.ball.x = p.x + 0.45   # dal lato del destro
			m.ball.y = p.y + 0.55
			m.ball.h = 0.85
			m.ball.vx = 4.0
			m.ball.vy = 0.0
			m.ball.vh = 0.5
			return {"p": p, "calcia": func() -> void: m.airHit(p, "volley"), "a": 0.0, "dito": {}}
		"prima":
			# nella nostra metà (nessun avversario sulla linea del passaggio), pallone che arriva da davanti a sinistra:
			# il compagno lo calcia di prima verso la porta senza essere girato
			metti.call(p, 2.0, -12.0, 0.0)
			metti.call(q, -6.0, -4.0, 0.0)
			palla.call(q)
			m.ctrl[0] = q
			var ok1 := m.userKick(0, {"type": "auto", "tx": p.x + 0.5, "ty": p.y + 1.5, "tratto": true, "curve": 0.0})
			m.ctrl[0] = p
			var ok2 := m.userQueue(0, p, {"type": "shot", "tx": 1.5, "ty": 50.0, "th": 1.2, "tratto": true, "curve": 0.0})
			return {"p": p, "calcia": Callable(), "a": -1.0, "dito": {}, "diag": "passaggio %s, di prima %s" % [ok1, ok2]}
		"rigore":
			m.setRestart("penalty", 0, 0.0, 39.0, p)
			var rg: R.Player = m.restart.taker   # il rigorista lo sceglie il motore
			m.ctrl[0] = rg
			return {"p": rg, "calcia": func() -> void: m.userKick(0, {"type": "shot", "tx": 2.4, "ty": 50.0, "th": 0.9}),
				"a": 2.5, "dito": {}}
	return {}


func _vicino(b: Object, p: Object, r: float) -> bool:
	return Vector2(b.x - p.x, b.y - p.y).length() < r


# punto di un osso nel mondo (figura messa come in vista.gd, flip 1)
func mondo(f: Node3D, osso: String) -> Vector3:
	f._gcache.clear()
	return f.transform * (f.corpo.transform * f.pos_corpo(osso))


func _misura(tipo: String) -> Dictionary:
	var m := SimMatchScript.new({"seed": 5, "halfLen": 600.0, "human": [true, false], "kickoff": 0,
		"teams": [PV.squadra("Rossi", 78.0, 22), PV.squadra("Blu", 72.0, 23)], "testa": true, "parata": true,
		"rifiniture": true, "attacco": true, "portaAuto": true, "contatti": true, "retropassaggio": true})
	var cfg := scena(m, tipo)
	var p: R.Player = cfg.p
	var f := nuova()
	var albero := Engine.get_main_loop() as SceneTree
	albero.root.add_child(f)
	var c := {"t": 0.0, "phase": "", "flip": 1.0, "yaw": 0.0, "ball": m.ball, "trick": null, "coreo": null, "m": m,
		"carica": {}, "replay": false}
	var out := {"calciato": false, "cav": 0.0, "gin": 0.0, "gin_av": INF, "piede_palla": INF, "appoggio_h": 0.0,
		"appoggio_scivola": 0.0, "clip": "", "stile": "", "carica": false, "in_albero": f.is_inside_tree(),
		"diag": cfg.get("diag", ""), "h": 0.0}
	var tempo := 0.0
	var calciato := -1.0
	var prima := {}
	var app0 := Vector3.INF
	var stacco := Vector2.ZERO
	var a: float = cfg.a
	for n in 900:
		var ts := 1.0
		if tipo != "rigore" and tipo != "volo" and (tempo > a - 0.25 if a >= 0.0 else _vicino(m.ball, p, 4.0)):
			ts = RALLENTY
		var dt := DT * ts
		c.carica = cfg.dito if calciato < 0.0 and tempo > a - 0.5 else {}
		var kick0 := p.kickAnim
		if calciato < 0.0 and a >= 0.0 and tempo >= a:
			(cfg.calcia as Callable).call()
		m.step(dt)
		tempo += dt
		var nuovo := calciato < 0.0 and (p.kickAnim > kick0 + 0.05 or m.ball.kick != null and m.ball.kick.kicker == p \
			and m.ball.owner == null and Vector2(m.ball.vx, m.ball.vy).length() > 4.0)
		if f.mocap.tipo == "carica":
			out.carica = true
		# figura come vista.gd _posa
		var yaw := atan2(p.fx, -p.fy)
		f.position = Vector3(p.x, 0.0, -p.y)
		f.gira(yaw, DT * maxf(ts, 0.25), p.x, p.y)
		c.t = tempo
		c.phase = m.phase
		c.yaw = yaw
		f.posa(p, DT * maxf(ts, 0.25), c)
		if nuovo:
			calciato = tempo
			out.calciato = true
			var st: Dictionary = f.mocap.stato()
			out.clip = st.clip
			out.stile = st.stile
			out.h = m.ball.h
			# pallone dove l'ha calciato il motore (un passo fa: indietro di un passo della sua velocità)
			stacco = Vector2(m.ball.x - m.ball.vx * dt, m.ball.y - m.ball.vy * dt)
			out.piede_palla = 99.0
			var rel := f.transform.affine_inverse() * Vector3(stacco.x, 0.0, -stacco.y)
			var pr := f.transform.affine_inverse() * mondo(f, "ball_l" if f.mocap.piede() == "sx" else "ball_r")
			out.diag = "pallone (%.2f, %.2f) piede (%.2f, %.2f) yaw %.2f" % [rel.x, rel.z, pr.x, pr.z, float(st.yaw)]
		if calciato >= 0.0 and tempo - calciato <= FRUSTA_S + 1e-4:
			# il piede sul punto dove è partito il pallone (subito, o entro la frusta dopo la carica col dito)
			var pp := mondo(f, "ball_l" if f.mocap.piede() == "sx" else "ball_r")
			out.piede_palla = minf(float(out.piede_palla), Vector2(pp.x - stacco.x, pp.z + stacco.y).length() / Coord.SCALE)
		if calciato >= 0.0 and tempo > calciato + 0.6:
			break
		var st2: Dictionary = f.mocap.stato()
		if st2.clip == "" or float(st2.peso) < 0.5 or not (st2.tipo in ["calcio", "carica"]):
			prima.clear()
			continue
		var pt := {}
		var inv := f.transform.affine_inverse()
		for k: String in ["foot_l", "foot_r", "calf_l", "calf_r"]:
			pt[k] = inv * mondo(f, k)
		for k: String in pt:
			if prima.has(k):
				var salto := (pt[k] as Vector3).distance_to(prima[k]) / Coord.SCALE
				var nome := "cav" if k.begins_with("foot") else "gin"
				out[nome] = maxf(float(out[nome]), salto)
		prima = pt
		# ginocchi: piegano in avanti rispetto al corpo (gamba piegata abbastanza da avere un verso)
		var avanti := Vector3(0, 0, 1)   # davanti nel riferimento del corpo (pos_corpo)
		for sd: String in ["l", "r"]:
			var anca: Vector3 = f.pos_corpo("thigh_" + sd)
			var gin: Vector3 = f.pos_corpo("calf_" + sd)
			var cav: Vector3 = f.pos_corpo("foot_" + sd)
			var u := (cav - anca).normalized()
			var w := gin - anca
			w -= u * w.dot(u)
			if w.length() > 0.06:
				out.gin_av = minf(float(out.gin_av), w.normalized().dot(avanti))
		# piede d'appoggio intorno al contatto
		var u_c: float = float(st2.t) - float(st2.contatto)
		# (finita l'inerzia del cambio di posa: nel calcio senza carica il corpo arriva dalla corsa in INERZIA_CALCIO)
		if st2.tipo == "calcio" and u_c >= APPOGGIO_DA and u_c <= APPOGGIO_A and String(st2.stile) != "volo"\
				and f._inerzia_t < 0.0:
			var app := mondo(f, "foot_r" if f.mocap.piede() == "sx" else "foot_l")
			out.appoggio_h = maxf(float(out.appoggio_h), app.y / Coord.SCALE)
			if app0 == Vector3.INF:
				app0 = app
			out.appoggio_scivola = maxf(float(out.appoggio_scivola), Vector2(app.x - app0.x, app.z - app0.z).length() / Coord.SCALE)
	if not out.calciato:
		var ow: Object = m.ball.owner
		out.diag = "%s | alla fine: pallone di %s, in attesa %s, fase %s, pallone (%.1f, %.1f) giocatore (%.1f, %.1f)" % [
			out.diag, "nessuno" if ow == null else "%d/%d" % [ow.team, ow.i], m.queued[0] != null, m.phase,
			m.ball.x, m.ball.y, p.x, p.y]
	albero.root.remove_child(f)
	f.free()
	m.dispose()
	return out


func test_tiri_veri_gambe_sane_e_piede_sul_pallone() -> bool:
	for tipo: String in TIPI_SCHELETRO:
		var r := _misura(tipo)
		if not check(r.in_albero, "figura fuori dall'albero dei nodi: l'AnimationTree non muove lo scheletro"):
			return done()
		if not check(r.calciato, "%s: nessun calcio (%s)" % [tipo, r.diag]):
			continue
		note("%s: clip %s stile %s carica %s pallone a %.2f m [%s] | salto caviglia %.2f ginocchio %.2f m | ginocchio in avanti %.2f | piede-pallone %.2f m | appoggio alto %.2f, scivola %.2f m" % [
			tipo, r.clip, r.stile, r.carica, r.h, r.diag, r.cav, r.gin, r.gin_av, r.piede_palla, r.appoggio_h, r.appoggio_scivola])
		check(float(r.cav) < SALTO_CAVIGLIA, "%s: caviglia salta di %.2f m in un fotogramma" % [tipo, r.cav])
		check(float(r.gin) < SALTO_GINOCCHIO, "%s: ginocchio salta di %.2f m in un fotogramma" % [tipo, r.gin])
		check(float(r.gin_av) > GINOCCHIO_DIETRO, "%s: ginocchio al contrario (%.2f)" % [tipo, r.gin_av])
		check(float(r.piede_palla) < (PIEDE_PALLA_PRIMA if tipo == "prima" else PIEDE_PALLA), "%s: piede lontano dal pallone quando parte (%.2f m)" % [tipo, r.piede_palla])
		if tipo != "volo":
			check(float(r.appoggio_h) < APPOGGIO_H, "%s: piede d'appoggio sollevato (%.2f m)" % [tipo, r.appoggio_h])
			check(float(r.appoggio_scivola) < APPOGGIO_SCIVOLA, "%s: piede d'appoggio scivola di %.2f m" % [tipo, r.appoggio_scivola])
	return done()


# Luis 2026-12-11: "colpo di testa: il calciatore tira comunque un calcio a vuoto, al momento rimbalza e basta". Il
# motore colpisce di testa anche col pallone sotto HEAD_H (fermatempo con la linea, pallone un po' basso): la figura
# guardava solo l'altezza e faceva la clip del calcio. Ora il motore segna kickTesta e la figura salta di testa.
func test_colpo_di_testa_basso_niente_calcio() -> bool:
	var m := H.scene(3, [false, false])
	m.rifiniture = true
	var p: R.Player = m.team(0)[9]
	H.wake(p, 0.0, 40.0)
	m.ball.x = p.x
	m.ball.y = p.y + 0.4
	m.ball.h = 1.1
	m.ball.vx = 0.0
	m.ball.vy = -8.0
	m.ball.vh = 0.0
	m.ball.owner = null
	m.ball.kick = R.Kick.make(0, m.team(0)[7], "loft", 0.0, [], false)
	m.airHit(p, "header")
	check(p.kickTesta, "il motore segna il colpo di testa")
	var q: R.Player = m.team(0)[8]
	H.wake(q, 5.0, 40.0)
	m.ball.x = q.x
	m.ball.y = q.y + 0.4
	m.ball.h = 0.8
	m.ball.vy = -8.0
	m.ball.kick = R.Kick.make(0, m.team(0)[7], "loft", 0.0, [], false)
	m.airHit(q, "volley")
	check(not q.kickTesta, "il colpo al volo resta di piede")
	H.give(m, q)
	m.kick(q, {"type": "ground", "tx": 0.0, "ty": 0.0})
	check(not q.kickTesta, "calcio normale: niente testa")
	# la figura: pallone a 1,1 m (sotto HEAD_H) già colpito di testa = niente clip del calcio
	var f := nuova()
	var pm := PartitaFinta.new()
	pm.ball = R.Ball.new()
	var g := giocatore(0, 9, 0.0, 0.0)
	pm.players = [g]
	pm.ball.y = 0.4
	pm.ball.h = 1.1
	f.posa(g, DT, ctx(pm))
	g.kickAnim = 0.35
	g.kickTesta = true
	for i in 6:
		f.posa(g, DT, ctx(pm))
	check(f.mocap.stato().tipo != "calcio", "colpo di testa: niente gamba che calcia (%s)" % f.mocap.stato().tipo)
	f.free()
	H.disposeAll()
	return done()
